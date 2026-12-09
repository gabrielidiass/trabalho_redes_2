# Reconstrução da infraestrutura

Este projeto usa três máquinas Debian 11 no VirtualBox.

O domínio da rede é `g20rc2.com.br`.

## 1. Criar as redes

Crie a Rede NAT `fgs-wan` com o bloco `10.20.0.0/24` e o DHCP desligado.

Confira se o gateway da rede é `10.20.0.1`.

Use o nome `fgs-lan` para a Rede Interna das três máquinas.

## 2. Criar as máquinas

Baixe a ISO `debian-11.11.0-amd64-DVD-1.iso` e use a mesma imagem nas três máquinas.

Crie a `srv-infra` com 2 CPUs, 1 GB de RAM, disco de 20 GB e Debian sem interface gráfica.

Ligue o adaptador 1 da `srv-infra` à `fgs-lan` e o adaptador 2 à `fgs-wan`.

Crie a `srv-mail` com 1 CPU, 1 GB de RAM, disco de 20 GB e Debian sem interface gráfica.

Ligue apenas o adaptador 1 da `srv-mail` à `fgs-lan`.

Crie a `cliente01` com 1 CPU, 2 GB de RAM, disco de 25 GB e Debian com Xfce.

Ligue apenas o adaptador 1 da `cliente01` à `fgs-lan`.

Defina o MAC `020000200050` no adaptador da `cliente01`.

Marque a opção de cabo conectado em todos os adaptadores usados.

## 3. Instalar o Debian

Instale o Debian nas três máquinas pelo disco inteiro e grave o GRUB no disco virtual.

Selecione servidor SSH e utilitários padrão nos dois servidores.

Selecione Xfce e utilitários padrão na `cliente01`.

Crie o usuário `glocatelli` com acesso ao `sudo` nas três máquinas.

Use `g20rc2.com.br` como domínio das máquinas.

Configure a LAN da `srv-infra` com `172.20.20.1/16` e sem gateway.

Configure a WAN da `srv-infra` com `10.20.0.10/24` e gateway `10.20.0.1`.

Grave a configuração abaixo em `/etc/network/interfaces` na `srv-infra`.

```text
auto lo
iface lo inet loopback

auto enp0s3
iface enp0s3 inet static
    address 172.20.20.1/16

auto enp0s8
iface enp0s8 inet static
    address 10.20.0.10/24
    gateway 10.20.0.1
```

Use `nameserver 1.1.1.1` em `/etc/resolv.conf` até instalar o DNS local.

Configure a `srv-mail` com `172.20.20.2/16`, gateway `172.20.20.1` e DNS `172.20.20.1`.

Grave a configuração abaixo em `/etc/network/interfaces` na `srv-mail`.

```text
auto lo
iface lo inet loopback

auto enp0s3
iface enp0s3 inet static
    address 172.20.20.2/16
    gateway 172.20.20.1
```

Use `nameserver 172.20.20.1` em `/etc/resolv.conf` na `srv-mail`.

Deixe a `cliente01` com IPv4 automático por DHCP.

Confira os nomes das interfaces com `ip -br link` e ajuste os arquivos se forem diferentes.

Os scripts usam `enp0s3` na LAN e `enp0s8` na WAN da `srv-infra`.

## 4. Preparar os arquivos

Copie este projeto para as três máquinas por uma mídia local.

Execute os comandos abaixo a partir da pasta do projeto em cada máquina.

Na `srv-infra`, crie um arquivo com quatro senhas diferentes e uma senha por linha.

Use esta ordem: intranet de `desenvolvimento`, intranet de `atendimento`, Samba de `desenvolvimento` e Samba de `atendimento`.

Guarde esse arquivo fora do projeto e limite o acesso com `chmod 600`.

## 5. Configurar a `srv-infra`

Confira a conexão externa com `ping -c 3 10.20.0.1`.

Configure os repositórios do Debian 11 se o `apt-get update` encontrar erro no repositório de segurança.

```text
deb http://deb.debian.org/debian bullseye main
deb [check-valid-until=no] http://archive.debian.org/debian-security bullseye-security main
```

Instale os pacotes usados pelo script.

```bash
sudo apt-get update
sudo apt-get install -y nftables isc-dhcp-server bind9 dns-root-data dnsutils apache2 apache2-utils openssl samba smbclient curl tcpdump
```

