# Testes do srv-infra na rede interna

Capturas feitas em 08/12/2026 na interface `enp0s3` do `srv-infra`, após reiniciar o servidor. Uma VM de teste na `fgs-lan` usou o MAC reservado para `cliente01` e iniciou sem endereço IPv4.

## Concessão DHCP

Abra [dhcp.pcap](dhcp.pcap). Os quatro quadros usam o identificador de transação `0x14a3cb53`.

| Quadro | Mensagem | O que observar |
| --- | --- | --- |
| 1 | Discover | O MAC `02:00:00:20:00:50` envia de `0.0.0.0:68` para `255.255.255.255:67`. |
| 2 | Offer | O servidor `172.20.20.1` oferece o endereço reservado `172.20.20.50`. O campo `Your IP address` contém o IP oferecido. |
| 3 | Request | O cliente solicita `172.20.20.50` e identifica o servidor escolhido como `172.20.20.1`. |
| 4 | ACK | O servidor confirma a concessão de 600 segundos e entrega máscara `255.255.0.0`, gateway e DNS `172.20.20.1`, domínio e lista de busca `g20rc2.com.br`. |

O cliente usou o DNS recebido via DHCP para consultar A, MX e PTR. O MX retornou `10 mail.g20rc2.com.br.`, e a consulta a `inexistente.g20rc2.com.br` retornou `NXDOMAIN`, que indica a inexistência do nome na zona. Uma conexão HTTPS a `deb.debian.org` retornou 200 e incrementou o contador da regra de masquerade.

## Redirecionamento e TLS

Abra [http-tls.pcap](http-tls.pcap) e use o filtro de exibição `ip.addr == 172.20.20.1 && (http || tls.handshake.type)`.

1. Na porta 80, o cliente envia `GET /` com `Host: www.g20rc2.com.br`. A resposta é `301 Moved Permanently` com `Location: https://www.g20rc2.com.br/`. A intranet redireciona para seu próprio nome HTTPS.
2. Na porta 443, o quadro 60 contém o `ClientHello` do site institucional com o nome `www.g20rc2.com.br` na extensão SNI. O quadro 62 contém o `ServerHello` do Apache. Na intranet, os quadros 81 e 83 mostram a mesma troca para `intranet.g20rc2.com.br`.
3. A partir da VM de teste, o `curl` validou o nome dos dois certificados e sua cadeia com o [certificado público da CA](../fgs-sistemas-laboratorio.crt). O site institucional retornou 200. A intranet retornou 200 com as credenciais válidas de ambas as contas.

## Investigação de falha na intranet

A tentativa com senha incorreta para `desenvolvimento` retornou 401 às 17h01min37s. Na mesma hora, o log de erro registrou o cliente `172.20.20.50:34380` e a causa `AH01617: authentication failure for "/": Password Mismatch`. A tentativa seguinte com a credencial correta retornou 200.

| Log | Registro observado |
| --- | --- |
| `/var/log/apache2/fgs-intranet-access.log` | `172.20.20.50 - desenvolvimento [08/Dec/2026:17:01:37 -0300] "GET / HTTP/1.1" 401` |
| `/var/log/apache2/fgs-intranet-error.log` | `[client 172.20.20.50:34380] AH01617: user desenvolvimento: authentication failure for "/": Password Mismatch` |
| `/var/log/apache2/fgs-intranet-access.log` | `172.20.20.50 - desenvolvimento [08/Dec/2026:17:01:37 -0300] "GET / HTTP/1.1" 200` |
