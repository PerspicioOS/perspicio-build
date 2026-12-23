# Perspicio Build 0.1.1

Constrói a ISO Alpha do Perspicio OS a partir de uma base mínima do Debian 13 "Trixie" (amd64), com Debian Live Build e Calamares.

## Construir

Em um Debian 13 amd64, com 25 GB livres e internet:

```sh
sudo apt install mmdebstrap systemd-container gpg
sudo ./build.sh --check     # confere chaves e nomes de pacotes em poucos minutos
sudo ./build.sh             # constrói
```

O resultado fica em `output/`:

| Arquivo | Conteúdo |
|---|---|
| `perspicio-os-0.1.1-alpha-amd64.iso` | ISO para pendrive ou máquina virtual |
| `….iso.sha256` | Soma de verificação |
| `perspicio-system_0.1.1_all.deb` | Atualização para computadores já instalados |
| `….packages.tsv` | Inventário: pacote, versão, tamanho, origem e se fica no sistema instalado |
| `….log` | Registro completo |

A ISO é montada dentro de um Debian mínimo próprio, em `work/builder`, aberto com `systemd-nspawn`. No seu Debian, o projeto só escreve em `work/` e `output/`.

Para gravar em um pendrive, descubra o nome dele com `lsblk` e confira duas vezes, porque o comando apaga o disco indicado:

```sh
sudo dd if=output/perspicio-os-0.1.1-alpha-amd64.iso of=/dev/sdX bs=4M status=progress conv=fsync
```

### Construção repetível

`SNAPSHOT` usa os pacotes do Debian de uma data exata, pelo snapshot.debian.org:

```sh
sudo SNAPSHOT=20261222T000000Z ./build.sh --new-builder
```

Isso fixa os pacotes do Debian. O repositório do Perspicio OS guarda só a versão atual de cada pacote, então a repetição exata depende dele não ter mudado. Os demais ajustes estão em `build.conf`.

### Atualizar o código a partir da 0.1.0

Extraia a 0.1.1 em uma pasta nova e construa. Para não baixar tudo de novo, leve a pasta `work/` da anterior antes de construir:

```sh
sudo mv ../perspicio-build-0.1.0/work .
sudo ./build.sh --check && sudo ./build.sh
```

### Atualizar um computador já instalado

A construção também deixa em `output/` o pacote que leva a correção do Wi-Fi a quem instalou a Alpha 0.1.0:

```sh
sudo apt install ./output/perspicio-system_0.1.1_all.deb
sudo apt purge libpam-kwallet5
```

Reinicie. As redes que dependiam da carteira pedem a senha uma última vez.

### Limpar

```sh
sudo ./clean.sh             # guarda os pacotes baixados; veja também --cache, --builder e --all
```

## Conferir e testar

```sh
scripts/verify-iso.sh output/perspicio-os-0.1.1-alpha-amd64.iso   # precisa de xorriso e squashfs-tools
scripts/test-qemu.sh --uefi                                       # veja docs/TESTES-QEMU.md
tests/static.sh                                                   # para quem altera o projeto
```

## Estrutura

| Caminho | Função |
|---|---|
| `build.sh`, `clean.sh`, `build.conf` | Construção, limpeza e ajustes |
| `keys/` | Chaves públicas do repositório oficial e do Flathub |
| `live/package-lists/` | Pacotes por finalidade: base, desktop, aplicativos, hardware, firmware e sessão Live |
| `live/forbidden-packages.list` | Pacotes que não podem entrar |
| `live/hooks/normal/` | Etapas de configuração, na ordem dos números |
| `packages/perspicio-system/` | Ajustes que ficam no sistema instalado |
| `packages/perspicio-live/` | Calamares e sessão Live; a instalação remove este pacote inteiro |
| `scripts/` | Preparação, verificação e teste em máquina virtual |
| `docs/` | Decisões, testes, relatório e pacotes pedidos (`PACOTES.tsv`) |

## Licença

MIT para o código deste projeto, © 2026 Perspicio OS. Cada pacote incluído na ISO mantém a própria licença, disponível em `/usr/share/doc/PACOTE/copyright`. O firmware vem da seção `non-free-firmware` do Debian.
