# srv-mail — Criação e instalação

Servidor de e-mail da FGS Sistemas no Trabalho Final de Redes II. A VM usa o nome `srv-mail.g20rc2.com.br`. Os clientes de e-mail usarão `mail.g20rc2.com.br`. [Topologia](../topologia.md) · [Relatório da srv-infra](srv-infra.md) · [Relatório da cliente01](cliente01.md)

## Máquina virtual

| Item | Configuração |
| --- | --- |
| Arquivos | `srv-mail/srv-mail.vbox` e `srv-mail/srv-mail.vdi` |
| Recursos | 1 vCPU, 1.024 MiB de RAM e VDI SATA dinâmico de 20 GiB |
| Firmware | BIOS |
| Rede | Adaptador 1 em Rede Interna `fgs-lan`, cabo conectado e MAC `08:00:27:75:6D:3C` |
| IPv4 fixo | `172.20.20.2/16` |
| Gateway e DNS | `172.20.20.1` (`srv-infra`), com domínio de busca `g20rc2.com.br` |

## Instalação

1. Usar o DVD local `debian-11.11.0-amd64-DVD-1.iso`. A instalação automatizada usa uma VISO do VirtualBox com o DVD e um preseed, executa o instalador em modo texto e grava a configuração de rede estática. Para repetir manualmente, selecionar o particionamento assistido no VDI inteiro, instalar o GRUB em `/dev/sda` e selecionar utilitários padrão e servidor SSH. [Roteiro de instalação](criacao-das-maquinas-virtuais.md#4-instale-o-debian-e-configure-os-endereços) · [Guia do instalador Debian 11](https://www.debian.org/releases/bullseye/amd64/install.en.pdf#page=83)
2. Aplicar à VM os ajustes de compatibilidade deste host com VirtualBox e Hyper-V. A instalação usa AVX e AVX2 desativados e `module_blacklist=raid6_pq,btrfs` na linha do kernel. Para persistir o parâmetro no Debian, acrescentá-lo em `/etc/default/grub.d/90-fgs-virtualbox.cfg` e executar `update-grub`. [Ocorrências da cliente01](cliente01.md#6-corrigir-o-primeiro-boot-e-o-acesso-local)
3. Usar `glocatelli` como conta administrativa com `sudo`. A instalação automatizada salva a senha do console e do `sudo`, protegida por DPAPI, em `%LOCALAPPDATA%\FGS Sistemas\srv-mail.credential`. Para consultá-la, use a mesma conta Windows da instalação, pelo procedimento do relatório da `cliente01`, trocando o nome do arquivo de credencial. [Acesso local da cliente01](cliente01.md#6-corrigir-o-primeiro-boot-e-o-acesso-local)

## Validação em 08/12/2026

| Verificação | Resultado observado |
| --- | --- |
| Boot | Debian 11.11 em modo texto, kernel `5.10.0-32-amd64` e raiz ext4 em `/dev/sda1` |
| Acesso local | Login com `glocatelli`, `sudo` confirmado e conta `root` bloqueada |
| Rede | `enp0s3` com IP fixo `172.20.20.2/16`, rota padrão e DNS em `172.20.20.1` e domínio de busca `g20rc2.com.br` |
| DNS | A de `srv-mail` e `mail` em `172.20.20.2`, MX `10 mail.g20rc2.com.br.` e PTR `mail.g20rc2.com.br.` |
| NAT | Gateway respondeu ao `ping` e o acesso HTTPS a `deb.debian.org` devolveu HTTP 200 |
| APT e fuso | `apt-get update` concluiu com código `0` para `bullseye` e `bullseye-security`. O sistema registrou `America/Sao_Paulo`. |
| OpenSSH | Ativo em `172.20.20.2:22`, com autenticação por chave exigida. A chave pública ED25519 da `cliente01` já estava instalada para `glocatelli` no grupo `fgs-ssh`. O login pela LAN a partir de `172.20.20.50` e o retorno `0` de `sudo id -u` foram confirmados. [Teste da estação](cliente01.md#8-validar-a-estação-após-a-reinicialização) |

Após os testes, o console serial temporário foi desabilitado e a VISO foi desvinculada. A VM reiniciou pelo VDI, com a unidade óptica vazia, e ficou ligada na tela de login do console.

## Serviço de e-mail

O Postfix 3.5.25 recebe e entrega mensagens do domínio `g20rc2.com.br` em caixas Maildir locais. O Dovecot 2.3.13 atende a leitura por IMAP e fornece o socket SASL usado pelo Postfix. Os dois serviços iniciam com o sistema.

| Uso | Host e porta | Segurança |
| --- | --- | --- |
| Recebimento entre servidores SMTP | `mail.g20rc2.com.br:25` | STARTTLS disponível e entrega para o domínio local |
| Envio no Thunderbird | `mail.g20rc2.com.br:587` | STARTTLS obrigatório, senha normal via SASL |
| Leitura no Thunderbird | `mail.g20rc2.com.br:993` | SSL/TLS desde a conexão, senha normal |

As contas `desenvolvimento@g20rc2.com.br` e `atendimento@g20rc2.com.br` usam o endereço completo como usuário no Thunderbird da `cliente01`. O Dovecot usa o nome local para autenticar via PAM e exige associação ao grupo `fgs-mail`. Ambas as contas têm shell `/usr/sbin/nologin` e Maildir privado. As senhas foram geradas separadamente e estão protegidas por DPAPI em `%LOCALAPPDATA%\FGS Sistemas\mail-desenvolvimento.credential` e `%LOCALAPPDATA%\FGS Sistemas\mail-atendimento.credential`. O perfil do Thunderbird lembra as credenciais das duas contas.

O par TLS previamente emitido pela CA do laboratório foi copiado da `srv-infra` pelo canal SSH, com a `cliente01` encaminhando o fluxo ao servidor de e-mail. O certificado contém `DNS:mail.g20rc2.com.br` no SAN e foi validado pela CA. A chave de serviço está em `/etc/ssl/private/mail.g20rc2.com.br.key`, com modo `0600` e proprietário `root:root`. A porta 143 está desabilitada. O Postfix escuta no IP da rede interna e no loopback. O Dovecot escuta no IP da rede interna. [Integração SASL](https://doc.dovecot.org/main/howto/sasl/postfix.html) · [Controle de relay no Postfix](https://www.postfix.org/SMTPD_ACCESS_README.html)

### Reconstrução

Na `srv-mail`, execute o [script de configuração](configurar-srv-mail.sh) como root e forneça os caminhos do certificado de serviço, da chave correspondente e do certificado público da CA. Para uma instalação nova, defina as senhas das contas com `passwd`.

```bash
sudo sh configurar-srv-mail.sh /caminho/seguro/mail.g20rc2.com.br.crt \
  /caminho/seguro/mail.g20rc2.com.br.key /caminho/fgs-sistemas-laboratorio.crt
sudo passwd desenvolvimento
sudo passwd atendimento
sudo postfix check
sudo postconf -n
sudo postconf -Mf
sudo postconf -P | grep '^submission/'
sudo doveconf -n
sudo ss -ltnp '( sport = :25 or sport = :587 or sport = :993 )'
```

O script configura `/etc/postfix/main.cf`, `/etc/postfix/master.cf`, `/etc/dovecot/conf.d/99-fgs-mail.conf` e `/etc/pam.d/dovecot`. A configuração da `cliente01` fornece a CA ao Thunderbird e o arquivo de descoberta com as portas e opções da tabela. [Configuração da cliente01](cliente01.md)

### Evidências

Em 08/12/2026, o Thunderbird enviou e abriu a mensagem **Redes II - teste de entrega SMTP e IMAP**. O Postfix atribuiu o ID de fila `E1C83FF8AC`, autenticou a conta de desenvolvimento e registrou `relay=local` e `status=sent` para a caixa de atendimento. Uma consulta IMAP em modo somente leitura confirmou a marca `\Seen` e o mesmo `Message-ID` registrado nos logs.

Após reiniciar a `srv-mail` pelo VDI, os serviços voltaram ativos e a mensagem original permaneceu na caixa. Uma segunda mensagem foi aceita no alvo do MX pela porta 25 com ID de fila `9A702FF7D8` e localizada pelo IMAP na caixa de atendimento. [Capturas, logs e resultados](evidencias-srv-mail/README.md)
