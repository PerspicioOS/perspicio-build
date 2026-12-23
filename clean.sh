#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Perspicio OS
#
# Apaga os arquivos temporários da construção. Só mexe na pasta work/ deste projeto, só se ela tiver
# o marcador criado pelo build.sh, e nunca atravessa outro disco ou uma montagem ativa.
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
# shellcheck source=lib/common.sh
. "$ROOT/lib/common.sh"
WORK="${ROOT:?}/work"

usage() {
    cat <<EOF
Uso: sudo ./clean.sh [opção]

  (nenhuma)    apaga a construção atual e guarda os pacotes baixados
  --cache      apaga também os pacotes baixados
  --builder    apaga só o ambiente isolado
  --all        apaga todo o conteúdo de work/

As ISOs prontas, em output/, nunca são apagadas.
EOF
}
mode=${1-build}
[ $# -le 1 ] || { usage >&2; exit 2; }
case "$mode" in build|--cache|--builder|--all) ;; -h|--help) usage; exit 0 ;; *) usage >&2; exit 2 ;; esac

need_root
if [ ! -e "$WORK" ] && [ ! -L "$WORK" ]; then say "Nada a limpar."; exit 0; fi
[ ! -L "$WORK" ] || die "$WORK é uma ligação simbólica; nada foi apagado."
{ [ -d "$WORK" ] && [ -f "$WORK/$MARKER" ]; } || die "$WORK não foi criada pelo build.sh; nada foi apagado."
[ "$(readlink -f "$WORK")" = "$ROOT/work" ] || die "caminho inesperado; nada foi apagado."

# O build.sh já tem a trava quando chama este script
if [ -z "${PERSPICIO_LOCKED-}" ]; then
    exec 8>"$WORK/lock"
    flock -n 8 || die "há uma construção em andamento; nada foi apagado."
fi

while read -r m; do
    [ -z "$m" ] || umount "$m" || die "não foi possível desmontar $m; nada foi apagado."
done < <(mounts_under "$WORK")
[ -z "$(mounts_under "$WORK")" ] || die "ainda há montagens em $WORK; nada foi apagado."

# Apaga work/NOME, que precisa ser uma pasta de verdade
remove() {
    local name=${1:?}
    [ ! -L "$WORK/$name" ] || die "$WORK/$name é uma ligação simbólica; nada foi apagado."
    [ ! -d "$WORK/$name" ] || rm -rf --one-file-system --preserve-root=all -- "${WORK:?}/${name:?}"
}
case "$mode" in
    build)
        [ ! -L "$WORK/live" ] || die "$WORK/live é uma ligação simbólica; nada foi apagado."
        if [ -d "$WORK/live" ]; then
            find "${WORK:?}/live" -xdev -mindepth 1 ! -path "$WORK/live/cache" ! -path "$WORK/live/cache/*" -delete
        fi ;;
    --cache) remove live ;;
    --builder) remove builder ;;
    --all) remove live; remove builder ;;
esac
say "Limpeza concluída."
