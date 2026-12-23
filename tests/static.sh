#!/bin/bash
# Verificações rápidas do projeto, sem root e sem internet
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."
. lib/common.sh
. ./build.conf
errors=0
run() { local text=$1; shift; if "$@"; then echo "ok    $text"; else echo "FALHA $text"; errors=$((errors + 1)); fi; }

scripts_sh() { shellcheck -S warning -s sh live/hooks/normal/* packages/*/root/usr/sbin/* packages/*/root/usr/bin/* \
    packages/perspicio-live/root/usr/libexec/perspicio-live/target packages/perspicio-live/DEBIAN/postrm packages/perspicio-system/DEBIAN/postinst; }
yaml() { python3 - <<'PY'
import glob, sys, yaml
base = "packages/perspicio-live/root/etc/calamares/"
for f in [base + "settings.conf", *glob.glob(base + "modules/*.conf"), base + "branding/perspicio/branding.desc"]:
    yaml.safe_load(open(f, encoding="utf-8"))
s = yaml.safe_load(open(base + "settings.conf", encoding="utf-8"))
steps = [m for block in s["sequence"] for step in block.values() for m in step]
ids = {f"{i['module']}@{i['id']}" for i in s["instances"]}
sys.exit(bool({m for m in steps if "@" in m} - ids))
PY
}
lists() {
    local all
    all=$(cat live/package-lists/*.list.* | grep -vE '^(#|$)')
    [ -z "$(sort <<<"$all" | uniq -d)" ] && ! grep -qE '[[:space:]]' <<<"$all" \
        && [ -z "$(comm -12 <(sort -u <<<"$all") <(grep -vE '^(#|$)' live/forbidden-packages.list | sort -u))" ]
}
keys() { check_key keys/perspicio-archive-keyring.gpg "$PERSPICIO_KEY_FPR" && check_key keys/flathub.gpg "$FLATHUB_KEY_FPR"; }
private() { ! grep -rlE --exclude-dir=.git --exclude-dir=work --exclude-dir=output --exclude='*verify*' --exclude=static.sh -e '-----BEGIN ([A-Z]+ )*PRIVATE KEY( BLOCK)?-----' .; }

run "scripts Bash (shellcheck)" shellcheck -S warning -x build.sh clean.sh scripts/*.sh tests/*.sh
run "scripts sh e hooks (shellcheck)" scripts_sh
run "configuração do Calamares" yaml
run "listas sem repetição nem pacote proibido" lists
run "chaves públicas" keys
run "nenhuma chave privada" private
run "redes Wi-Fi existentes (perspicio-wifi)" tests/wifi.sh
[ "$errors" -eq 0 ]
