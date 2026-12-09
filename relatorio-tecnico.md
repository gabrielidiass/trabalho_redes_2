# Relatório técnico — Trabalho Final de Redes II

## Decisões de implantação

A FGS Sistemas usa três máquinas Debian 11: `srv-infra` para roteamento/NAT, DHCP, DNS, SSH, Apache e Samba; `srv-mail` para SMTP e IMAP; e `cliente01` como estação. A rede interna é `172.20.0.0/16`. O servidor de infraestrutura tem `172.20.20.1`, o de e-mail `172.20.20.2`, e o cliente recebe `172.20.20.50` por reserva DHCP vinculada ao MAC `02:00:00:20:00:50`. A interface externa do servidor de infraestrutura usa `10.20.0.10/24` na Rede NAT. O [diagrama](topologia.md) e o [plano de endereçamento](organizacao/definicoes.md) registram os detalhes.

O BIND9 publica os nomes dos dois sites, do servidor de e-mail e o MX do domínio `g20rc2.com.br`, além da zona reversa. O Apache separa os sites por nome, redireciona HTTP para HTTPS, exige autenticação na intranet e mantém logs por site. Uma CA local assina os certificados. O Samba oferece o compartilhamento `projetos`, com escrita para Desenvolvimento e leitura para Atendimento. O Postfix recebe e entrega mensagens locais; o envio pelo cliente usa SMTP autenticado com STARTTLS na porta 587, e a leitura usa IMAP com TLS na porta 993. A administração dos servidores usa SSH por chave.

## Problemas encontrados e correções

Na instalação do BIND9, as consultas externas com DNSSEC falharam porque o arquivo `bind.keys` instalado continha apenas uma âncora antiga. A configuração passou a usar as âncoras do pacote `dns-root-data`; as consultas externas voltaram a responder. No primeiro boot da estação, a senha criada pelo preseed não funcionou. A senha foi reaplicada pelo console de recuperação; depois, login e `sudo` foram validados. Uma tentativa de acesso à intranet com senha incorreta retornou HTTP 401. O log exclusivo da intranet apontou `Password Mismatch`; com a credencial correta, o acesso retornou 200. Os registros detalhados estão nos [relatórios da infraestrutura](organizacao/srv-infra.md) e da [estação](organizacao/cliente01.md).

## Verificação e reconstrução

As [capturas comentadas](organizacao/evidencias-srv-infra/README.md) identificam Discover, Offer, Request e ACK do DHCP e o redirecionamento HTTP seguido do início da negociação TLS. A [evidência de e-mail](organizacao/evidencias-srv-mail/README.md) relaciona o MX, a autenticação SMTP, o identificador de fila, a entrega local e a leitura por IMAP. Os relatórios registram testes após reinicialização. Para reconstruir as VMs, siga as [instruções de instalação](organizacao/criacao-das-maquinas-virtuais.md), os relatórios de [infraestrutura](organizacao/srv-infra.md), [e-mail](organizacao/srv-mail.md) e [cliente](organizacao/cliente01.md), e os scripts em `organizacao/`. As senhas e chaves privadas devem ser criadas localmente e não fazem parte do repositório.
