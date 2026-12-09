# srv-infra — Registro de configuração

**Última atualização** — 08/12/2026

Servidor de infraestrutura da FGS Sistemas para o Trabalho Final de Redes II. Nome completo `srv-infra.g20rc2.com.br`.

[Definições do trabalho](definicoes.md) · [Roteiro de instalação](criacao-das-maquinas-virtuais.md) · [Topologia](../topologia.md)

## Máquina virtual e sistema

| Item | Configuração aplicada |
| --- | --- |
| Virtualizador | Oracle VirtualBox 7.2.22 |
| Arquivos da VM | `srv-infra/srv-infra.vbox` e `srv-infra/srv-infra.vdi`, na raiz do trabalho |
| Sistema | Debian 11.11 Bullseye de 64 bits, em modo texto |
| Kernel no primeiro boot | `5.10.0-46-amd64` |
| Fuso horário | `America/Sao_Paulo` |
| CPU e memória | 2 vCPUs e 1.024 MiB de RAM |
| Disco | VDI SATA de 20 GiB, alocação dinâmica |
| Partições | `/dev/sda1` em ext4 para `/` e `/dev/sda5` como swap |
| Inicialização | BIOS com GRUB em `/dev/sda`. Drive de DVD virtual vazio após a instalação |
| Pacotes selecionados | Servidor SSH e utilitários de sistema padrão |

A mídia usada foi `debian-11.11.0-amd64-DVD-1.iso`, guardada na raiz do trabalho. O SHA-256 conferido com a lista oficial do Debian foi `4cd8d17e3cd6ccb065decc52bff1fc8e4dbc3756e98e34e9acb004dc14ee3d69`.

