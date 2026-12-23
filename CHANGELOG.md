# Histórico

## 0.1.1 (22/12/2026)

- Corrigido: ao conectar ao Wi-Fi, o sistema pedia a configuração da carteira do KDE (KWallet). A carteira vem desligada na Live e no sistema instalado, e as senhas ficam no NetworkManager.
- Removido `libpam-kwallet5`, que abria a carteira no login. As bibliotecas do KWallet continuam, porque o Plasma depende delas.
- Novo comando `perspicio-wifi`: mostra onde cada rede guarda a senha e corrige as que dependiam da carteira.
- A construção confere a carteira desligada e a autorização do Polkit, e gera o pacote para atualizar computadores já instalados.

## 0.1.0 (22/12/2026)

Primeira versão da infraestrutura:

- Construção isolada da ISO Alpha amd64, com inventário, SHA256 e verificação automática.
- Plasma 6 em Wayland, aplicativos nativos, Firefox ESR, Flatpak com Flathub, suporte a AppImage e base para jogos.
- Calamares com a identidade do Perspicio OS, para UEFI e BIOS, em Btrfs ou EXT4.
- Pacotes `perspicio-system` e `perspicio-live`.
