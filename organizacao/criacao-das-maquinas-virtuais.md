# Criação das três máquinas virtuais

Crie as três VMs no **VirtualBox**, com **Debian 11**, na ordem **`srv-infra` → `srv-mail` → `cliente01`**. O servidor de infraestrutura liga a rede interna à rede externa e entrega o IP do cliente via DHCP. [Definições do trabalho](definicoes.md)

## 1. Baixe a ISO e prepare a rede externa

1. No arquivo oficial do Debian, abra a versão **11.11.0**, entre em **`amd64/iso-dvd/`** e baixe o **DVD 1**. Use a mesma ISO nas três VMs. O DVD facilita a instalação enquanto a rede do laboratório está sendo configurada. [Arquivo de imagens do Debian](https://cloudfront.debian.net/cdimage/archive/)
2. No VirtualBox, abra **Ferramentas → Rede → Redes NAT** e crie a rede **`fgs-wan`**.
3. Defina o prefixo IPv4 como **`10.20.0.0/24`** e desative o **DHCP** dessa rede. O gateway previsto é **`10.20.0.1`**. Confira o valor efetivo e se a faixa conflita com alguma rede ou VPN do Windows antes de aplicar o IP fixo.
4. Para criar a rede interna, selecione **Rede Interna** no adaptador de uma VM e digite **`fgs-lan`**. Use exatamente o mesmo nome nas três VMs. [Manual de redes do VirtualBox](https://docs.oracle.com/en/virtualization/virtualbox/7.2/user/networkingdetails.html)

## 2. Crie as três VMs

Para cada máquina, clique em **Nova**, informe o nome da tabela, selecione a ISO e escolha **Linux / Debian (64 bits)**. Se aparecer a opção **Pular instalação desassistida**, marque-a para seguir o instalador manualmente. Crie um disco **VDI dinamicamente alocado** para cada VM.

| VM | CPU | RAM | Disco | Interface gráfica |
| --- | --- | --- | --- | --- |
| `srv-infra` | 2 vCPUs | 1 GB | 20 GB | Servidor em modo texto |
| `srv-mail` | 1 vCPU | 1 GB | 20 GB | Servidor em modo texto |
| `cliente01` | 2 vCPUs | 2 GB | 25 GB | Xfce |

CPU, RAM e disco são sugestões. Se as três estiverem ligadas ao mesmo tempo, reserve cerca de **4 GB de RAM para as VMs**, além da memória usada pelo Windows.

## 3. Configure os adaptadores com as VMs desligadas

Abra **Configurações → Rede** em cada VM e deixe **Cabo conectado** marcado nos adaptadores habilitados.

| VM | Adaptador 1 | Adaptador 2 |
| --- | --- | --- |
| `srv-infra` | **Rede Interna** → `fgs-lan` | **Rede NAT** → `fgs-wan` |
| `srv-mail` | **Rede Interna** → `fgs-lan` | Desabilitado |
| `cliente01` | **Rede Interna** → `fgs-lan` | Desabilitado |

No `cliente01`, abra **Avançado** no Adaptador 1 e defina o endereço MAC como **`020000200050`**. É o MAC `02:00:00:20:00:50` sem os separadores. Confira que os outros adaptadores têm MACs diferentes. Esse valor será usado na reserva DHCP do cliente.

## 4. Instale o Debian e configure os endereços

Em cada VM, inicie pela ISO e selecione **Graphical install**. Escolha idioma e teclado, use o nome da VM como **nome da máquina** e informe **`g20rc2.com.br`** se o instalador pedir o domínio. Para o disco virtual novo, use **Assistido → Usar o disco inteiro** e instale o GRUB no disco virtual. Se o instalador oferecer um espelho de rede e a conectividade ainda estiver indisponível, prossiga com o DVD.

### `srv-infra`

- Na seleção de programas, marque **Utilitários de sistema padrão** e **Servidor SSH**. Desmarque o ambiente de área de trabalho.
- Configure a interface do **Adaptador 1** com IP fixo **`172.20.20.1/16`**. Deixe essa interface sem gateway padrão.
- Configure a interface do **Adaptador 2** com IP fixo **`10.20.0.10/24`** e use o gateway confirmado da `fgs-wan`. A rota padrão deve sair por essa interface.
- Se a configuração automática de rede falhar durante a instalação, prossiga sem rede e configure as duas interfaces após o primeiro boot. Use `ip -br link` para identificar os nomes das interfaces no Debian.

### `srv-mail`

- Selecione **Utilitários de sistema padrão** e **Servidor SSH**, com o ambiente de área de trabalho desmarcado.
- Configure a única interface com IP fixo **`172.20.20.2/16`**, gateway **`172.20.20.1`** e DNS **`172.20.20.1`**. A resolução de nomes dependerá do DNS do `srv-infra`, e a saída para a internet dependerá do roteamento e do NAT nesse servidor.

### `cliente01`

- Na seleção de programas, marque **Ambiente de área de trabalho Debian**, **Xfce** e **Utilitários de sistema padrão**. Deixe os demais ambientes gráficos desmarcados.
- Use **DHCP** para IPv4. Se o servidor DHCP ainda estiver pendente durante a instalação, prossiga sem rede e mantenha o IPv4 automático após o primeiro boot.
- Quando o DHCP do `srv-infra` estiver ativo com a reserva para esse MAC, o cliente deverá receber **`172.20.20.50/16`**, gateway e DNS **`172.20.20.1`** e domínio de busca **`g20rc2.com.br`**.

## 5. Confira se as VMs estão prontas

Após a instalação, remova a ISO do drive virtual se a máquina voltar ao instalador. Ligue as três VMs e execute em cada uma:

```bash
hostname
ip -br link
ip -br addr
ip route
```

- **`srv-infra`** deve mostrar duas interfaces de rede além de `lo`, com os dois IPs fixos e a rota padrão pela interface externa.
- **`srv-mail`** deve mostrar `172.20.20.2/16` e conseguir executar `ping -c 3 172.20.20.1` com o `srv-infra` ligado.
- **`cliente01`** deve mostrar o MAC `02:00:00:20:00:50` na interface interna. Confirme o IP `172.20.20.50` depois de configurar o DHCP no `srv-infra`.

Com o Debian instalado e os adaptadores conferidos, siga para a configuração de **encaminhamento IPv4, NAT e DHCP** no `srv-infra`. [Reconstrução do servidor de infraestrutura](srv-infra.md#reconstrução)
