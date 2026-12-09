#!/bin/bash
set -euo pipefail
umask 022

# Executar como root no Debian 11 com os dois IPs fixos já configurados.
# O arquivo de credenciais (chmod 600) contém uma senha por linha, nesta ordem:
# intranet desenvolvimento, intranet atendimento, Samba desenvolvimento, Samba atendimento.
credenciais=${1:?Informe o caminho para o arquivo de credenciais}
mapfile -t senhas < "$credenciais"
if [[ ${#senhas[@]} -ne 4 || -z ${senhas[0]} || -z ${senhas[1]} || -z ${senhas[2]} || -z ${senhas[3]} ]]; then
    echo 'O arquivo precisa conter quatro senhas não vazias.' >&2
    exit 1
fi

install -d -m 0700 /root/fgs-infra/originais
for arquivo in /etc/nftables.conf /etc/dhcp/dhcpd.conf /etc/default/isc-dhcp-server \
    /etc/bind/named.conf.options /etc/bind/named.conf.local /etc/bind/bind.keys /etc/resolv.conf \
    /etc/apache2/ports.conf /etc/samba/smb.conf; do
    cp -an "$arquivo" /root/fgs-infra/originais/
done

cat > /etc/sysctl.d/90-fgs-roteamento.conf <<'EOF'
net.ipv4.ip_forward = 1
EOF

cat > /etc/nftables.conf <<'EOF'
#!/usr/sbin/nft -f
flush ruleset

table inet fgs_filtro {
    chain input {
        type filter hook input priority filter; policy drop;
        iifname "lo" accept
        ct state established,related accept
        ct state invalid drop
        ip protocol icmp accept
        iifname "enp0s3" udp sport 68 udp dport 67 accept
        iifname "enp0s3" ip saddr 172.20.0.0/16 udp dport 53 accept
        iifname "enp0s3" ip saddr 172.20.0.0/16 tcp dport { 22, 53, 80, 443, 445 } accept
    }

    chain forward {
        type filter hook forward priority filter; policy drop;
        ct state invalid drop
        iifname "enp0s3" oifname "enp0s8" ip saddr 172.20.0.0/16 ct state { new, established, related } counter accept
        iifname "enp0s8" oifname "enp0s3" ip daddr 172.20.0.0/16 ct state { established, related } counter accept
    }
}

table ip fgs_nat {
    chain postrouting {
        type nat hook postrouting priority srcnat; policy accept;
        oifname "enp0s8" ip saddr 172.20.0.0/16 counter masquerade
    }
}
EOF

cat > /etc/default/isc-dhcp-server <<'EOF'
INTERFACESv4="enp0s3"
INTERFACESv6=""
EOF

cat > /etc/dhcp/dhcpd.conf <<'EOF'
authoritative;
ddns-update-style none;
default-lease-time 600;
max-lease-time 7200;

subnet 172.20.0.0 netmask 255.255.0.0 {
    range 172.20.20.100 172.20.20.199;
    option subnet-mask 255.255.0.0;
    option broadcast-address 172.20.255.255;
    option routers 172.20.20.1;
    option domain-name-servers 172.20.20.1;
    option domain-name "g20rc2.com.br";
    option domain-search "g20rc2.com.br";
}

host cliente01 {
    hardware ethernet 02:00:00:20:00:50;
    fixed-address 172.20.20.50;
}
EOF

cat > /etc/bind/named.conf.options <<'EOF'
acl fgs_lan { 127.0.0.0/8; 172.20.0.0/16; };

options {
    directory "/var/cache/bind";
    listen-on { 127.0.0.1; 172.20.20.1; };
    listen-on-v6 { none; };
    allow-query { fgs_lan; };
    allow-recursion { fgs_lan; };
    allow-transfer { none; };
    recursion yes;
    forward only;
    forwarders { 1.1.1.1; 9.9.9.9; };
    dnssec-validation auto;
};
EOF

# Usar as âncoras publicadas pelo pacote Debian dns-root-data.
ancoras=$(mktemp)
awk '$1=="." && $2=="IN" && $3=="DNSKEY" && $4==257 {
    printf "    . initial-key %s %s %s \"%s\";\n", $4, $5, $6, $7
}' /usr/share/dns/root.key > "$ancoras"
test -s "$ancoras"
{
    printf 'trust-anchors {\n'
    cat "$ancoras"
    printf '};\n'
} > "$ancoras.conf"
if ! cmp -s "$ancoras.conf" /etc/bind/bind.keys; then
    systemctl stop named
    for banco in /var/cache/bind/managed-keys.bind{,.jnl}; do
        if [[ -e $banco ]]; then
            mv "$banco" "/root/fgs-infra/originais/${banco##*/}.$(date +%s)"
        fi
    done
    install -m 0644 "$ancoras.conf" /etc/bind/bind.keys
fi
rm -f "$ancoras" "$ancoras.conf"

cat > /etc/bind/named.conf.local <<'EOF'
zone "g20rc2.com.br" {
    type master;
    file "/etc/bind/db.g20rc2.com.br";
};

zone "20.172.in-addr.arpa" {
    type master;
    file "/etc/bind/db.172.20";
};
EOF

cat > /etc/bind/db.g20rc2.com.br <<'EOF'
$TTL 3600
@ IN SOA srv-infra.g20rc2.com.br. hostmaster.g20rc2.com.br. (
    2026120801 3600 900 1209600 300
)
@          IN NS  srv-infra.g20rc2.com.br.
@          IN MX  10 mail.g20rc2.com.br.
srv-infra  IN A   172.20.20.1
www        IN A   172.20.20.1
intranet   IN A   172.20.20.1
srv-mail   IN A   172.20.20.2
mail       IN A   172.20.20.2
cliente01  IN A   172.20.20.50
EOF

cat > /etc/bind/db.172.20 <<'EOF'
$TTL 3600
@ IN SOA srv-infra.g20rc2.com.br. hostmaster.g20rc2.com.br. (
    2026120801 3600 900 1209600 300
)
@     IN NS  srv-infra.g20rc2.com.br.
1.20  IN PTR srv-infra.g20rc2.com.br.
2.20  IN PTR mail.g20rc2.com.br.
50.20 IN PTR cliente01.g20rc2.com.br.
EOF

install -d -m 0700 /root/fgs-ca
install -d -m 0755 /etc/ssl/fgs /var/www/fgs-www /var/www/fgs-intranet
if [[ ! -e /root/fgs-ca/ca.crt ]]; then
    ( umask 077
      config=$(mktemp /root/fgs-ca/openssl.XXXXXX)
      trap 'rm -f "$config"' EXIT
      cat > "$config" <<'EOF'
[req]
distinguished_name = nome
x509_extensions = extensoes
prompt = no
utf8 = yes

[nome]
CN = FGS Sistemas CA de Laboratório
O = FGS Sistemas
C = BR

[extensoes]
basicConstraints = critical,CA:TRUE,pathlen:0
keyUsage = critical,keyCertSign,cRLSign
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always
EOF
      openssl req -x509 -newkey rsa:3072 -nodes -sha256 -days 3650 -config "$config" \
          -keyout /root/fgs-ca/ca.key -out /root/fgs-ca/ca.crt
    )
fi
openssl verify -CAfile /root/fgs-ca/ca.crt /root/fgs-ca/ca.crt
install -m 0644 /root/fgs-ca/ca.crt /usr/local/share/ca-certificates/fgs-sistemas-laboratorio.crt
update-ca-certificates

emitir_certificado() {
    local nome=$1 destino=$2
    if [[ -s $destino/$nome.crt && -s $destino/$nome.key ]] &&
        openssl x509 -checkend 2592000 -noout -in "$destino/$nome.crt" >/dev/null; then
        return
    fi
    ( umask 077
      local tmp
      tmp=$(mktemp -d /root/fgs-ca/emissao.XXXXXX)
      trap 'rm -f "$tmp/requisicao.csr" "$tmp/extensoes" "$tmp/chave" "$tmp/cert"; rmdir "$tmp"' EXIT
      printf '%s\n' 'basicConstraints=critical,CA:FALSE' 'keyUsage=critical,digitalSignature,keyEncipherment' \
          'extendedKeyUsage=serverAuth' "subjectAltName=DNS:$nome" > "$tmp/extensoes"
      openssl req -new -newkey rsa:2048 -nodes -sha256 -subj "/CN=$nome/O=FGS Sistemas/C=BR" \
          -keyout "$tmp/chave" -out "$tmp/requisicao.csr"
      openssl x509 -req -sha256 -days 397 -in "$tmp/requisicao.csr" \
          -CA /root/fgs-ca/ca.crt -CAkey /root/fgs-ca/ca.key -CAcreateserial \
          -extfile "$tmp/extensoes" -out "$tmp/cert"
      openssl verify -CAfile /root/fgs-ca/ca.crt -purpose sslserver -verify_hostname "$nome" "$tmp/cert"
      install -m 0600 "$tmp/chave" "$destino/$nome.key"
      install -m 0644 "$tmp/cert" "$destino/$nome.crt"
    )
}

emitir_certificado www.g20rc2.com.br /etc/ssl/fgs
emitir_certificado intranet.g20rc2.com.br /etc/ssl/fgs
emitir_certificado mail.g20rc2.com.br /root/fgs-ca

cat > /etc/apache2/ports.conf <<'EOF'
Listen 172.20.20.1:80
<IfModule ssl_module>
    Listen 172.20.20.1:443
</IfModule>
EOF

printf 'ServerName srv-infra.g20rc2.com.br\n' > /etc/apache2/conf-available/fgs-servidor.conf
for site in www intranet; do
    conf=/etc/apache2/sites-available/fgs-$site.conf
    nome=$site.g20rc2.com.br
    cat > "$conf" <<EOF
<VirtualHost 172.20.20.1:80>
    ServerName $nome
    Redirect permanent / https://$nome/
    ErrorLog \${APACHE_LOG_DIR}/fgs-$site-error.log
    CustomLog \${APACHE_LOG_DIR}/fgs-$site-access.log combined
</VirtualHost>

<VirtualHost 172.20.20.1:443>
    ServerName $nome
    DocumentRoot /var/www/fgs-$site
    SSLEngine on
    SSLProtocol -all +TLSv1.2 +TLSv1.3
    SSLCertificateFile /etc/ssl/fgs/$nome.crt
    SSLCertificateKeyFile /etc/ssl/fgs/$nome.key
    ErrorLog \${APACHE_LOG_DIR}/fgs-$site-error.log
    CustomLog \${APACHE_LOG_DIR}/fgs-$site-access.log combined
    <Directory /var/www/fgs-$site>
        Options -Indexes
        AllowOverride None
EOF
    if [[ $site == intranet ]]; then
        cat >> "$conf" <<'EOF'
        AuthType Basic
        AuthName "Intranet FGS Sistemas"
        AuthUserFile /etc/apache2/fgs-intranet.htpasswd
        Require valid-user
EOF
    else
        printf '        Require all granted\n' >> "$conf"
    fi
    printf '    </Directory>\n</VirtualHost>\n' >> "$conf"
done

cred_web=$(mktemp /etc/apache2/.fgs-intranet.XXXXXX)
trap 'rm -f "$cred_web"' EXIT
printf '%s\n' "${senhas[0]}" | htpasswd -iB "$cred_web" desenvolvimento
printf '%s\n' "${senhas[1]}" | htpasswd -iB "$cred_web" atendimento
install -m 0640 -o root -g www-data "$cred_web" /etc/apache2/fgs-intranet.htpasswd

cat > /var/www/fgs-www/index.html <<'EOF'
<!doctype html>
<html lang="pt-BR">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>FGS Sistemas</title>
<style>
  body { margin: 0; background: #ecf4f1; color: #17312c; font: 1.1rem/1.65 system-ui, sans-serif; }
  main { max-width: 48rem; margin: 10vh auto; padding: 2rem; }
  h1 { font-size: clamp(2.5rem, 8vw, 5rem); line-height: 1; margin: 0 0 1rem; }
  a { color: #075c4f; }
</style>
<main>
  <h1>FGS Sistemas</h1>
  <p>Desenvolvimento web e consultoria de software para pequenas empresas em Passo Fundo, RS.</p>
  <h2>Serviços</h2>
  <ul>
    <li>Desenvolvimento de sites e aplicações web</li>
    <li>Consultoria para implantação e integração de software</li>
  </ul>
  <p><a href="https://intranet.g20rc2.com.br/">Acessar a intranet</a></p>
</main>
</html>
EOF

cat > /var/www/fgs-intranet/index.html <<'EOF'
<!doctype html>
<html lang="pt-BR">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Intranet | FGS Sistemas</title>
<style>
  body { margin: 0; background: #f3f0e6; color: #242e30; font: 1.1rem/1.65 system-ui, sans-serif; }
  main { max-width: 48rem; margin: 7vh auto; padding: 2rem; overflow-wrap: anywhere; }
  h1 { font-size: clamp(2.5rem, 7vw, 4rem); line-height: 1; }
  a { color: #075156; }
</style>
<main>
  <h1>Intranet FGS Sistemas</h1>
  <h2>Avisos internos</h2>
  <p>Use a pasta Projetos para os arquivos da equipe e mantenha os documentos de atendimento disponíveis para consulta.</p>
  <h2>Arquivos compartilhados</h2>
  <p>No gerenciador de arquivos, abra <a href="smb://srv-infra.g20rc2.com.br/projetos">smb://srv-infra.g20rc2.com.br/projetos</a>. Desenvolvimento pode ler e gravar. Atendimento tem acesso de leitura.</p>
  <h2>E-mail corporativo</h2>
  <p>Use o endereço completo da sua conta no domínio <code>g20rc2.com.br</code>. Configure <code>mail.g20rc2.com.br</code> com SMTP autenticado na porta 587 e STARTTLS para envio, e com IMAP na porta 993 e TLS para leitura.</p>
</main>
</html>
EOF

a2enmod ssl
a2enconf fgs-servidor
a2dissite 000-default
a2ensite fgs-www fgs-intranet

getent group fgs-projetos >/dev/null || groupadd --system fgs-projetos
for conta in desenvolvimento atendimento; do
    id "$conta" >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin "$conta"
    usermod -aG fgs-projetos "$conta"
done
install -d -m 0755 /srv/samba
install -d -m 2750 -o desenvolvimento -g fgs-projetos /srv/samba/projetos
printf '%s\n%s\n' "${senhas[2]}" "${senhas[2]}" | smbpasswd -a -s desenvolvimento
printf '%s\n%s\n' "${senhas[3]}" "${senhas[3]}" | smbpasswd -a -s atendimento
unset senhas

cat > /etc/samba/smb.conf <<'EOF'
[global]
    workgroup = FGS
    server role = standalone server
    interfaces = lo enp0s3
    bind interfaces only = yes
    smb ports = 445
    server min protocol = SMB2_02
    map to guest = Never
    load printers = no
    disable spoolss = yes
    log file = /var/log/samba/log.%m

[projetos]
    path = /srv/samba/projetos
    valid users = desenvolvimento atendimento
    guest ok = no
    read only = yes
    write list = desenvolvimento
    create mask = 0640
    force create mode = 0640
    directory mask = 02750
    force directory mode = 02750
EOF

nft -c -f /etc/nftables.conf
dhcpd -t -4 -cf /etc/dhcp/dhcpd.conf
named-checkconf -z
apache2ctl configtest
testparm -s >/dev/null

sysctl -p /etc/sysctl.d/90-fgs-roteamento.conf
systemctl disable --now nmbd
systemctl enable named isc-dhcp-server apache2 smbd
systemctl restart named isc-dhcp-server apache2 smbd
printf 'search g20rc2.com.br\nnameserver 127.0.0.1\n' > /etc/resolv.conf
sed -i 's/^\([[:space:]]*dns-nameservers[[:space:]]\+\)1\.1\.1\.1$/\1127.0.0.1/' /etc/network/interfaces

# Em uma sessão de implantação remota, carregar o firewall após validar o SSH pela LAN.
if [[ ${FGS_ADIAR_FIREWALL:-0} != 1 ]]; then
    systemctl enable nftables
    systemctl restart nftables
fi
