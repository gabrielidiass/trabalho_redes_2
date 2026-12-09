# cliente01 — Criação e configuração

**Data** — 08/12/2026

Estação cliente da FGS Sistemas para o Trabalho Final de Redes II. Nome completo `cliente01.g20rc2.com.br`.

[Definições do trabalho](definicoes.md) · [Configuração da srv-infra](srv-infra.md) · [Topologia](../topologia.md)

## 1. Conferir o ambiente e registrar a VM

O VirtualBox 7.2.22 já executava a `srv-infra`. A pasta `cliente01/` continha uma configuração `.vbox` e um VDI dinâmico de 25 GiB. O disco ocupava 2 MiB no Windows e a máquina estava fora do inventário do VirtualBox. A configuração existente foi registrada novamente e o VDI foi reaproveitado.

Os comandos abaixo são executados no PowerShell a partir da raiz do projeto.

```powershell
$vbox = 'C:/Program Files/Oracle/VirtualBox/VBoxManage.exe'
& $vbox list vms
& $vbox registervm (Resolve-Path -LiteralPath 'cliente01/cliente01.vbox').Path
& $vbox showvminfo cliente01
```

Execute `registervm` somente se `cliente01` estiver ausente da lista. O drive óptico IDE foi esvaziado para desvincular a mídia da tentativa anterior. Os cinco arquivos auxiliares dessa tentativa, incluindo o preseed com hash de senha, foram preservados em `%LOCALAPPDATA%\FGS Sistemas\cliente01-instalacao\tentativa-anterior`.

## 2. Configurar a interface interna

Foi mantido um único adaptador com cabo conectado, na Rede Interna `fgs-lan`. O MAC `02:00:00:20:00:50` corresponde à reserva configurada na `srv-infra`. O adaptador NAT da configuração anterior foi trocado pela Rede Interna.

A configuração abaixo é aplicada com a máquina desligada.

```powershell
& $vbox modifyvm cliente01 --memory 2048 --vram 64 `
  --nic1 intnet --intnet1 fgs-lan --mac-address1 020000200050 `
  --cable-connected1 on --nic2 none `
  --boot1 disk --boot2 dvd --boot3 none --boot4 none
