# Nome e Atividade da organização fictícia
A FGS Sistemas é uma empresa fictícia de tecnologia localizada em Passo Fundo–RS, especializada no desenvolvimento de sistemas web e na consultoria de software para pequenas empresas. A organização utiliza uma rede interna para compartilhar arquivos, acessar ferramentas corporativas e trocar e-mails entre colaboradores. 

O trabalho está sendo realizado individualmente. A conta nominal de administração é `glocatelli`.

# Nomes WEB
www.g20rc2.com.br e intranet.g20rc2.com.br

# ISOs
as 3 máquinas usarão Debian 11

# Máquinas

| Máquina | Nome sugerido | Serviços ou aplicações | Interfaces de rede | Endereçamento exigido |
| --- | --- | --- | --- | --- |
| 1 — Infraestrutura | `srv-infra` | Roteamento/NAT, DHCP, DNS com BIND9, SSH, Apache e compartilhamento com Samba | Duas (externa e interna) | IP fixo |
| 2 — E-mail | `srv-mail` | SMTP com Postfix, IMAP com Dovecot e SSH para administração | Uma (interna) | IP fixo |
| 3 — Cliente | `cliente01` | Navegador, cliente de arquivos, cliente de e-mail e cliente SSH | Uma (interna) | IP via DHCP |

# Plano de endereçamento

A rede interna usa o bloco privado `172.20.0.0/16` (máscara `255.255.0.0`), conforme o requisito de Classe B. O terceiro octeto `20` nos endereços dos hosts identifica o grupo 20 dentro da sub-rede.

| Parâmetro | Valor |
| --- | --- |
| Endereço de rede | `172.20.0.0` |
| Broadcast | `172.20.255.255` |
| Gateway interno e servidor DNS | `172.20.20.1` |
| Domínio de busca | `g20rc2.com.br` |
| Faixa DHCP dinâmica | `172.20.20.100` a `172.20.20.199` |
| Reserva DHCP de `cliente01` | `172.20.20.50`, vinculada ao MAC manual `02:00:00:20:00:50` |

| Máquina | Interface | IPv4 | Gateway padrão |
| --- | --- | --- | --- |
| `srv-infra` | Interna | `172.20.20.1/16` fixo | Pela interface externa |
| `srv-infra` | Externa | `10.20.0.10/24` fixo, previsto | `10.20.0.1`, previsto, a conferir no virtualizador |
| `srv-mail` | Interna | `172.20.20.2/16` fixo | `172.20.20.1` |
| `cliente01` | Interna | `172.20.20.50/16` via reserva DHCP | `172.20.20.1` via DHCP |

O DHCP deve entregar IP, máscara, gateway, DNS e domínio de busca pela rede interna. Os IPs fixos internos e a reserva ficam fora da faixa dinâmica. O `srv-mail` usa `172.20.20.1` como DNS. O `srv-infra` encaminha o tráfego da LAN e aplica NAT na saída pela interface externa. A rede externa deve usar uma sub-rede sem sobreposição com `172.20.0.0/16`.

## Virtualização e DHCP

- Usar o VirtualBox, conforme o laboratório da disciplina. Conectar as três VMs à Rede Interna `fgs-lan`. Conectar somente a segunda rede de `srv-infra` (interface externa) à Rede NAT `fgs-wan`.
- Configurar `fgs-wan` com o bloco `10.20.0.0/24` e DHCP desativado. Antes de aplicar o IP fixo, conferir o gateway efetivo e possíveis conflitos com redes usadas no host.
- Atribuir manualmente o MAC `02:00:00:20:00:50` ao adaptador interno de `cliente01` e conferir se é único na LAN. O cliente permanece configurado para DHCP.
- Usar `isc-dhcp-server` no Debian 11, escutando somente na LAN, com concessão padrão de 600 segundos e máxima de 7.200 segundos, como na fonte de DHCP da disciplina.
- Ativar o encaminhamento IPv4 de forma persistente e aplicar NAT de saída somente para a LAN pela interface externa. A rota padrão de `srv-infra` passa pelo gateway da Rede NAT.

## Registros DNS

