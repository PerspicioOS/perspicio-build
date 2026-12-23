#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Perspicio OS
#
# Constrói a ISO do Perspicio OS dentro de um Debian mínimo isolado (systemd-nspawn). No Debian do
# desenvolvedor, só são escritas as pastas work/ e output/ deste projeto.
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
# shellcheck source=lib/common.sh
. "$ROOT/lib/common.sh"
# shellcheck source=build.conf
. "$ROOT/build.conf"

usage() {
    cat <<EOF
Uso: sudo ./build.sh [opções]

  --check          só confere chaves, ferramentas e nomes de pacotes, sem construir
  --new-builder    refaz o ambiente isolado de construção
  -h, --help       mostra esta ajuda

Valores que podem ser trocados: veja build.conf
EOF
}
MODE=build NEW_BUILDER=no
for arg; do
    case "$arg" in
        --check) MODE=check ;;
        --new-builder) NEW_BUILDER=yes ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done

need_root
VERSION=$(cat "$ROOT/VERSION")
WORK="$ROOT/work" OUTPUT="$ROOT/output"
BUILDER="$WORK/builder" LIVE="$WORK/live"
NAME="perspicio-os-$VERSION-alpha-$ARCHITECTURE"

# ---------- Conferências ----------
missing=()
for t in mmdebstrap:mmdebstrap systemd-nspawn:systemd-container gpg:gpg; do
    command -v "${t%%:*}" >/dev/null || missing+=("${t##*:}")
done
[ "${#missing[@]}" -eq 0 ] || die "faltam ferramentas. Instale com: sudo apt install ${missing[*]}"
[ -f "$BUILDER_KEYRING" ] || die "chaveiro não encontrado: $BUILDER_KEYRING (pacote debian-archive-keyring)."
case "$ROOT" in *[[:space:]]*) die "o caminho do projeto não pode ter espaços: $ROOT" ;; esac
check_key "$ROOT/keys/perspicio-archive-keyring.gpg" "$PERSPICIO_KEY_FPR"
check_key "$ROOT/keys/flathub.gpg" "$FLATHUB_KEY_FPR"

make_workdir "$WORK"
case ",$(findmnt -n -o OPTIONS -T "$WORK")," in
    *,nodev,*|*,noexec,*) die "a pasta $WORK está em um disco montado com nodev ou noexec. Mova o projeto." ;;
esac
free=$(df --output=avail -BG "$WORK" | tail -n 1 | tr -dc 0-9)
[ "$MODE" = check ] || [ "$free" -ge 25 ] || die "é preciso ter 25 GB livres em $WORK; há $free GB."
[ -z "$(mounts_under "$WORK")" ] || die "há montagens de uma construção interrompida. Rode: sudo ./clean.sh"

exec 9>"$WORK/lock"
flock -n 9 || die "outra construção está em andamento."

if [ -n "$SNAPSHOT" ]; then
    [[ "$SNAPSHOT" =~ ^[0-9]{8}T[0-9]{6}Z$ ]] || die "SNAPSHOT deve ter o formato 20261222T000000Z."
    DEBIAN_MIRROR="https://snapshot.debian.org/archive/debian/$SNAPSHOT"
    SECURITY_MIRROR="https://snapshot.debian.org/archive/debian-security/$SNAPSHOT"
    s=$SNAPSHOT
    : "${SOURCE_DATE_EPOCH:=$(date -ud "${s:0:4}-${s:4:2}-${s:6:2} ${s:9:2}:${s:11:2}:${s:13:2}" +%s)}"
fi
: "${SOURCE_DATE_EPOCH:=$(date +%s)}"

# ---------- Ambiente isolado ----------
if [ "$NEW_BUILDER" = yes ] || { [ -d "$BUILDER" ] && [ ! -f "$BUILDER/.ready" ]; }; then
    PERSPICIO_LOCKED=1 "$ROOT/clean.sh" --builder
fi
if [ ! -d "$BUILDER" ]; then
    say "Criando o ambiente isolado ($DISTRIBUTION)"
    mmdebstrap --mode=root --variant=apt --architectures="$ARCHITECTURE" --components=main \
        --keyring="$BUILDER_KEYRING" ${SNAPSHOT:+--aptopt='Acquire::Check-Valid-Until "false"'} \
        --include="$BUILDER_PACKAGES" "$DISTRIBUTION" "$BUILDER" "$DEBIAN_MIRROR" </dev/null
    touch "$BUILDER/.ready"
fi

ENVIRONMENT=()
for v in DISTRIBUTION ARCHITECTURE ARCHIVE_AREAS DEBIAN_MIRROR SECURITY_MIRROR OFFICIAL_DEBIAN_MIRROR \
         OFFICIAL_SECURITY_MIRROR SNAPSHOT PERSPICIO_APT PERSPICIO_KEY_FPR FLATHUB_KEY_FPR KERNEL_PACKAGES \
         KERNEL_FLAVOUR EFI_ID SQUASHFS_COMPRESSION SQUASHFS_LEVEL LIVE_LOCALE LIVE_KEYBOARD LIVE_TIMEZONE \
         TARGET_KEYRING SOURCE_DATE_EPOCH VERSION NAME; do
    ENVIRONMENT+=("--setenv=$v=${!v}")
done
run_in_builder() {
    systemd-nspawn --quiet --directory="$BUILDER" --register=no --keep-unit --console=pipe \
        --capability=all --resolv-conf=copy-host --bind="$LIVE:/work" --bind-ro="$ROOT:/src" \
        --bind="$OUTPUT:/output" --setenv=HOME=/root --setenv=LC_ALL=C.UTF-8 --chdir=/work \
        "${ENVIRONMENT[@]}" "$@" </dev/null
}

mkdir -p "$LIVE" "$OUTPUT"
# Começa do zero e guarda só o cache de pacotes da construção anterior
PERSPICIO_LOCKED=1 "$ROOT/clean.sh" >/dev/null

run_in_builder /src/scripts/prepare.sh
if [ "$MODE" = check ]; then say "Tudo certo para construir."; exit 0; fi

# ---------- Construção ----------
LOG="$OUTPUT/$NAME.log"
say "Construindo a ISO (registro: $LOG)"
start=$SECONDS
if ! run_in_builder lb build > "$LOG" 2>&1; then
    tail -n 40 "$LOG" >&2
    die "a construção falhou. Registro completo: $LOG"
fi
iso=$(find "$LIVE" -maxdepth 1 -name '*.iso' | head -n 1)
[ -n "$iso" ] || die "o live-build terminou sem gerar a ISO. Registro: $LOG"
mv -f "$iso" "$OUTPUT/$NAME.iso"

# Para atualizar um computador já instalado, sem reinstalar
system_deb="perspicio-system_${VERSION}_all.deb"
cp "$LIVE/config/includes.chroot_after_packages/usr/src/perspicio-build/$system_deb" "$OUTPUT/"

say "Conferindo a ISO e gerando o inventário"
run_in_builder /src/scripts/verify-iso.sh "/output/$NAME.iso" --manifest "/output/$NAME.packages.tsv"
(cd "$OUTPUT" && sha256sum "$NAME.iso" > "$NAME.iso.sha256")
[ -z "${SUDO_UID-}" ] || chown "$SUDO_UID:${SUDO_GID:-$SUDO_UID}" "$OUTPUT" "$OUTPUT/$NAME".* "$OUTPUT/$system_deb"

say "Pronto em $(((SECONDS - start) / 60)) min: output/$NAME.iso ($(du -h --apparent-size "$OUTPUT/$NAME.iso" | cut -f1))"
cat "$OUTPUT/$NAME.iso.sha256"