O instalador travou ao iniciar o particionador tanto no modo gráfico quanto no modo texto. A instalação em modo texto prosseguiu após desativar a extensão AVX2 na configuração da VM com `VBoxInternal/CPUM/IsaExts/AVX2=0`. O VirtualBox estava usando o Hyper-V no Windows. [Relato de travamento no VirtualBox](https://github.com/VirtualBox/virtualbox/issues/726)

## Rede

| Adaptador | Rede no VirtualBox | Interface no Debian | Endereço IPv4 | MAC |
| --- | --- | --- | --- | --- |
| 1 | Rede interna `fgs-lan` | `enp0s3` | `172.20.20.1/16` | `08:00:27:BF:EA:90` |
| 2 | Rede NAT `fgs-wan` | `enp0s8` | `10.20.0.10/24` | `08:00:27:20:44:46` |

- Os dois adaptadores virtuais estão com o cabo conectado.
- A rede NAT `fgs-wan` já existia no VirtualBox. Ela usa `10.20.0.0/24`, gateway `10.20.0.1` e DHCP desativado.
- A WAN está em `/etc/network/interfaces`. A rota padrão sai por `enp0s8` via `10.20.0.1`. O servidor usa o BIND local em `127.0.0.1` e o domínio de busca `g20rc2.com.br`.
- A LAN foi gravada em `/etc/network/interfaces.d/fgs-lan` para subir no boot sem gateway próprio.

```ini
auto enp0s3
iface enp0s3 inet static
    address 172.20.20.1/16
```

## Acesso administrativo

- Conta nominal `glocatelli` com `sudo` e autenticação SSH por chave ED25519 em `172.20.20.1:22`. O arquivo `/etc/ssh/sshd_config.d/40-fgs-lan.conf` exige chave pública, restringe o acesso ao grupo `fgs-ssh` e bloqueia o login remoto direto de `root`.
- A conta inicial `infraadmin` continua disponível pelo console do VirtualBox, com `sudo`. A conta `root` permanece bloqueada.
- A chave privada `srv-infra-glocatelli` e as senhas protegidas com DPAPI estão em `%LOCALAPPDATA%\FGS Sistemas`. Os arquivos são `glocatelli.credential` para console e `sudo`, `srv-infra.credential` para `infraadmin`, `intranet-<conta>.credential` e `samba-<conta>.credential` para `desenvolvimento` e `atendimento`. As senhas da intranet e do Samba são distintas.

Para consultar uma senha na mesma conta Windows que fez a implantação, substitua o nome do arquivo conforme o serviço.

```powershell
$arquivo = Join-Path $env:LOCALAPPDATA 'FGS Sistemas\intranet-desenvolvimento.credential'
$senha = (Get-Content -Raw -LiteralPath $arquivo).Trim() | ConvertTo-SecureString
[pscredential]::new('desenvolvimento', $senha).GetNetworkCredential().Password
```

## Serviços

| Serviço | Configuração aplicada |
| --- | --- |
| Roteamento e NAT | `/etc/sysctl.d/90-fgs-roteamento.conf` ativa `net.ipv4.ip_forward=1`. O `nftables` mantém o filtro de encaminhamento e o masquerade da rede `172.20.0.0/16` pela WAN em `/etc/nftables.conf`. |
| DHCP | `isc-dhcp-server` atende apenas `enp0s3`. Faixa `172.20.20.100–172.20.20.199` e reserva `172.20.20.50` para o MAC `02:00:00:20:00:50`. Concessão padrão de 600 segundos e máxima de 7.200. Configuração em `/etc/dhcp/dhcpd.conf` e `/etc/default/isc-dhcp-server`. |
| DNS | BIND9 atende a LAN e o loopback. Zonas em `/etc/bind/db.g20rc2.com.br` e `/etc/bind/db.172.20`. A validação DNSSEC externa usa as âncoras do pacote Debian `dns-root-data`. |
| Web | Apache atende `www.g20rc2.com.br` e `intranet.g20rc2.com.br` em `172.20.20.1`, com redirecionamento HTTP 301 para HTTPS. A intranet exige HTTP Basic sobre TLS. Os logs são `/var/log/apache2/fgs-www-*.log` e `/var/log/apache2/fgs-intranet-*.log`. |
| Samba | `smb://srv-infra.g20rc2.com.br/projetos` serve `/srv/samba/projetos` via TCP 445. `desenvolvimento` lê e grava, `atendimento` lê e o acesso de convidado é recusado. Configuração em `/etc/samba/smb.conf`. |

O [certificado público da CA](fgs-sistemas-laboratorio.crt) deve ser importado no cliente para validar os nomes dos sites e, posteriormente, o servidor de e-mail. Os certificados Web têm SAN individual e estão em `/etc/ssl/fgs/`. O certificado de `mail.g20rc2.com.br` e a chave correspondente estão em `/root/fgs-ca/`, junto da CA do laboratório, com acesso restrito ao root.

### Reconstrução

Em um Debian 11 com as interfaces e os endereços fixos desta página, instale os pacotes e execute o [script de configuração](configurar-srv-infra.sh) pelo console. Forneça um arquivo protegido com quatro linhas na ordem intranet desenvolvimento, intranet atendimento, Samba desenvolvimento, Samba atendimento.

```bash
sudo apt-get update
sudo apt-get install nftables isc-dhcp-server bind9 dnsutils apache2 apache2-utils openssl samba smbclient curl tcpdump
sudo bash configurar-srv-infra.sh /root/credenciais-laboratorio
```

Para reconstruir o SSH, crie `glocatelli` nos grupos `sudo` e `fgs-ssh`, instale sua chave pública em `~glocatelli/.ssh/authorized_keys` e valide o login pelo cliente da LAN. Aplique o arquivo abaixo e execute `sudo sshd -t && sudo systemctl reload ssh`.

```text
# /etc/ssh/sshd_config.d/40-fgs-lan.conf
AddressFamily inet
ListenAddress 172.20.20.1
PermitRootLogin no
PubkeyAuthentication yes
PasswordAuthentication no
ChallengeResponseAuthentication no
AuthenticationMethods publickey
AllowGroups fgs-ssh
```

## Repositórios APT

As origens de pacotes estão em `/etc/apt/sources.list`. A linha do DVD foi comentada para permitir o uso do APT com a mídia removida.

| Distribuição | Origem usada |
| --- | --- |
| `bullseye` | `http://deb.debian.org/debian/` |
| `bullseye-security` | `http://archive.debian.org/debian-security` |

Durante a instalação, `security.debian.org` retornou HTTP 404 para pacotes de `bullseye-security`. A instalação prosseguiu após apontar para o arquivo oficial do Debian e atualizar os índices. [Arquivo de segurança do Debian 11](https://archive.debian.org/debian-security/dists/bullseye-security/)

## Validações de 08/12/2026

| Verificação | Resultado |
| --- | --- |
| Boot pelo VDI com o DVD ejetado | Debian 11 inicializou até a tela de login em modo texto |
| Login e `sudo` | Acesso confirmado com `infraadmin` |
| `hostname -f` | `srv-infra.g20rc2.com.br` |
| `ip -4 -br addr` e `ip -4 route` | Os dois IPs fixos estavam ativos e a rota padrão apontava para `10.20.0.1` em `enp0s8` |
| `ping -c 1 -W 3 10.20.0.1` | Gateway da WAN respondeu |
| `getent ahostsv4 deb.debian.org` | Resolução de nomes externa funcionou |
| `systemctl is-active ssh` e `ssh-keyscan` na LAN | Serviço ativo e resposta em `172.20.20.1:22` |
| `sudo apt-get update` | Índices de `bullseye` e `bullseye-security` atualizados com sucesso |
| Reinicialização após a implantação | Encaminhamento IPv4, `nftables`, SSH, BIND9, DHCP, Apache e Samba voltaram ativos. |
| DHCP e NAT a partir da `fgs-lan` | A VM de teste recebeu `172.20.20.50/16`, gateway e DNS `172.20.20.1`, domínio de busca `g20rc2.com.br` e concessão de 600 segundos. Uma conexão HTTPS externa passou pelo NAT. |
| DNS pelo resolvedor entregue via DHCP | Registros A, MX e os três PTR retornaram os valores esperados. A consulta a `inexistente.g20rc2.com.br` retornou `NXDOMAIN`. |
| SSH nominal e `sudo` | A chave nominal e a elevação para root foram validadas. Na LAN, o SSH aceitou chave e recusou autenticação por senha. A escuta final foi conferida em `172.20.20.1:22`. |
| SSH a partir da `cliente01` | A chave pública ED25519 da estação foi adicionada ao `authorized_keys` de `glocatelli`. O login pela LAN a partir de `172.20.20.50` e o retorno `0` de `sudo id -u` foram confirmados. [Teste da estação](cliente01.md#8-validar-a-estação-após-a-reinicialização) |
| Apache e HTTPS | Os dois nomes redirecionaram com HTTP 301. A CA e o nome de cada certificado foram verificados pelo cliente. A intranet devolveu 401 nas tentativas sem senha e com senha incorreta e 200 para ambas as contas com credenciais válidas. |
| Permissões Samba | `desenvolvimento` gravou, leu e removeu o arquivo de prova. `atendimento` leu e teve a gravação negada. O acesso anônimo foi recusado. |

Os testes de rede usaram uma VM temporária na `fgs-lan` com o MAC previsto para `cliente01`. A estação definitiva ainda precisa do Debian e da importação da CA no navegador e no cliente de e-mail. [Capturas e resultados dos testes](evidencias-srv-infra/README.md)

## Histórico de alterações

| Data | Alteração |
| --- | --- |
| 08/12/2026 | Criação da VM, instalação do Debian e validação inicial da rede e do SSH |
| 08/12/2026 | Implantação de NAT, DHCP, BIND9, SSH por chave, Apache/TLS e Samba. Conferência após reinicialização e testes pela LAN com capturas DHCP e HTTP/TLS. |

Na instalação do BIND9, o arquivo `bind.keys` fornecido pelo pacote trazia apenas a chave raiz antiga, e as consultas externas com validação DNSSEC falhavam. A configuração passou a importar as âncoras do pacote Debian `dns-root-data`. O BIND9 passou a confiar na chave de identificação 38696 e voltou a responder a consultas externas. [Troca da chave raiz do DNSSEC na ICANN](https://www.icann.org/resources/pages/ksk-rollover-en)

Em cada etapa, atualizar a configuração acima e registrar no histórico a data, os arquivos alterados e o resultado dos testes. Guardar senhas e chaves privadas fora do projeto.
