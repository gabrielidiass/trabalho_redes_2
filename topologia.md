# Topologia e endereçamento

As três máquinas usam Debian 11 no VirtualBox. O domínio do grupo é `g20rc2.com.br`.

```mermaid
flowchart TB
    wan["Rede NAT: fgs-wan<br/>10.20.0.0/24"]
    infra["srv-infra"]
    lan["Rede interna: fgs-lan<br/>172.20.0.0/16"]
    mail["srv-mail"]
    cliente["cliente01"]

    wan --- infra
    infra --- lan
    lan --- mail
    lan --- cliente
```

| Máquina | Endereço | Função |
| --- | --- | --- |
| `srv-infra` | LAN `172.20.20.1/16`; WAN `10.20.0.10/24` | Roteamento/NAT, DHCP, DNS, SSH, Apache e Samba |
| `srv-mail` | `172.20.20.2/16` fixo | SMTP, IMAP e SSH |
| `cliente01` | `172.20.20.50/16` por DHCP | Estação cliente |

Na rede interna, `172.20.20.1` é o gateway e o DNS. O DHCP distribui endereços de `172.20.20.100` a `172.20.20.199` e reserva `172.20.20.50` para o MAC `02:00:00:20:00:50`. A saída pela rede NAT usa o gateway `10.20.0.1`.

O DNS aponta `www.g20rc2.com.br` e `intranet.g20rc2.com.br` para `srv-infra`, e `mail.g20rc2.com.br` (destino do MX) para `srv-mail`.
