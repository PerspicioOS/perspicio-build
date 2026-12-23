# Decisões da ISO

## Repositórios e assinaturas

- O APT confere todas as assinaturas, inclusive durante a construção. O repositório do Perspicio OS usa `Signed-By` com a chave `9288 35D6 B189 5DBE F26A 6A0B DA71 42CE A485 8DE9`, conferida pelo `build.sh`.
- `sources.list` do sistema instalado: `trixie`, `trixie-updates` e `trixie-security`, com `main` e `non-free-firmware`. As seções `contrib` e `non-free` só são ativadas pelo `perspicio-nvidia install`.
- A chave da ISO é pública. A construção para se encontrar uma chave privada.

## Minimalismo

- Os pacotes recomendados ficam desligados na construção, e os que fazem falta estão nas listas. No sistema instalado, o APT volta ao padrão do Debian.
- Os pacotes proibidos são bloqueados no APT durante a construção. O bloqueio não vai para a ISO.
- `gdb` não está na lista de proibidos porque o Plasma pode exigi-lo para tratar falhas.
- Scanners funcionam (SANE, USB e rede), mas nenhum aplicativo de digitalização vem instalado: não há um nativo. O Skanpage está na PStore.
- O `perspicio-desktop` recomenda os aplicativos nativos em vez de exigi-los. A lista `30-apps` os pede um a um.

## Inicialização

- **Pasta EFI:** o GRUB assinado do Debian só procura a configuração em `EFI/debian`. O nome "Perspicio OS" aparece no menu, mas a pasta continua `debian`. Sem isso, o Secure Boot deixaria de funcionar.
- **Dois GRUBs na ISO:** `grub-pc` e `grub-efi-amd64` não convivem. Os dois vão na ISO, e o instalador escolhe um, sem internet.
- **os-release:** o live-build desvia esse arquivo durante a construção (bug 1111039 do Debian). O instalador desfaz o desvio e só então aplica o `perspicio-identity`.

## Btrfs

| Subvolume | Ponto de montagem |
|---|---|
| `@` | `/` |
| `@home` | `/home` |
| `@snapshots` | `/.snapshots` |
| `@log` | `/var/log` |
| `@cache` | `/var/cache` |
| `@flatpak` | `/var/lib/flatpak` |

O desenho permite que uma futura restauração de `@` não mexa em arquivos pessoais, registros e aplicativos Flatpak. **Não há recuperação por snapshots nesta versão.**

A memória comprimida (zram) substitui a partição de troca. Quem quiser hibernar escolhe a troca no instalador.

## Privacidade

- O instalador não localiza a pessoa pelo IP, não testa a conexão em sites externos e não oferece envio de registros.
- O Firefox recebe valores iniciais em `/etc/firefox-esr/perspicio.js`, e não políticas: tudo pode ser mudado, sem o aviso "gerenciado pela sua organização". A proteção contra rastreamento fica no nível Padrão, para não quebrar sites.
- O pacote do Debian que consulta um servidor para detectar redes com página de login não é instalado. Em hotéis e aeroportos, a página pode não abrir sozinha.

## Senhas de Wi-Fi

- O Plasma guarda a senha na carteira quando ela está ligada e, se estiver desligada, no NetworkManager. `/etc/xdg/kwalletrc` a desliga para todos os usuários; cada pessoa pode religá-la na própria conta.
- As senhas ficam em `/etc/NetworkManager/system-connections`, em arquivos que só o root lê (`600`). Não são cifradas: quem retirar um disco sem criptografia consegue lê-las.
- Nenhuma regra do Polkit foi alterada. O NetworkManager já autoriza os grupos `sudo` (conta criada na instalação) e `netdev` (sessão Live). Uma conta extra fora deles usa as redes já guardadas, mas seria perguntada a cada conexão nas que ela mesma criar; `sudo adduser NOME netdev` resolve.
- As bibliotecas do KWallet ficam, porque `plasma-nm`, `plasma-workspace` e `kio` dependem delas.
- Sem a carteira, aplicativos que a usariam pedem a senha de novo ou guardam do próprio jeito. Isso inclui pastas de rede e VPNs marcadas para guardar a senha só para um usuário.

## NVIDIA

`sudo perspicio-nvidia install` ativa `contrib` e `non-free`, pergunta ao `nvidia-detect` qual driver serve, instala e orienta sobre o Secure Boot. Sem o comando, o sistema usa o nouveau. Placas mais novas que o driver do Debian 13 continuam no nouveau, com um aviso.
