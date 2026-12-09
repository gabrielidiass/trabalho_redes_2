#!/bin/sh
set -eu

if [ "$(id -u)" -ne 0 ] || [ "$#" -ne 3 ]; then
    echo "Uso: sudo sh $0 CERTIFICADO CHAVE_PRIVADA CA_PUBLICA" >&2
    exit 1
fi

certificado=$1
chave=$2
ca=$3
dominio=g20rc2.com.br
servidor=mail.$dominio
ip_lan=172.20.20.2
certificado_instalado=/etc/ssl/fgs/$servidor.crt
chave_instalada=/etc/ssl/private/$servidor.key

openssl verify -purpose sslserver -verify_hostname "$servidor" -CAfile "$ca" "$certificado"
publica_certificado=$(openssl x509 -in "$certificado" -noout -pubkey)
publica_chave=$(openssl pkey -in "$chave" -pubout)
if [ "$publica_certificado" != "$publica_chave" ]; then
    echo 'O certificado e a chave privada precisam formar um par.' >&2
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive
printf 'postfix postfix/main_mailer_type select Internet Site\npostfix postfix/mailname string %s\n' "$dominio" |
    debconf-set-selections
apt-get update
apt-get install -y postfix dovecot-imapd ca-certificates openssl bind9-dnsutils

install -d -m 0755 /etc/ssl/fgs
install -o root -g root -m 0644 "$certificado" "$certificado_instalado"
install -o root -g root -m 0600 "$chave" "$chave_instalada"

getent group fgs-mail >/dev/null || groupadd --system fgs-mail
for conta in desenvolvimento atendimento; do
    if ! getent passwd "$conta" >/dev/null; then
        useradd --create-home --user-group --shell /usr/sbin/nologin "$conta"
    fi
    usermod --shell /usr/sbin/nologin --append --groups fgs-mail "$conta"
    home=$(getent passwd "$conta" | cut -d: -f6)
    grupo=$(id -gn "$conta")
    chmod 0700 "$home"
    install -d -m 0700 -o "$conta" -g "$grupo" \
        "$home/Maildir" "$home/Maildir/cur" "$home/Maildir/new" "$home/Maildir/tmp"
done

cat >/etc/pam.d/dovecot <<'EOF'
auth requisite pam_succeed_if.so quiet user ingroup fgs-mail
@include common-auth
@include common-account
@include common-session
EOF

cat >/etc/dovecot/conf.d/99-fgs-mail.conf <<EOF
protocols = imap
listen = $ip_lan
mail_location = maildir:~/Maildir
ssl = required
ssl_min_protocol = TLSv1.2
ssl_cert = <$certificado_instalado
ssl_key = <$chave_instalada
disable_plaintext_auth = yes
auth_mechanisms = plain login
auth_username_format = %Ln

service imap-login {
  inet_listener imap {
    port = 0
  }
  inet_listener imaps {
    port = 993
    ssl = yes
  }
}

service auth {
  unix_listener /var/spool/postfix/private/auth {
    mode = 0660
    user = postfix
    group = postfix
  }
}
EOF

printf '%s\n' "$dominio" >/etc/mailname
postconf -e \
    "myhostname = $servidor" \
    "mydomain = $dominio" \
    'myorigin = /etc/mailname' \
    'mydestination = $myhostname, $mydomain, localhost.$mydomain, localhost' \
    "inet_interfaces = $ip_lan, 127.0.0.1" \
    'inet_protocols = ipv4' \
    'mynetworks = 127.0.0.0/8' \
    'home_mailbox = Maildir/' \
    'relayhost =' \
    'relay_domains =' \
    'smtpd_relay_restrictions = reject_unauth_destination' \
    'smtpd_sasl_auth_enable = no' \
    'smtpd_tls_security_level = may' \
    "smtpd_tls_cert_file = $certificado_instalado" \
    "smtpd_tls_key_file = $chave_instalada"

postconf -M 'submission/inet=submission inet n - y - - smtpd'
postconf -P \
    'submission/inet/syslog_name=postfix/submission' \
    'submission/inet/smtpd_tls_security_level=encrypt' \
    'submission/inet/smtpd_tls_mandatory_protocols=!SSLv2,!SSLv3,!TLSv1,!TLSv1.1' \
    'submission/inet/smtpd_tls_auth_only=yes' \
    'submission/inet/smtpd_tls_loglevel=1' \
    'submission/inet/smtpd_sasl_auth_enable=yes' \
    'submission/inet/smtpd_sasl_type=dovecot' \
    'submission/inet/smtpd_sasl_path=private/auth' \
    'submission/inet/smtpd_sasl_security_options=noanonymous' \
    'submission/inet/smtpd_recipient_restrictions=permit_sasl_authenticated,reject'

doveconf -n
postfix check
systemctl enable dovecot postfix
systemctl restart dovecot
systemctl restart postfix
ss -ltn '( sport = :25 or sport = :587 or sport = :993 )'
stat -c '%a %U:%G %n' /var/spool/postfix/private/auth
