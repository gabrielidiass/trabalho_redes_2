# Planejamento do Trabalho Final de Redes II

**Prazo de entrega e apresentação:** 09/12/2026.

As decisões do projeto estão em [definicoes.md](definicoes.md). A implantação e os testes de infraestrutura estão em [srv-infra.md](srv-infra.md).

## 1. Definição de requisitos

- [x] Definir o nome, a atividade e o cenário da organização fictícia. FGS Sistemas, empresa de desenvolvimento web e consultoria de software em Passo Fundo–RS.
- [x] Escolher o sistema operacional das três VMs. Debian 11.
- [x] Definir os nomes, papéis, serviços e interfaces das VMs. `srv-infra` com rede externa e interna, `srv-mail` e `cliente01` apenas na rede interna.
- [x] Definir o domínio do grupo e os nomes dos sites. `g20rc2.com.br`, `www.g20rc2.com.br` e `intranet.g20rc2.com.br`. O enunciado usa `g07rc2.com.br`; o planejamento segue os nomes registrados para o grupo 20.
- [x] Definir a sub-rede interna de Classe B, os IPs fixos internos, o gateway, o DNS, o domínio de busca, a faixa dinâmica e o IP reservado para o cliente. O plano registra a rede `172.20.0.0/16`.
- [x] Definir as zonas DNS direta e reversa e os registros A, MX e PTR.
- [x] Definir o virtualizador, as redes e o endereçamento externo previsto. VirtualBox, LAN `fgs-lan` e Rede NAT `fgs-wan` em `10.20.0.0/24`, com IP fixo `10.20.0.10` e gateway previsto `10.20.0.1`.
- [x] Escolher o MAC manual `02:00:00:20:00:50` para a reserva de `cliente01` e definir o serviço DHCP.
- [x] Definir `glocatelli` como conta SSH nominal do trabalho individual e definir as permissões do compartilhamento `projetos`. `desenvolvimento` lê e grava, `atendimento` só lê.
- [x] Definir o conteúdo do site institucional e da intranet, as contas de acesso à intranet e a CA local FGS Sistemas CA de Laboratório.
- [x] Definir duas contas de e-mail e os parâmetros de acesso ao cliente. SMTP autenticado com STARTTLS na porta 587 e IMAP com TLS na porta 993.
- [x] Definir as duas capturas comentadas e o cenário de investigação nos logs Web. DHCP, redirecionamento HTTP com negociação TLS e recusa de autenticação na intranet.

## 2. Máquinas virtuais, rede e DHCP

- [ ] Criar as três VMs Debian 11 e conectar suas interfaces às redes previstas.
- [x] Conferir no VirtualBox o gateway da WAN em `10.20.0.1` e a ausência de uma rota conflitante para a sub-rede no Windows.
- [x] Configurar os endereços fixos, o encaminhamento de pacotes e o NAT no servidor de infraestrutura.
- [x] Configurar o DHCP na LAN com IP, máscara, gateway, DNS e domínio de busca, incluindo a reserva por MAC.
- [x] Confirmar a concessão reservada e a saída por NAT em uma VM de teste na `fgs-lan`.
- [x] Reiniciar o `srv-infra` e verificar a persistência das regras de rede e dos serviços.
- [ ] Aplicar o MAC reservado ao `cliente01` definitivo e repetir os testes de DHCP e NAT após sua instalação.

## 3. DNS, acesso remoto e compartilhamento

- [x] Implantar no BIND9 as zonas direta e reversa e os registros definidos no plano.
- [x] Validar na VM de teste o DNS recebido via DHCP, as consultas A, MX e PTR e o retorno `NXDOMAIN`.
- [x] Configurar o acesso SSH por chave e validar `sudo` para `glocatelli` no `srv-infra`.
- [ ] Configurar o acesso SSH por chave no `srv-mail` e testar a administração dos dois servidores pelo `cliente01` definitivo.
- [x] Configurar o Samba e testar pela LAN a leitura, a gravação e as negativas previstas.

## 4. Serviço Web

- [x] Publicar os dois sites no mesmo IP com hosts virtuais Apache, conteúdo e configuração próprios.
- [x] Exigir autenticação na intranet e testar o acesso com e sem credenciais válidas.
- [x] Emitir certificados pela CA do laboratório, configurar HTTPS e redirecionar HTTP para HTTPS nos dois sites.
- [x] Validar o nome de cada site e a confiança na CA pela VM de teste.
- [x] Conferir nos logs da intranet o HTTP 401 por senha incorreta e o HTTP 200 após corrigir a credencial.
- [ ] Importar a CA e validar os sites no navegador do `cliente01` definitivo.

## 5. Serviço de e-mail

- [ ] Configurar Postfix para envio por SMTP autenticado e Dovecot para leitura por IMAP com TLS.
- [ ] Criar pelo menos duas contas do domínio e configurar o cliente de e-mail.
- [ ] Enviar uma mensagem de uma conta para a outra no cliente e lê-la por IMAP.
- [ ] Registrar os logs da transação e preparar a explicação da relação entre a entrega e o registro MX.

## 6. Validação integrada e entregáveis

- [ ] Ensaiar o roteiro da apresentação com o cliente sem configuração manual de IP e repetir as verificações após reiniciar as VMs.
- [ ] Produzir o diagrama da topologia e revisar o plano de endereçamento com os dados efetivamente implantados.
- [ ] Montar o repositório com arquivos de configuração, scripts usados e instruções de reconstrução, sem incluir senhas ou chaves privadas.
- [x] Registrar as [capturas comentadas de DHCP e HTTP/TLS](evidencias-srv-infra/README.md), com as etapas dos protocolos.
- [ ] Escrever o relatório técnico curto com as decisões, os problemas encontrados e as respectivas correções.

## 7. Apresentação e defesa oral

- [ ] Começar com o cliente sem IP configurado manualmente e demonstrar a obtenção do endereço por DHCP, identificando gateway e DNS.
- [ ] Resolver os nomes dos dois sites e consultar o registro MX.
- [ ] Demonstrar o acesso SSH e testar as permissões do compartilhamento.
- [ ] Acessar os dois sites, autenticar na intranet e validar o HTTPS.
- [ ] Enviar e ler uma mensagem no cliente de e-mail.
- [ ] Apresentar as evidências dos testes e responder às perguntas do professor na defesa individual.
