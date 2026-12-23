#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Perspicio OS
#
# Roda dentro do ambiente isolado: confere os pacotes e monta a configuração do live-build em /work.
# Chamado pelo build.sh; não é para ser usado sozinho.
set -euo pipefail
# shellcheck source=lib/common.sh
. /src/lib/common.sh
{ [ -f /.ready ] && [ -d /src/live ]; } || die "este script só roda dentro do ambiente do build.sh."
cd /work
export DEBIAN_FRONTEND=noninteractive

# ---------- Fontes do APT do ambiente, iguais às da ISO ----------
install -m 644 /src/keys/perspicio-archive-keyring.gpg /usr/share/keyrings/perspicio-archive-keyring.gpg
find /etc/apt/sources.list.d -type f -delete
: > /etc/apt/sources.list
cat > /etc/apt/sources.list.d/build.sources <<EOF
Types: deb
URIs: $DEBIAN_MIRROR
Suites: $DISTRIBUTION $DISTRIBUTION-updates
Components: $ARCHIVE_AREAS
Signed-By: $TARGET_KEYRING

Types: deb
URIs: $SECURITY_MIRROR
Suites: $DISTRIBUTION-security
Components: $ARCHIVE_AREAS
Signed-By: $TARGET_KEYRING

Types: deb
URIs: $PERSPICIO_APT
Suites: trixie
Components: main
Signed-By: /usr/share/keyrings/perspicio-archive-keyring.gpg
EOF
echo 'Acquire::Retries "3";' > /etc/apt/apt.conf.d/80-perspicio
[ -z "$SNAPSHOT" ] || echo 'Acquire::Check-Valid-Until "false";' >> /etc/apt/apt.conf.d/80-perspicio
say "Atualizando os índices assinados"
apt-get -qq update
apt-get -qq -y upgrade >/dev/null

