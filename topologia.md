# Topologia de rede da FGS Sistemas

Topologia planejada para o Trabalho Final de Redes II. As três máquinas virtuais usam Debian 11 no VirtualBox. O domínio interno é `g20rc2.com.br`.

```mermaid
flowchart TB
    internet["Internet"]
    wan["Rede NAT do VirtualBox · fgs-wan<br/>10.20.0.0/24 · gateway 10.20.0.1"]
    infra["srv-infra · infraestrutura<br/>WAN 10.20.0.10/24 · LAN 172.20.20.1/16<br/>Roteamento/NAT, DHCP, DNS, SSH, Apache e Samba"]
    lan["Rede interna do VirtualBox · fgs-lan<br/>172.20.0.0/16"]
    mail["srv-mail · 172.20.20.2/16 fixo<br/>Postfix, Dovecot e SSH"]
    cliente["cliente01 · 172.20.20.50/16 via DHCP<br/>Navegador, arquivos, SSH e e-mail"]

    internet --- wan
    wan ---|Interface externa| infra
    infra ---|Interface interna| lan
    lan --- mail
    lan --- cliente
```

## Endereçamento e serviços

| Parâmetro | Configuração planejada |
| --- | --- |
| Gateway e DNS da LAN | `172.20.20.1` (`srv-infra`) |
| Faixa DHCP dinâmica | `172.20.20.100` a `172.20.20.199` |
| Reserva DHCP do cliente | `172.20.20.50` para o MAC `02:00:00:20:00:50` |
| Sites no `srv-infra` | `www.g20rc2.com.br` e `intranet.g20rc2.com.br` |
| Servidor de e-mail | `mail.g20rc2.com.br` (`srv-mail`), destino do registro MX |

O `srv-infra` está conectado à rede interna `fgs-lan` e à rede NAT `fgs-wan`. Os endereços de `srv-mail` e `cliente01` registram o plano para as duas VMs. Uma VM temporária na LAN confirmou a reserva DHCP do cliente. [Configuração implantada no srv-infra](organizacao/srv-infra.md)
