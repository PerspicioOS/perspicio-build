#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Perspicio OS
#
# Confere uma ISO pronta sem montá-la nem usar root: inicialização, somas, pacotes e segurança.
set -euo pipefail
HERE=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
# shellcheck source=lib/common.sh
. "$HERE/lib/common.sh"

usage() { echo "Uso: verify-iso.sh ISO [--manifest ARQUIVO.tsv]"; }
iso=${1-} manifest=
[ -f "$iso" ] || { usage >&2; exit 2; }
if [ "${2-}" = --manifest ]; then manifest=${3:?}; fi
for t in xorriso:xorriso unsquashfs:squashfs-tools; do
    command -v "${t%%:*}" >/dev/null || die "falta a ferramenta ${t%%:*} (sudo apt install ${t##*:})."
done

tmp=$(mktemp -d "${TMPDIR:-/var/tmp}/perspicio-verify.XXXXXX")
trap 'chmod -R u+w "${tmp:?}"; rm -rf -- "${tmp:?}"' EXIT
errors=0
ok() { printf '  \033[32mok\033[0m    %s\n' "$*"; }
bad() { printf '  \033[31mFALHA\033[0m %s\n' "$*"; errors=$((errors + 1)); }
check() { local text=$1; shift; if "$@" >/dev/null 2>&1; then ok "$text"; else bad "$text"; fi; }

echo "ISO: $iso ($(du -h --apparent-size "$iso" | cut -f1))"

# ---------- Mídia ----------
boot=$(xorriso -indev "$iso" -report_el_torito plain -report_system_area plain 2>/dev/null)
check "inicia em BIOS (El Torito)" grep -qE 'boot img.*BIOS' <<<"$boot"
check "inicia em UEFI (El Torito)" grep -qE 'boot img.*UEFI' <<<"$boot"
check "gravável em pendrive (iso-hybrid)" grep -qE 'System area summary:.*(MBR|isohybrid)' <<<"$boot"
xorriso -osirrox on -indev "$iso" -extract / "$tmp/iso" >/dev/null 2>&1
chmod -R u+w "$tmp/iso"
if [ -f "$tmp/iso/sha256sum.txt" ]; then
    check "somas de verificação dos arquivos" sh -c 'cd "$1" && sha256sum --quiet -c sha256sum.txt' _ "$tmp/iso"
else
    bad "sha256sum.txt ausente"
fi
for cfg in boot/grub/grub.cfg isolinux/isolinux.cfg; do
    check "$cfg usa quiet splash" grep -q 'quiet splash' "$tmp/iso/$cfg"
    files=$(grep -oE '/live/(vmlinuz|initrd)[^ ]*' "$tmp/iso/$cfg" | sort -u)
    lost=; for f in $files; do [ -s "$tmp/iso$f" ] || lost="$lost $f"; done
    if [ -n "$files" ] && [ -z "$lost" ]; then ok "$cfg aponta para arquivos que existem"; else bad "$cfg aponta para arquivos ausentes:$lost"; fi
done

# ---------- Sistema ----------
sq="$tmp/iso/live/filesystem.squashfs"
check "sistema de arquivos comprimido" test -s "$sq"
unsquashfs -no-progress -no-xattrs -force -dest "$tmp/root" "$sq" \
    var/lib/dpkg var/lib/flatpak/repo etc usr/share/keyrings usr/share/wayland-sessions usr/share/perspicio-core \
    usr/share/perspicio-live usr/lib/live usr/lib/os-release var/lib/perspicio-live >/dev/null 2>&1 || true
root="$tmp/root"
status="$root/var/lib/dpkg/status"
[ -s "$status" ] || die "não foi possível ler os pacotes da ISO."
installed=$(awk -v RS= -F'\n' '{ p = s = ""; for (i = 1; i <= NF; i++) { if ($i ~ /^Package: /) p = substr($i, 10); if ($i ~ /^Status: /) s = $i } if (s ~ / installed$/) print p }' "$status" | sort -u)
has() { grep -qxF "$1" <<<"$installed"; }

for p in perspicio-core perspicio-defaults perspicio-desktop perspicio-release perspicio-branding perspicio-system \
         qml6-module-perspicio-ui fine vox pimage ptext pmedia ppdf pshot pzip pcalc pulse pstore pconfig firefox-esr \
         calamares flatpak gamemode mesa-vulkan-drivers pipewire network-manager sddm plymouth kwin-wayland; do
    has "$p" || bad "pacote obrigatório ausente: $p"
done
while read -r p; do if has "$p"; then bad "pacote proibido presente: $p"; fi; done \
    < <(grep -vE '^(#|$)' "$HERE/live/forbidden-packages.list")
bad_state=$(grep -E '^Status: ' "$status" | grep -cvE '(install ok installed|hold ok installed|deinstall ok config-files)$' || true)
[ "$bad_state" -eq 0 ] && ok "pacotes: $(wc -l <<<"$installed") instalados, todos configurados" || bad "$bad_state pacotes mal configurados"

