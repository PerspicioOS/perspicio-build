#!/bin/bash
# Conversão de redes Wi-Fi existentes, com arquivos de exemplo
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."
tool=packages/perspicio-system/root/usr/sbin/perspicio-wifi
d=$(mktemp -d); trap 'rm -rf -- "${d:?}"' EXIT
export PERSPICIO_NM_DIR=$d
umask 077
profile() { printf '[connection]\nid=%s\nuuid=%s\ntype=%s\npermissions=user:ana:;\n\n%b\n[ipv4]\nmethod=auto\n' "$1" "$1" "$2" "$3" > "$d/$1.nmconnection"; }
profile carteira wifi '[wifi-security]\nkey-mgmt=wpa-psk\npsk-flags=1\n'
profile empresa wifi '[wifi-security]\nkey-mgmt=wpa-eap\n\n[802-1x]\nidentity=ana\npassword-flags=1\n'
profile guardada wifi '[wifi-security]\nkey-mgmt=sae\npsk=SEGREDO-1\n'
profile perguntar wifi '[wifi-security]\nkey-mgmt=wpa-psk\npsk-flags=2\n'
profile aberta wifi '[wifi]\nssid=aberta\n'
profile trabalho vpn '[vpn]\npassword-flags=1\n'
cp -a "$d" "$d.before"; trap 'rm -rf -- "${d:?}" "${d:?}.before"' EXIT
before=$(sh "$tool" status)
[ "$(grep -c 'depende da carteira' <<<"$before")" = 2 ]
[[ "$before" != *SEGREDO* ]]
sh "$tool" repair >/dev/null
# Só a marca muda; as outras redes, a VPN e o acesso por usuário ficam como estavam
for n in carteira empresa; do
    diff <(sed 's/-flags=1$/-flags=0/' "$d.before/$n.nmconnection") "$d/$n.nmconnection"
done
for n in guardada perguntar aberta trabalho; do cmp "$d.before/$n.nmconnection" "$d/$n.nmconnection"; done
[ -z "$(find "$d" -type f ! -perm 600)" ]
[ -z "$(find "$d" -name '.*' -type f)" ]
sh "$tool" repair | grep -q 'Nenhuma rede'
if sh "$tool" status | grep -q 'depende da carteira'; then exit 1; fi