```

## 3. Instalar Debian 11.11 e Xfce

1. Foi usado o DVD `debian-11.11.0-amd64-DVD-1.iso`. A imagem `cliente01-debian.viso` reaproveitou o conteúdo do DVD, substituiu a configuração do ISOLINUX para iniciar o instalador em modo texto e incluiu `preseed.cfg`, `setup-cliente01.sh` e o certificado público da CA. A VISO foi montada no drive IDE `0:0`. Os arquivos temporários ficaram em `%LOCALAPPDATA%\FGS Sistemas\cliente01-instalacao`.
2. O instalador em modo texto recebeu idioma e teclado brasileiros, fuso `America/Sao_Paulo`, hostname `cliente01`, domínio `g20rc2.com.br` e IPv4 por DHCP. Foi criada a conta local `glocatelli`, com `sudo` e login direto de `root` desabilitado. A credencial local foi salva com DPAPI em `%LOCALAPPDATA%\FGS Sistemas\cliente01.credential`.
3. A primeira tentativa congelou na passagem para o particionador, com o VirtualBox executando sobre o Hyper-V. A instalação prosseguiu após iniciar temporariamente com uma vCPU, desativar AVX e AVX2 nessa VM e bloquear os módulos `raid6_pq` e `btrfs` na linha de inicialização do instalador. O particionamento assistido usou o VDI inteiro. A raiz está em `/dev/sda1` com ext4, a swap está em `/dev/sda5` e o GRUB foi instalado em `/dev/sda` para boot em modo BIOS.
4. Ao pedir mídia adicional, foi selecionado **Não**. O DVD foi usado para o sistema básico e a instalação dos pacotes, com o espelho de rede desativado nessa etapa. A seleção incluiu ambiente de área de trabalho Debian, Xfce, utilitários padrão, Firefox ESR com tradução para português do Brasil, Thunderbird, `gvfs-backends`, `smbclient`, `openssh-client`, `bind9-dnsutils`, `curl`, `tcpdump` e `ca-certificates`. A tradução do Thunderbird foi retirada da seleção porque o pacote correspondente estava ausente do DVD.
5. Na finalização, o script da mídia instalou a CA pública, gravou as políticas dos dois aplicativos e configurou o `/etc/apt/sources.list`. A verificação de validade temporal foi desativada apenas para o repositório de segurança arquivado.

   ```text
   deb http://deb.debian.org/debian bullseye main
   deb [check-valid-until=no] http://archive.debian.org/debian-security bullseye-security main
   ```

A segunda tentativa usou a configuração de CPU abaixo, aplicada com a VM desligada.

```powershell
& $vbox modifyvm cliente01 --cpus 1
& $vbox setextradata cliente01 VBoxInternal/CPUM/IsaExts/AVX 0
& $vbox setextradata cliente01 VBoxInternal/CPUM/IsaExts/AVX2 0
```

O parâmetro abaixo foi acrescentado à linha do kernel do instalador, antes de `---`.

```text
module_blacklist=raid6_pq,btrfs
```

O travamento anterior da `srv-infra` foi registrado no [relatório de configuração](srv-infra.md). O [relato do VirtualBox sobre o congelamento com Hyper-V e AVX2](https://github.com/VirtualBox/virtualbox/issues/726) descreve o carregamento de `raid6_pq` nesse cenário.

## 4. Conferir o DHCP durante a instalação

Com a `srv-infra` ligada, o instalador recebeu a reserva em `enp0s3`. O endereço, a rota e o resolvedor foram conferidos no console do instalador.

| Item | Valor observado |
| --- | --- |
| IPv4 e máscara | `172.20.20.50/16` |
| Gateway padrão | `172.20.20.1` |
| Servidor DNS | `172.20.20.1` |
| Domínio de busca | `g20rc2.com.br` |

```bash
ip -4 addr show enp0s3
ip -4 route
cat /etc/resolv.conf
```

## 5. Configurar a confiança da CA e o cliente de e-mail

O [script de configuração](configurar-cliente01.sh) foi executado no Debian instalado. Ele instala o certificado público da CA no sistema e nas políticas do Firefox ESR e do Thunderbird. Também prepara a descoberta local do servidor de e-mail para as contas `@g20rc2.com.br`. Use o mesmo comando para reaplicar a configuração.

```bash
sudo sh configurar-cliente01.sh fgs-sistemas-laboratorio.crt
```

O certificado foi copiado de [`organizacao/fgs-sistemas-laboratorio.crt`](fgs-sistemas-laboratorio.crt). A impressão digital SHA-256 conferida foi `41:3B:ED:F9:00:9B:41:B3:E1:FE:C3:5D:2D:76:FD:5C:09:59:EA:2E:33:33:50:D8:1B:60:7B:04:FA:ED:C3:EC`.

| Arquivo ou comando no Debian | Função |
| --- | --- |
| `/usr/local/share/ca-certificates/fgs-sistemas-laboratorio.crt` e `update-ca-certificates` | Incorporar a CA pública à confiança do sistema. |
| `/usr/lib/firefox-esr/distribution/policies.json` | Aplicar a política `Certificates.Install` no Firefox ESR. |
| `/usr/lib/thunderbird/distribution/policies.json` | Aplicar a mesma política no Thunderbird. |
| `/usr/lib/thunderbird/isp/g20rc2.com.br.xml` | Sugerir conexão e autenticação para o endereço de e-mail completo da conta. |

O primeiro teste com `glocatelli` detectou que o XML do Thunderbird estava legível apenas por `root`. A permissão foi ajustada para `0644` na VM. O script passou a usar `umask 022` para aplicar a permissão correta nas próximas execuções.

| Serviço | Servidor | Porta | Segurança |
| --- | --- | --- | --- |
| Leitura | `mail.g20rc2.com.br` | `993` | IMAP sobre TLS |
| Envio | `mail.g20rc2.com.br` | `587` | SMTP autenticado com STARTTLS |

O teste de envio e leitura depende da instalação e da configuração da `srv-mail`.

## 6. Corrigir o primeiro boot e o acesso local

1. A instalação ejetou o DVD e iniciou o GRUB pelo VDI. O sistema travou durante o primeiro boot. No editor do GRUB, a inclusão de `module_blacklist=raid6_pq,btrfs` na linha `linux` permitiu chegar à tela de login gráfico.
2. Foi criado `/etc/default/grub.d/90-fgs-virtualbox.cfg` para tornar o ajuste permanente. A linha abaixo preserva os parâmetros já definidos para o boot normal.

   ```bash
   GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT module_blacklist=raid6_pq,btrfs"
   ```

3. Foi executado `update-grub` e conferida a presença do parâmetro em `/boot/grub/grub.cfg`.
4. O primeiro teste de login recusou a senha entregue pelo preseed. Durante o diagnóstico, um teste com valor fictício mostrou que a passagem pelo pipe do PowerShell alterava o hash calculado pelo OpenSSL. A senha da conta `glocatelli` foi reaplicada com `chpasswd` num boot de recuperação da própria VM, usando a credencial protegida no Windows. Depois da reinicialização, o login local e o `sudo` funcionaram. A conta `root` foi conferida como bloqueada.
5. Na recuperação, a porta COM1 do VirtualBox foi usada temporariamente com um named pipe local do Windows ligado a `ttyS0` no Debian. O console permitiu aplicar o script da etapa anterior e conferir o GRUB. O serviço `serial-getty@ttyS0.service` e a porta serial virtual foram desabilitados ao final.

Para consultar a senha da VM, use a mesma conta Windows que fez a instalação. O comando exibe a senha somente no PowerShell em que for executado.

```powershell
$arquivo = Join-Path $env:LOCALAPPDATA 'FGS Sistemas\cliente01.credential'
$senha = (Get-Content -Raw -LiteralPath $arquivo).Trim() | ConvertTo-SecureString
[pscredential]::new('glocatelli', $senha).GetNetworkCredential().Password
```

## 7. Examinar a concessão DHCP da estação

A captura foi feita com o rastreamento de pacotes do VirtualBox no adaptador 1 durante o boot. Os quatro pacotes têm identificador `0xf3556777` e MAC `02:00:00:20:00:50`. O rastreamento foi desabilitado na configuração final. A captura DHCP comentada incluída na entrega está em [evidências da infraestrutura](evidencias-srv-infra/README.md).

| Pacote | Mensagem | O que conferir |
| --- | --- | --- |
| 1 | Discover | A estação procura um servidor DHCP antes de receber um IPv4. |
| 2 | Offer | A `srv-infra` oferece a reserva `172.20.20.50`. |
| 3 | Request | A estação solicita `172.20.20.50` na opção 50. |
| 4 | ACK | O servidor confirma o endereço e a concessão de 600 segundos. As opções trazem a máscara `255.255.0.0`, gateway e DNS `172.20.20.1` e domínio de busca `g20rc2.com.br`. |

SHA-256 do arquivo de captura: `9c87f392d7edc134daac219e3da8199bff1b1af4e489c00ef2d30ed2ace7a923`.

## 8. Validar a estação após a reinicialização

| Verificação | Resultado |
| --- | --- |
| Boot e login | Debian 11.11, kernel `5.10.0-32-amd64`, LightDM ativo e acesso local com `glocatelli`. O boot usou o VDI com o DVD ejetado. |
| Teste com 2 vCPUs | Os testes foram executados após um boot com 2 vCPUs. A configuração final voltou a 1 vCPU após o VirtualBox registrar atrasos do relógio do convidado nessa execução. |
| DHCP | `enp0s3` manteve o MAC `02:00:00:20:00:50` e recebeu `172.20.20.50/16`. O NetworkManager mostrou `ipv4.method:auto`. A rota padrão indicou `proto dhcp`, e `/etc/resolv.conf` registrou o DNS e o domínio de busca entregues pela `srv-infra`. |
| DNS | `www` e `intranet` retornaram `172.20.20.1`, `mail` retornou `172.20.20.2`, o MX retornou `10 mail.g20rc2.com.br.` e o PTR de `172.20.20.50` retornou `cliente01.g20rc2.com.br.`. O nome `inexistente.g20rc2.com.br` retornou `NXDOMAIN`. |
| Site institucional | `http://www.g20rc2.com.br` devolveu `301` para a URL HTTPS, que respondeu `200` com validação da CA e do nome. |
| Intranet | O HTTPS validou a CA e o nome. A requisição sem credenciais recebeu `401` e o desafio HTTP Basic. |
| CA nos aplicativos | O Firefox ESR abriu o site institucional por HTTPS. As bases de certificados NSS dos perfis de teste do Firefox e do Thunderbird continham o certificado público da FGS Sistemas. |
| NAT | Uma requisição HTTPS a `deb.debian.org` desde o cliente respondeu `200`. |
| Samba | `smbclient` alcançou o compartilhamento `projetos`. A tentativa anônima recebeu `NT_STATUS_ACCESS_DENIED`. Os testes com as contas de cada grupo constam na validação da [srv-infra](srv-infra.md). |
| SSH | A `cliente01` (`172.20.20.50`) autenticou por chave ED25519 como `glocatelli` na `srv-infra` (`172.20.20.1`) e na `srv-mail` (`172.20.20.2`). Em ambas as sessões, `sudo id -u` retornou `0`. |
| E-mail | Thunderbird configurado com as duas contas do domínio, envio autenticado com STARTTLS na porta 587 e leitura por IMAP com TLS na porta 993. A mensagem de teste e a resposta foram abertas nas caixas de entrada. [Evidências do serviço de e-mail](evidencias-srv-mail/README.md) |