| Zona | Tipo | Nome | Destino |
| --- | --- | --- | --- |
| `g20rc2.com.br` | A | `srv-infra`, `www` e `intranet` (um registro por nome) | `172.20.20.1` |
| `g20rc2.com.br` | A | `srv-mail` e `mail` (um registro por nome) | `172.20.20.2` |
| `g20rc2.com.br` | A | `cliente01` | `172.20.20.50` |
| `g20rc2.com.br` | MX | `@` | `10 mail.g20rc2.com.br.` |
| `20.172.in-addr.arpa` | PTR | `1.20` | `srv-infra.g20rc2.com.br.` |
| `20.172.in-addr.arpa` | PTR | `2.20` | `mail.g20rc2.com.br.` |
| `20.172.in-addr.arpa` | PTR | `50.20` | `cliente01.g20rc2.com.br.` |

As duas zonas terão SOA e NS apontando para `srv-infra.g20rc2.com.br.` como servidor primário. O BIND9 atenderá consultas da LAN e do próprio servidor. Para o teste de nome inexistente, consultar `inexistente.g20rc2.com.br` e verificar o retorno `NXDOMAIN`.

## Administração e compartilhamento

- Usar OpenSSH na porta TCP 22 pela LAN. Criar a conta nominal `glocatelli` em ambos os servidores, com privilégios administrativos via `sudo` e autenticação por chave pública. Bloquear login remoto direto de root e desabilitar autenticação por senha após validar o acesso por chave.
- Publicar o compartilhamento Samba `projetos`, a partir de `/srv/samba/projetos`, em `smb://srv-infra.g20rc2.com.br/projetos`. Usar `desenvolvimento` para leitura e gravação e `atendimento` para somente leitura. Restringir o acesso a essas contas e alinhar as permissões do diretório às do Samba.
- Validar no cliente com `smbclient`. `desenvolvimento` deve ler e gravar um arquivo, `atendimento` deve ler e receber uma negativa ao tentar gravar, e uma tentativa como convidado deve ser recusada.

## Sites e certificados

- `www.g20rc2.com.br` será o site institucional da FGS Sistemas, com apresentação da empresa, serviços de desenvolvimento web e consultoria e localização. DocumentRoot em `/var/www/fgs-www`, com acesso livre na LAN.
- `intranet.g20rc2.com.br` terá avisos internos e instruções de acesso ao compartilhamento e ao e-mail. DocumentRoot em `/var/www/fgs-intranet`, com autenticação HTTP Basic sobre HTTPS e usuários de laboratório `desenvolvimento` e `atendimento`.
- Publicar ambos no IP `172.20.20.1` em hosts virtuais Apache por nome. A porta TCP 80 redirecionará cada nome para sua URL HTTPS na porta TCP 443. Cada host virtual terá arquivos próprios de acesso e erro em `/var/log/apache2/`.
- Criar a autoridade certificadora **FGS Sistemas CA de Laboratório** com OpenSSL. Emitir certificados separados com o nome DNS correspondente no SAN de cada site e outro para `mail.g20rc2.com.br`. Importar apenas o certificado público da CA no cliente e conferir a confiança no navegador e no cliente de e-mail.
- Para a investigação de falha Web, reproduzir uma recusa por credenciais inválidas na intranet, correlacionar o status HTTP 401 com os logs do host virtual e validar o acesso com credenciais corretas.

## E-mail

Usar Postfix e Dovecot em `srv-mail`, com caixas locais em Maildir para as contas `desenvolvimento@g20rc2.com.br` e `atendimento@g20rc2.com.br`.

| Função | Servidor | Porta | Segurança |
| --- | --- | --- | --- |
| Envio pelo cliente | `mail.g20rc2.com.br` | TCP 587 | STARTTLS obrigatório e autenticação SMTP via Dovecot |
| Leitura pelo cliente | `mail.g20rc2.com.br` | TCP 993 | IMAP com TLS desde a conexão e autenticação |

O MX anuncia `mail.g20rc2.com.br` como destino SMTP do domínio para outros servidores. Na demonstração, o cliente envia pela porta 587 e o Postfix entrega entre duas caixas do próprio domínio localmente. Relacionar o MX à função do servidor e usar o identificador de fila nos logs para mostrar o caminho da mensagem demonstrada.

## Evidências previstas

- Capturar DHCP na interface interna de `cliente01` em uma primeira concessão e identificar Discover, Offer, Request e ACK, o IP reservado e as opções entregues.
- Capturar o redirecionamento HTTP do site institucional e a conexão TLS subsequente. Identificar a resposta de redirecionamento, o destino HTTPS e as mensagens iniciais da negociação TLS. Registrar em separado a validação do nome e da confiança no navegador.
- Usar contas e conteúdo fictícios. Manter senhas, arquivos de credenciais e chaves privadas fora do repositório.