check "sessão Wayland do Plasma" test -f "$root/usr/share/wayland-sessions/plasma.desktop"
check "SDDM com o tema do Perspicio" grep -qs 'Current=perspicio' "$root/etc/sddm.conf.d/20-perspicio-branding.conf"
check "tema escuro como padrão" grep -qx dark "$root/etc/perspicio-branding/default-theme"
plymouth=$(sed -n 's/^Theme=//p' "$root/etc/plymouth/plymouthd.conf" 2>/dev/null || true)
[ -n "$plymouth" ] || plymouth=$(basename "$(readlink "$root/etc/alternatives/default.plymouth" 2>/dev/null || true)" .plymouth)
check "carteira do KDE desligada (senhas de Wi-Fi no NetworkManager)" grep -qx 'Enabled=false' "$root/etc/xdg/kwalletrc"
if ls "$root"/etc/NetworkManager/system-connections/* >/dev/null 2>&1; then bad "há redes gravadas na imagem"; else ok "nenhuma rede gravada na imagem"; fi
check "Plymouth com o tema do Perspicio" test "$plymouth" = perspicio
check "Flathub configurado com assinatura" sh -c 'grep -A9 "remote \"flathub\"" "$1" | grep -q "gpg-verify=true"' _ "$root/var/lib/flatpak/repo/config"
check "GRUB de BIOS e de UEFI para instalar sem internet" sh -c 'ls "$1"/bios/grub-pc_*.deb "$1"/efi/grub-efi-amd64_*.deb "$1"/efi/shim-signed_*.deb' _ "$root/var/lib/perspicio-live/pool"

# ---------- Segurança ----------
check "repositório oficial com Signed-By" grep -q '^Signed-By: /usr/share/keyrings/perspicio-archive-keyring.gpg' "$root/etc/apt/sources.list.d/perspicio.sources"
check "chave pública do repositório" test -s "$root/usr/share/keyrings/perspicio-archive-keyring.gpg"
check "atualizações de segurança do Debian" grep -rqsE -- '-security' "$root/etc/apt/sources.list" "$root/etc/apt/sources.list.d"
if grep -rqsiE 'trusted=yes|allow-insecure=yes|trusted: *yes|AllowUnauthenticated' "$root/etc/apt"; then bad "o APT aceitaria pacotes sem assinatura"; else ok "o APT exige assinaturas"; fi
if [ -e "$root/etc/apt/preferences.d/00-perspicio-build" ]; then bad "o bloqueio da construção ficou na ISO"; else ok "nenhum bloqueio de pacotes para a pessoa"; fi
if awk -F: '$2 ~ /^\$/ { f = 1 } END { exit !f }' "$root/etc/shadow"; then bad "há uma senha gravada na imagem"; else ok "nenhuma senha gravada na imagem"; fi
if awk -F: '$3 >= 1000 && $3 < 60000 { f = 1 } END { exit !f }' "$root/etc/passwd"; then bad "há um usuário comum na imagem"; else ok "nenhum usuário na imagem"; fi
if find "$root/etc/ssh" -name 'ssh_host_*' 2>/dev/null | grep -q .; then bad "chaves SSH na imagem"; else ok "nenhuma chave SSH na imagem"; fi
if grep -rlE -- '-----BEGIN ([A-Z]+ )*PRIVATE KEY( BLOCK)?-----' "$root/etc" "$root/usr/share/keyrings" 2>/dev/null | grep -q .; then bad "chave privada em /etc"; else ok "nenhuma chave privada em /etc"; fi
if [ -s "$root/etc/machine-id" ] && [ "$(cat "$root/etc/machine-id")" != uninitialized ]; then bad "machine-id gravado: todas as instalações teriam o mesmo"; else ok "machine-id em branco"; fi

# ---------- Inventário ----------
if [ -n "$manifest" ]; then
    remove=$(cat "$root/usr/share/perspicio-live/remove.list"; printf 'rsync\ncalamares-data\nperspicio-live\n')
    awk -v RS= -F'\n' -v OFS='\t' -v remove="$remove" '
        BEGIN { n = split(remove, r, "\n"); for (i = 1; i <= n; i++) live[r[i]] = 1
                print "pacote", "versao", "arquitetura", "instalado_kb", "origem", "secao", "sessao" }
        { delete f; for (i = 1; i <= NF; i++) if (match($i, /^[A-Za-z-]+: /)) f[substr($i, 1, RLENGTH - 2)] = substr($i, RLENGTH + 1)
          if (f["Status"] !~ / installed$/) next
          src = f["Source"] == "" ? f["Package"] : f["Source"]; sub(/ .*/, "", src)
          print f["Package"], f["Version"], f["Architecture"], f["Installed-Size"], src, f["Section"], (f["Package"] in live) ? "só na Live" : "instalado" }' "$status" \
        | { IFS= read -r header; printf '%s\n' "$header"; LC_ALL=C sort; } > "$manifest"
    ok "inventário: $(($(wc -l < "$manifest") - 1)) pacotes, $(awk -F'\t' 'NR > 1 { s += $4 } END { printf "%.1f GB", s / 1048576 }' "$manifest") instalados"
fi

echo
[ "$errors" -eq 0 ] || die "$errors problema(s) na ISO."
say "ISO conferida, sem problemas."