O Xfce `4.16` e o Thunar `4.16.8` foram conferidos no Debian instalado. As versões dos clientes eram Firefox ESR `115.14.0esr`, Thunderbird `115.12.0`, OpenSSH Client `8.4p1` e `smbclient` `4.13.13`. O suporte a SMB no gerenciador de arquivos veio de `gvfs-backends`.

Para conferir a CA nos aplicativos, foram abertos perfis de teste temporários. O Firefox abriu o site institucional em modo headless e gerou uma captura de tela. A CA foi localizada nas bases `cert9.db` do Firefox e do Thunderbird. Os perfis de teste foram removidos ao término da verificação.

As verificações de rede e serviços usaram os comandos abaixo.

```bash
hostname -f
ip -4 -br addr
ip -4 route
cat /etc/resolv.conf
nmcli -t -f connection.id,ipv4.method connection show "$(nmcli -g GENERAL.CONNECTION device show enp0s3)"
dig +short www.g20rc2.com.br A
dig +short intranet.g20rc2.com.br A
dig +short mail.g20rc2.com.br A
dig +short g20rc2.com.br MX
dig +short -x 172.20.20.50
dig inexistente.g20rc2.com.br A
curl -I http://www.g20rc2.com.br
curl -I https://www.g20rc2.com.br
curl -I https://intranet.g20rc2.com.br
curl -fsS -o /dev/null -w 'HTTP %{http_code}\n' https://deb.debian.org/debian/
ssh-keyscan -t ed25519 srv-infra.g20rc2.com.br
smbclient //srv-infra.g20rc2.com.br/projetos -U '%' -N -c ls
```

