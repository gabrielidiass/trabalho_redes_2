#!/bin/sh
set -eu
umask 022

if [ "$#" -ne 1 ]; then
    printf 'Uso: %s caminho/fgs-sistemas-laboratorio.crt\n' "$0" >&2
    exit 2
fi

ca=/usr/local/share/ca-certificates/fgs-sistemas-laboratorio.crt
install -m 0644 "$1" "$ca"
update-ca-certificates

for app in firefox-esr thunderbird; do
    policies_dir="/usr/lib/$app/distribution"
    install -d -m 0755 "$policies_dir"
    cat >"$policies_dir/policies.json" <<EOF
{
  "policies": {
    "Certificates": {
      "Install": ["$ca"]
    }
  }
}
EOF
done

isp_dir=/usr/lib/thunderbird/isp
install -d -m 0755 "$isp_dir"
cat >"$isp_dir/g20rc2.com.br.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<clientConfig version="1.1">
  <emailProvider id="g20rc2.com.br">
    <domain>g20rc2.com.br</domain>
    <displayName>FGS Sistemas</displayName>
    <displayShortName>FGS Sistemas</displayShortName>
    <incomingServer type="imap">
      <hostname>mail.g20rc2.com.br</hostname>
      <port>993</port>
      <socketType>SSL</socketType>
      <authentication>password-cleartext</authentication>
      <username>%EMAILADDRESS%</username>
    </incomingServer>
    <outgoingServer type="smtp">
      <hostname>mail.g20rc2.com.br</hostname>
      <port>587</port>
      <socketType>STARTTLS</socketType>
      <authentication>password-cleartext</authentication>
      <username>%EMAILADDRESS%</username>
    </outgoingServer>
  </emailProvider>
</clientConfig>
EOF
