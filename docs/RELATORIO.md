# Relatório técnico: Perspicio Build

## 0.1.1 (22/12/2026)

A ISO 0.1.0 foi construída e validada em hardware pelo autor do Perspicio OS. A validação mostrou o pedido da carteira do KDE ao conectar ao Wi-Fi.

- **Causa:** conferida no código do plasma-nm 6.3.6. Com a carteira ligada, que é o padrão do KDE, a senha é marcada para ficar nela.
- **Verificado aqui:** análise estática e conversão de redes existentes, com arquivos de exemplo.
- **Não testado aqui:** construção da ISO 0.1.1 e Wi-Fi real. O roteiro está em `TESTES-QEMU.md`.

O restante deste documento descreve a 0.1.0, antes da validação em hardware.

## 0.1.0

22/12/2026

## Situação

**A ISO do Perspicio OS ainda não foi gerada.** O ambiente onde a infraestrutura foi feita não acessa os espelhos do Debian. A construção real deve ser feita no Debian 13, com `sudo ./build.sh`.

Para não entregar a infraestrutura sem prova, ela foi executada por inteiro em uma **simulação com Ubuntu 25.04**, que traz as mesmas séries do Debian 13 em Plasma (6.3), Qt (6.8), Calamares (3.3.14) e live-config (11.0.5). A ISO simulada serviu só aos testes e não é entregue, porque não contém Debian.

## O que a simulação trocou

| Item | No projeto | Na simulação |
|---|---|---|
| Pacotes de sistema | Debian 13 | Ubuntu 25.04 |
| live-build | 1:20250505+deb13u1 | código da versão 20210407, com dois ajustes para o carregador do Ubuntu |
| Firefox ESR e firmware do Debian | Incluídos | Ausentes: não existem no Ubuntu com esses nomes |
| Repositório do Perspicio OS | GitHub Pages | Cópia local dos mesmos pacotes e da mesma assinatura |
| Pasta EFI | `debian` | `ubuntu` |

## Testes na simulação

QEMU sem KVM, com vídeo por software e sem internet.

| Teste | Resultado |
|---|---|
| Construção completa, com hooks e verificação | Passou em cerca de 5 minutos; a única pendência apontada foi a falta esperada do Firefox ESR |
| Live em BIOS e em UEFI com Secure Boot | Animação do Plymouth, entrada automática no Plasma em Wayland, tema escuro, painel e teclado brasileiro |
| Instalação em BIOS, EXT4 | Concluída; o sistema instalado inicia e aceita o login |
| Instalação em UEFI, Btrfs, Secure Boot ligado | Concluída; os seis subvolumes montados e `SecureBoot enabled` no sistema instalado |
| Computador que perdeu a entrada de inicialização | Inicia pela cópia em `EFI/BOOT` |
| Reinstalação do GRUB, como em uma atualização | A pasta EFI continua correta |
| Limpeza do sistema instalado | Sem Calamares, usuário Live ou componentes Live; nenhum serviço com falha |
| Segurança do sistema instalado | Root bloqueado, repositórios com assinatura, identificador próprio da máquina |
| Aplicativos | Fine, Vox, PStore e PConfig abertos ao mesmo tempo no sistema instalado |
| Proteções do `clean.sh` | Passou: sem marcador, com ligação simbólica, com montagem ativa e durante uma construção |

## Medidas da simulação

| Medida | Valor | Meta |
|---|---|---|
| ISO, com todo o firmware do Ubuntu e sem Firefox | 2,0 GB | 1,5 a 2,5 GB |
| Pacotes instalados, na mesma configuração | 3,2 GB | 4 a 6 GB |
| Memória em uso após o login | 927 a 932 MB | 600 a 900 MB |

São referências, não previsões para o Debian. A memória foi medida com vídeo por software, que carrega o desenho das janelas na RAM. O servidor X da tela de login continua aberto durante a sessão e ocupa cerca de 100 MB; é um candidato a redução.

## Defeitos encontrados e corrigidos nos testes

1. O live-config grava a entrada automática com a sessão vazia quando só existe Wayland.
2. O instalador não criava nenhuma partição sem um esquema explícito.
3. Em telas baixas, como a de 768 linhas do Dell Latitude 3400, a janela do instalador crescia e escondia o botão Instalar atrás do painel.
4. O KWin em Wayland ignorava o teclado do sistema e usaria o americano.
5. A cópia de segurança do carregador feita pelo Calamares não inclui o shim e falharia com o Secure Boot.
6. A limpeza final quebrava uma dependência do sistema. Agora ela é simulada durante a construção, que para se algo do sistema for alcançado.

## Não testado

- A versão final deste código, dentro de uma máquina virtual. Depois das instalações acima, mudaram o texto exibido durante a cópia dos arquivos, a criação das ligações para as imagens do instalador e o fundo do menu do GRUB. A ISO simulada foi construída com essas mudanças, mas não foi iniciada.
- A aparência do menu de inicialização da ISO em UEFI.
- Debian 13 real, incluindo os nomes dos pacotes. O `build.sh --check` os confere antes de construir.
- As configurações do Firefox ESR.
- Hardware real: Wi-Fi, Bluetooth, som, suspensão, impressão, scanner, controles, Vulkan e codecs por hardware.
- `perspicio-nvidia install`, a construção com `SNAPSHOT` e atualizações pela internet no sistema instalado.
- Particionamento manual e instalação ao lado do Windows. O item aparece no menu do GRUB pelo `os-prober`.
- Acessibilidade (Orca) e execução de um AppImage.

## Limitações

- **Criptografia de disco:** a opção fica oculta na instalação automática até ser validada.
- **Snapshots:** só a estrutura Btrfs está pronta. Não há recuperação.
- **Textos do resumo:** a tradução brasileira do Calamares mostra "Configure timezone para 1". O erro é dele e não afeta a instalação.
- **Secure Boot com NVIDIA:** exige autorizar uma chave na primeira reinicialização.

## Pontos de atenção no repositório

- A subchave que assina o repositório vence em **21/12/2027**. O pacote `perspicio-archive-keyring` precisa ser atualizado antes disso, ou as instalações deixam de receber atualizações do Perspicio OS.
- PImage, PText, PMedia, PStore e PConfig foram compilados no Ubuntu. As dependências declaradas existem com os mesmos nomes no Debian 13, mas o ideal é recompilar os cinco no Debian antes da versão estável.
- A cópia da chave do Flathub neste projeto vence em 14/06/2027. O `build.sh` baixa a atual e só a aceita se for a mesma chave principal.