Execute o script com o caminho do arquivo de senhas.

```bash
sudo bash scripts/configurar-srv-infra.sh /caminho/seguro/credenciais-laboratorio
```

Esse script configura o roteamento, o NAT, o DHCP, o DNS, os sites HTTPS e o Samba.

Ele também cria uma nova CA e os certificados dos três serviços.

Use o certificado público dessa nova CA nas outras máquinas.

## 6. Preparar o SSH

Crie uma chave SSH para `glocatelli` na `cliente01`.

```bash
ssh-keygen -t ed25519
```

Adicione o conteúdo de `~/.ssh/id_ed25519.pub` ao arquivo `~glocatelli/.ssh/authorized_keys` nos dois servidores.

Coloque `glocatelli` nos grupos `sudo` e `fgs-ssh` nos dois servidores.

Crie o grupo `fgs-ssh` com `sudo groupadd fgs-ssh` se ele ainda não existir.

Adicione o usuário ao grupo com `sudo usermod -aG sudo,fgs-ssh glocatelli`.

Depois de testar o acesso por chave, grave a configuração abaixo em `/etc/ssh/sshd_config.d/40-fgs-lan.conf` nos dois servidores.

```text
AddressFamily inet
PermitRootLogin no
PubkeyAuthentication yes
PasswordAuthentication no
ChallengeResponseAuthentication no
AuthenticationMethods publickey
AllowGroups fgs-ssh
```

Acrescente `ListenAddress 172.20.20.1` nesse arquivo na `srv-infra`.

Acrescente `ListenAddress 172.20.20.2` nesse arquivo na `srv-mail`.

Confira a configuração com `sudo sshd -t` e recarregue com `sudo systemctl reload ssh`.

Mantenha o SSH disponível apenas na LAN e na porta 22.

## 7. Configurar a `srv-mail`

Copie da `srv-infra` os arquivos `/root/fgs-ca/mail.g20rc2.com.br.crt`, `/root/fgs-ca/mail.g20rc2.com.br.key` e `/root/fgs-ca/ca.crt` por um meio seguro.

Proteja a chave privada durante a cópia e apague a cópia temporária depois da instalação.

Execute o script na `srv-mail` com os caminhos dos três arquivos copiados.

```bash
sudo sh scripts/configurar-srv-mail.sh /caminho/seguro/mail.g20rc2.com.br.crt /caminho/seguro/mail.g20rc2.com.br.key /caminho/seguro/ca.crt
sudo passwd desenvolvimento
sudo passwd atendimento
```

O script configura o Postfix na porta 587 com STARTTLS e o Dovecot na porta 993 com TLS.

As contas de e-mail são `desenvolvimento@g20rc2.com.br` e `atendimento@g20rc2.com.br`.

## 8. Configurar a `cliente01`

Instale o navegador, o cliente de e-mail e as ferramentas de teste.

```bash
sudo apt-get update
sudo apt-get install -y firefox-esr thunderbird gvfs-backends smbclient openssh-client bind9-dnsutils curl ca-certificates
```

Copie o arquivo `/root/fgs-ca/ca.crt` da `srv-infra` para a `cliente01`.

Execute o script com a cópia pública dessa CA.

```bash
sudo sh scripts/configurar-cliente01.sh /caminho/seguro/ca.crt
```

Configure as duas contas no Thunderbird com seus endereços completos e suas senhas.

Use `mail.g20rc2.com.br:587` com STARTTLS para enviar e `mail.g20rc2.com.br:993` com TLS para receber.

## 9. Conferir o resultado

Confirme que a `cliente01` recebeu `172.20.20.50/16`, gateway `172.20.20.1` e DNS `172.20.20.1`.

Confira os registros DNS com `dig www.g20rc2.com.br`, `dig mail.g20rc2.com.br` e `dig g20rc2.com.br MX`.

Abra `https://www.g20rc2.com.br` e `https://intranet.g20rc2.com.br` no navegador.

Entre na intranet com `desenvolvimento` ou `atendimento`.

Acesse `smb://srv-infra.g20rc2.com.br/projetos` e confira que apenas `desenvolvimento` pode gravar.

Envie um e-mail de `desenvolvimento` para `atendimento` e abra a mensagem recebida.

Reinicie as três máquinas e repita os testes de rede, sites, arquivos e e-mail.