# ---------- Nomes de pacotes ----------
# Falhar aqui custa segundos; falhar no meio da construção custa uma hora
say "Conferindo os pacotes das listas"
wanted=$(cat /src/live/package-lists/*.list.* | grep -vE '^(#|$)' | sort)
forbidden=$(grep -vE '^(#|$)' /src/live/forbidden-packages.list | sort -u)
missing=
for p in $wanted "$KERNEL_PACKAGES-$KERNEL_FLAVOUR"; do
    policy=$(apt-cache policy "$p")
    [[ "$policy" == *"Candidate: "[!\(]* ]] || missing="$missing $p"
done
[ -z "$missing" ] || die "pacotes que não existem no repositório:$missing"
repeated=$(uniq -d <<<"$wanted")
[ -z "$repeated" ] || die "pacotes repetidos nas listas: $repeated"
overlap=$(comm -12 <(sort -u <<<"$wanted") <(echo "$forbidden"))
[ -z "$overlap" ] || die "pacotes pedidos e proibidos ao mesmo tempo: $overlap"

# ---------- Configuração do live-build ----------
say "Montando a configuração do live-build"
apt_options="--yes -o Acquire::Retries=3"
[ -z "$SNAPSHOT" ] || apt_options="$apt_options -o Acquire::Check-Valid-Until=false"
lb config \
    --mode debian --distribution "$DISTRIBUTION" --architecture "$ARCHITECTURE" --archive-areas "$ARCHIVE_AREAS" \
    --mirror-bootstrap "$DEBIAN_MIRROR" --mirror-chroot "$DEBIAN_MIRROR" --mirror-chroot-security "$SECURITY_MIRROR" \
    --mirror-binary "$OFFICIAL_DEBIAN_MIRROR" --mirror-binary-security "$OFFICIAL_SECURITY_MIRROR" \
    --security true --updates true --backports false \
    --apt-options "$apt_options" --apt-recommends false --apt-indices false --apt-source-archives false --apt-secure true \
    --debootstrap-options "--variant=minbase --include=ca-certificates" \
    --linux-packages "$KERNEL_PACKAGES" --linux-flavours "$KERNEL_FLAVOUR" \
    --firmware-chroot false --firmware-binary false \
    --initramfs live-boot --system live --debian-installer none --memtest none \
    --binary-image iso-hybrid --bootloaders "syslinux,grub-efi" --uefi-secure-boot enable \
    --bootappend-live "boot=live components quiet splash" \
    --chroot-squashfs-compression-type "$SQUASHFS_COMPRESSION" \
    ${SQUASHFS_LEVEL:+--chroot-squashfs-compression-level "$SQUASHFS_LEVEL"} \
    --checksums sha256 --zsync false --cache true --cache-packages true \
    --image-name perspicio-os --iso-application "Perspicio OS $VERSION" --iso-publisher "Perspicio OS; https://github.com/PerspicioOS" \
    --iso-preparer "perspicio-build $VERSION" --iso-volume "PERSPICIO_${VERSION//./_}" > lb-config.log 2>&1 \
    || { cat lb-config.log >&2; die "lb config falhou."; }

cp /src/live/package-lists/* config/package-lists/
for h in /src/live/hooks/normal/*; do install -m 755 "$h" config/hooks/normal/; done

# Repositório do Perspicio OS com Signed-By. O chaveiro vem do pacote oficial, baixado e conferido
# pelo APT com a chave deste projeto, e é instalado antes do primeiro "apt update" da imagem.
mkdir -p config/archives
(cd config/archives && apt-get -qq -o APT::Sandbox::User=root download perspicio-archive-keyring)
cat > config/archives/perspicio.list.chroot <<EOF
deb [arch=amd64 signed-by=/usr/share/keyrings/perspicio-archive-keyring.gpg] $PERSPICIO_APT trixie main
EOF

# Bloqueio dos pacotes proibidos durante a construção (apagado pelo hook 1040)
prefs=config/includes.chroot_before_packages/etc/apt/preferences.d
mkdir -p "$prefs"
printf 'Package: %s\nPin: release *\nPin-Priority: -1\n' "$(tr '\n' ' ' <<<"$forbidden")" > "$prefs/00-perspicio-build"

# ---------- Pacotes locais ----------
stage=config/includes.chroot_after_packages/usr/src/perspicio-build
mkdir -p "$stage"
cp /src/live/forbidden-packages.list "$stage/forbidden.list"
tmp=$(mktemp -d)
flathub=/src/keys/flathub.gpg
# A chave do Flathub é renovada de tempos em tempos: usa a atual se for a mesma chave principal
if curl -fsS --max-time 20 -o "$tmp/flathub.gpg" https://dl.flathub.org/repo/flathub.gpg 2>/dev/null \
    && [ "$(key_fpr "$tmp/flathub.gpg")" = "$FLATHUB_KEY_FPR" ]; then
    flathub="$tmp/flathub.gpg"
else
    warn "sem acesso à chave atual do Flathub; será usada a cópia do projeto."
fi
build_deb() {
    local pkg=$1 dir="$tmp/$1"
    mkdir -p "$dir"
    cp -a "/src/packages/$pkg/root/." "$dir/"
    cp -a "/src/packages/$pkg/DEBIAN" "$dir/"
    mkdir -p "$dir/usr/share/doc/$pkg"
    cp /src/LICENSE "$dir/usr/share/doc/$pkg/copyright"
    [ "$pkg" != perspicio-system ] || install -D -m 644 "$flathub" "$dir/usr/share/perspicio-system/flathub.gpg"
    if [ "$pkg" = perspicio-live ]; then
        # Imagens oficiais do Perspicio Branding, sem cópia nem alteração
        ln -s /usr/share/perspicio-branding/logos/{logo,logo-horizontal,symbol}.svg "$dir/etc/calamares/branding/perspicio/"
        ln -s /usr/share/wallpapers/Perspicio-Dark/contents/images/1920x1080.png "$dir/etc/calamares/branding/perspicio/wallpaper.png"
    fi
    grep -rIlE '@(VERSION|EFI_ID|DISTRIBUTION|ARCHIVE_AREAS|OFFICIAL_[A-Z_]+|DEBIAN_KEYRING)@' "$dir" | xargs -r sed -i \
        -e "s|@VERSION@|$VERSION|g" -e "s|@EFI_ID@|$EFI_ID|g" -e "s|@DISTRIBUTION@|$DISTRIBUTION|g" \
        -e "s|@ARCHIVE_AREAS@|$ARCHIVE_AREAS|g" -e "s|@OFFICIAL_DEBIAN_MIRROR@|$OFFICIAL_DEBIAN_MIRROR|g" \
        -e "s|@OFFICIAL_SECURITY_MIRROR@|$OFFICIAL_SECURITY_MIRROR|g" -e "s|@DEBIAN_KEYRING@|$TARGET_KEYRING|g"
    sed -i "s|@SIZE@|$(du -sk --exclude=DEBIAN "$dir" | cut -f1)|" "$dir/DEBIAN/control"
    chmod -R u=rwX,go=rX "$dir"
    find "$dir" -exec touch --no-dereference --date="@$SOURCE_DATE_EPOCH" {} +
    dpkg-deb --root-owner-group --build "$dir" "$stage/${pkg}_${VERSION}_all.deb" >/dev/null
}
build_deb perspicio-system
build_deb perspicio-live

# Lido pelo hook que escreve o menu de inicialização
cat > perspicio-boot.env <<EOF
LIVE_LOCALE='$LIVE_LOCALE'
LIVE_KEYBOARD='$LIVE_KEYBOARD'
LIVE_TIMEZONE='$LIVE_TIMEZONE'
PERSPICIO_VERSION='$VERSION'
EOF