A chave pública `~/.ssh/id_ed25519.pub` da estação tem a impressão digital `SHA256:C3Rw+l0UaKBWfrl0IMcCk89T1uC6lyRynQ0zjnPjZ3o`. Ela foi adicionada a `~/.ssh/authorized_keys` de `glocatelli` na `srv-infra` e já estava autorizada na `srv-mail`. As chaves de host ED25519 dos dois servidores foram conferidas pelo console e estão registradas em `~/.ssh/known_hosts` na estação.

Para repetir o teste no terminal da `cliente01`, informe a senha de `sudo` de cada servidor quando solicitado. A saída esperada é o nome do servidor, o usuário `glocatelli`, a conexão originada de `172.20.20.50` e o UID `0`.

```bash
for servidor in srv-infra srv-mail; do
    ssh -t -o BatchMode=yes -o StrictHostKeyChecking=yes \
        -o PreferredAuthentications=publickey -o IdentitiesOnly=yes \
        -o IdentityAgent=none -i ~/.ssh/id_ed25519 \
        "glocatelli@${servidor}.g20rc2.com.br" \
        'hostname -f; id -un; printenv SSH_CONNECTION; sudo -k && sudo id -u'
done
```

## 9. Registrar o estado final da VM

| Item | Configuração final |
| --- | --- |
| Arquivos do VirtualBox | `cliente01/cliente01.vbox` e `cliente01/cliente01.vdi`. |
| Inicialização | BIOS, VDI no controlador SATA `0:0` e drive óptico IDE vazio. A VISO de instalação foi fechada no VirtualBox. |
| Recursos | 1 vCPU, 2.048 MiB de RAM, VMSVGA com 64 MiB de vídeo e VDI dinâmico de 25 GiB. AVX e AVX2 permanecem desativados para a VM. |
| Rede | Somente adaptador 1 em `fgs-lan`, com cabo conectado e MAC `02:00:00:20:00:50`. |
| Diagnóstico | Porta serial virtual e rastreamento de pacotes desabilitados. |
| Último boot | Inicialização pelo VDI em modo gráfico. A VM foi deixada ligada na tela de login do LightDM. |
