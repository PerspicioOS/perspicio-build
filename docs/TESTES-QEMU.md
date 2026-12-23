# Testes em QEMU/KVM

```sh
sudo apt install qemu-system-x86 qemu-system-gui qemu-utils ovmf
sudo adduser "$USER" kvm      # depois saia da sessão e entre de novo
```

`scripts/test-qemu.sh` abre a ISO mais recente de `output/`. O disco virtual fica em `~/.cache/perspicio-vm`; os discos do computador não são usados.

## Roteiro

| # | Teste | Comando | O que conferir |
|---|---|---|---|
| 1 | Live em UEFI | `scripts/test-qemu.sh --uefi` | Menu, animação, entrada automática, painel, tema escuro, teclado brasileiro |
| 2 | Instalação em UEFI, Btrfs | No teste 1, abra "Instalar o Perspicio OS" | Termina sem erro |
| 3 | Sistema instalado | `scripts/test-qemu.sh --uefi --installed` | Login com a senha criada; comandos abaixo |
| 4 | BIOS, EXT4 | `--bios`, depois `--bios --installed` | O mesmo |
| 5 | Secure Boot | `--secure-boot`, depois `--secure-boot --installed` | `mokutil --sb-state` responde `enabled` |
| 6 | Sem internet | `--uefi --new-disk --offline` | A instalação termina |
| 7 | Vídeo compatível | Opção "Vídeo compatível" do menu, com `--no-gl` | A sessão abre |

Se a janela não abrir ou a tela ficar preta, use `--no-gl`.

## No sistema instalado

```sh
cat /etc/os-release                      # Perspicio OS
findmnt -t btrfs                         # os seis subvolumes
sudo apt update                          # sem erros nem avisos de assinatura
dpkg -l calamares live-boot live-config  # nenhum instalado
systemctl --failed                       # vazio
free -m                                  # memória 2 minutos depois do login
flatpak remotes                          # flathub
echo $XDG_SESSION_TYPE                   # wayland
```

## Wi-Fi (só em hardware real)

Faça na Live e repita no sistema instalado. Em nenhum momento pode aparecer a carteira do KDE.

| # | Teste | O que conferir |
|---|---|---|
| 1 | Conectar a uma rede nova com senha | Conecta com uma única digitação |
| 2 | `sudo perspicio-wifi status` | "senha no NetworkManager", sem aviso de permissões |
| 3 | Desligar e ligar o Wi-Fi no painel | Reconecta sozinho |
| 4 | Suspender e retomar; depois reiniciar (só no instalado) | Reconecta sozinho |
| 5 | Instalar com a Live conectada ao Wi-Fi | O sistema instalado já inicia conectado |
| 6 | Atualizar uma instalação 0.1.0 com rede guardada | Pede a senha uma vez; depois do reinício, nenhuma |
| 7 | Criar um ponto de acesso pelo painel | Funciona sem pedir a carteira |

```sh
sudo ls -l /etc/NetworkManager/system-connections   # -rw------- root root
pgrep -a kwalletd                                   # vazio
```

## Só em hardware real

Bluetooth, suspensão, som, impressora, scanner, controles de jogo, Vulkan e driver da NVIDIA. No Dell Latitude 3400, comece pela sessão Live em um pendrive.
