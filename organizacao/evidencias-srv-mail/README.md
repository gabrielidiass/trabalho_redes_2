# Evidências do serviço de e-mail

Testes de 08/12/2026, com horários de Brasília. A estação `cliente01` usou o IP `172.20.20.50` e o DNS `172.20.20.1` recebidos via DHCP.

## Envio e leitura no Thunderbird

No Thunderbird, a conta `desenvolvimento@g20rc2.com.br` enviou a mensagem **Redes II - teste de entrega SMTP e IMAP** às 19:50. A mensagem foi aberta na caixa de entrada de `atendimento@g20rc2.com.br`. Às 19:51:45, uma consulta IMAP em modo somente leitura confirmou o UID `1`, a flag `\Seen` e o cabeçalho `Message-ID: <4e1a8277-c8b7-48e1-8bb6-d023e539b322@g20rc2.com.br>`.

Trechos de `/var/log/mail.log` na `srv-mail`. O processo `smtpd[12889]` registrou TLS 1.3 para a conexão da estação às 19:50:45. O ID de fila une a autenticação por SASL, o cabeçalho da mensagem e a entrega nas etapas seguintes.

```text
Dec  8 19:50:08 srv-mail dovecot: imap-login: Login: user=<atendimento>, method=PLAIN, rip=172.20.20.50, lip=172.20.20.2, mpid=12887, TLS, session=<TjEDKidizsGsFBQy>
Dec  8 19:50:45 srv-mail postfix/submission/smtpd[12889]: E1C83FF8AC: client=cliente01.g20rc2.com.br[172.20.20.50], sasl_method=PLAIN, sasl_username=desenvolvimento
Dec  8 19:50:45 srv-mail postfix/cleanup[12894]: E1C83FF8AC: message-id=<4e1a8277-c8b7-48e1-8bb6-d023e539b322@g20rc2.com.br>
Dec  8 19:50:45 srv-mail postfix/qmgr[12829]: E1C83FF8AC: from=<desenvolvimento@g20rc2.com.br>, size=731, nrcpt=1 (queue active)
Dec  8 19:50:46 srv-mail postfix/local[12895]: E1C83FF8AC: to=<atendimento@g20rc2.com.br>, relay=local, delay=0.14, delays=0.1/0.02/0/0.02, dsn=2.0.0, status=sent (delivered to maildir)
Dec  8 19:50:46 srv-mail postfix/qmgr[12829]: E1C83FF8AC: removed
```

O Atendimento respondeu pelo Thunderbird às 19:52. O Postfix registrou o login SASL `atendimento` para a resposta, com ID de fila `0CE9EFF8AC`. A resposta foi aberta na caixa de entrada de Desenvolvimento.

## TLS e autenticação

| Teste a partir da `cliente01` | Resultado |
| --- | --- |
| SMTP na porta 587 e IMAP na 993 | TLS 1.3 nas duas portas, com validação da CA e do nome `mail.g20rc2.com.br` |
| SMTP 587 antes de STARTTLS | `530 5.7.0 Must issue a STARTTLS command first` |
| SMTP 587 com TLS e sem autenticação | `554 5.7.1 Recipient address rejected: Access denied` |
| SMTP 587 autenticado para `example.invalid` | `554 5.7.1 Relay access denied` |
| IMAP 993 com senha incorreta | `[AUTHENTICATIONFAILED] Authentication failed.` |

## DNS e recebimento pelo MX

```console
$ dig +short g20rc2.com.br MX
10 mail.g20rc2.com.br.
$ dig +short mail.g20rc2.com.br A
172.20.20.2
$ dig +short -x 172.20.20.2
mail.g20rc2.com.br.
```

O MX de preferência `10` indica a outros servidores de correio o host que recebe mensagens para o domínio por SMTP na porta `25`. O A resolve o alvo do MX para o IP da `srv-mail` na rede interna. Para enviar mensagens, o Thunderbird usa diretamente o servidor configurado na porta `587`. O Postfix entrega aos destinatários locais em Maildir, e o Thunderbird lê as caixas pelo Dovecot na porta `993`.

Após a reinicialização da `srv-mail`, a `cliente01` consultou o DNS e enviou **Redes II - recebimento pela rota MX** para `atendimento@g20rc2.com.br` na porta 25 do alvo resolvido. O Postfix devolveu `250 2.0.0 Ok: queued as 9A702FF7D8`. A consulta IMAP confirmou o assunto e o `Message-ID: <179677052851.1641.9409392511858443770@cliente01.g20rc2.com.br>` na caixa de entrada.

```text
Dec  8 19:55:26 srv-mail postfix/smtpd[1196]: 9A702FF7D8: client=cliente01.g20rc2.com.br[172.20.20.50]
Dec  8 19:55:26 srv-mail postfix/local[1199]: 9A702FF7D8: to=<atendimento@g20rc2.com.br>, relay=local, delay=0.22, delays=0.13/0.08/0/0.02, dsn=2.0.0, status=sent (delivered to maildir)
```

Às 19:55, a `srv-mail` estava com um novo ID de boot, o mesmo endereço `172.20.20.2/16` e Postfix, Dovecot e SSH ativos. A estação manteve `172.20.20.50/16` via DHCP. Foram confirmados o login SSH por chave para `glocatelli` com `sudo`, os listeners `25`, `587` e `993`, a negociação TLS nas portas de cliente e a persistência da mensagem original com as flags IMAP `\Seen` e `\Answered`.

Após reiniciar também a `cliente01`, o Thunderbird reabriu com as duas contas e mostrou a mensagem recebida pela rota MX na caixa de entrada de Atendimento.
