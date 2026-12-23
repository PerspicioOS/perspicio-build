#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Perspicio OS
#
# Testa a ISO em uma máquina virtual QEMU/KVM. Nada é escrito nos discos do computador: o disco
# virtual fica em ~/.cache/perspicio-vm.
set -euo pipefail
HERE=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
# shellcheck source=lib/common.sh
. "$HERE/lib/common.sh"

usage() {
    cat <<EOF
Uso: scripts/test-qemu.sh [opções] [ISO]

  --uefi          inicia em UEFI (padrão)
  --secure-boot   inicia em UEFI com o Secure Boot ligado
  --bios          inicia em BIOS legado
  --installed     inicia pelo disco virtual, sem a ISO, depois de instalar
  --new-disk      recria o disco virtual vazio
  --ram MB        memória da máquina virtual (padrão: 4096)
  --offline       sem rede, para testar a instalação sem internet
  --no-gl         sem aceleração 3D

Cada modo (uefi, secure-boot, bios) tem o seu disco. Sem ISO, usa a mais recente de output/.
EOF
}
mode=uefi installed=no new=no ram=4096 net=yes gl=yes iso=
while [ $# -gt 0 ]; do
    case "$1" in
        --uefi|--bios|--secure-boot) mode=${1#--} ;;
        --installed) installed=yes ;;
        --new-disk) new=yes ;;
        --ram) ram=${2:?}; shift ;;
        --offline) net=no ;;
        --no-gl) gl=no ;;
        -h|--help) usage; exit 0 ;;
        -*) usage >&2; exit 2 ;;
        *) iso=$1 ;;
    esac
    shift
done
command -v qemu-system-x86_64 >/dev/null || die "instale o QEMU: sudo apt install qemu-system-x86 qemu-system-gui qemu-utils ovmf"

vm="${PERSPICIO_VM_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/perspicio-vm}"
mkdir -p "$vm"
disk="$vm/$mode.qcow2"
if [ "$new" = yes ] || [ ! -f "$disk" ]; then
    qemu-img create -q -f qcow2 "$disk" 40G
    rm -f "${vm:?}/$mode.vars.fd"
fi

# shellcheck disable=SC2054
args=(-name "Perspicio OS ($mode)" -smp 4 -m "$ram" -device qemu-xhci -device usb-tablet
      -audiodev pipewire,id=snd -device intel-hda -device hda-duplex,audiodev=snd
      -drive "file=$disk,if=virtio,format=qcow2,discard=unmap")
if [ -w /dev/kvm ]; then
    args+=(-accel kvm -cpu host)
else
    warn "sem acesso ao KVM: será muito lento. Ative a virtualização na BIOS e rode: sudo adduser $USER kvm"
    args+=(-accel tcg -cpu Nehalem)
fi
if [ "$gl" = yes ]; then args+=(-device virtio-vga-gl -display "gtk,gl=on"); else args+=(-device virtio-vga -display gtk); fi
if [ "$net" = yes ]; then args+=(-nic "user,model=virtio-net-pci"); else args+=(-nic none); fi

case "$mode" in
    uefi) code=/usr/share/OVMF/OVMF_CODE_4M.fd vars=/usr/share/OVMF/OVMF_VARS_4M.fd ;;
    secure-boot) code=/usr/share/OVMF/OVMF_CODE_4M.ms.fd vars=/usr/share/OVMF/OVMF_VARS_4M.ms.fd ;;
esac
if [ "$mode" != bios ]; then
    [ -f "$code" ] || die "falta o firmware UEFI: sudo apt install ovmf"
    [ -f "$vm/$mode.vars.fd" ] || cp "$vars" "$vm/$mode.vars.fd"
    # shellcheck disable=SC2054
    args+=(-machine "q35,smm=on" -global driver=cfi.pflash01,property=secure,value=on
           -drive "if=pflash,format=raw,readonly=on,file=$code" -drive "if=pflash,format=raw,file=$vm/$mode.vars.fd")
fi
if [ "$installed" = no ]; then
    [ -n "$iso" ] || iso=$(find "$HERE/output" -maxdepth 1 -name '*.iso' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -n 1 | cut -d' ' -f2-)
    [ -f "$iso" ] || die "nenhuma ISO encontrada. Construa com: sudo ./build.sh"
    args+=(-cdrom "$iso" -boot d)
fi
exec qemu-system-x86_64 "${args[@]}"
