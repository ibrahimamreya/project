#!/usr/bin/env bash
set -euo pipefail

STUDENT_USER="student"
EXAM_DIR="/home/${STUDENT_USER}/exam_files"

if [[ "$EUID" -ne 0 ]]; then
  echo "Please run as root: sudo bash $0"
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

echo "[*] 1/5 Installing all exam tools (Crypto, Sniffing/Attacks, Tunneling/Web)..."
apt-get update -y
apt-get install -y \
  net-tools iputils-ping curl wget nano vim \
  wireshark tcpdump netcat-openbsd \
  openssl openssh-client openssh-server \
  bless gcc make libpcap-dev \
  telnet dnsutils firefox \
  netwox python3-scapy \
  strongswan strongswan-starter ipsec-tools \
  apache2 php libapache2-mod-php \
  bind9 bind9utils \
  openbsd-inetd telnetd \
  nginx

# Allow non-root Wireshark packet capture
echo "wireshark-common wireshark-common/install-setuid boolean true" | debconf-set-selections
dpkg-reconfigure -f noninteractive wireshark-common
usermod -aG wireshark "$STUDENT_USER" || true

echo "[*] 2/5 Configuring services so there are zero port conflicts..."
# Enable Telnet (port 23)
grep -q "^telnet" /etc/inetd.conf || echo "telnet stream tcp nowait telnetd /usr/sbin/tcpd /usr/sbin/in.telnetd" >> /etc/inetd.conf
systemctl enable openbsd-inetd
systemctl restart openbsd-inetd

# Enable SSH (port 22)
systemctl enable ssh
systemctl restart ssh

# Configure Apache + PHP (port 80) and keep nginx installed-but-disabled to avoid port 80 collision
systemctl stop nginx || true
systemctl disable nginx

rm -f /var/www/html/index.html
cat <<'EOF' > /var/www/html/index.php
<html>
<head><title>Webserver 1</title></head>
<body>
<h1 align="center">Welcome To Webserver 1</h1>
<p align="center">My IP address is: <?php echo $_SERVER["SERVER_ADDR"]; ?></p>
<p align="center">Your IP address is: <?php echo $_SERVER["REMOTE_ADDR"]; ?></p>
</body>
</html>
EOF
systemctl enable apache2
systemctl restart apache2

echo "[*] 3/5 Configuring BIND9 DNS (port 53) for isolated offline cache poisoning..."
mkdir -p /var/cache/bind
chown bind:bind /var/cache/bind

cat <<'EOF' > /etc/bind/named.conf.options
options {
        directory "/var/cache/bind";
        dump-file "/var/cache/bind/dump.db";
        recursion yes;
        allow-query { any; };
        allow-recursion { any; };
        forwarders { 192.168.0.1; };
        forward only;
        dnssec-validation no;
        listen-on { any; };
};
EOF

if ! grep -q 'zone "example.com"' /etc/bind/named.conf.local; then
  cat <<'EOF' >> /etc/bind/named.conf.local
zone "example.com" {
    type master;
    file "/var/cache/bind/example.com.db";
};
EOF
fi

cat <<'EOF' > /var/cache/bind/example.com.db
$TTL 3D
@   IN  SOA ns.example.com. admin.example.com. (
            2008111001
            8H
            2H
            4W
            1D )
@   IN  NS  ns.example.com.
www IN  A   192.168.0.101
ns  IN  A   192.168.0.254
EOF
chown bind:bind /var/cache/bind/example.com.db
systemctl enable bind9
systemctl restart bind9

echo "[*] 4/5 Pre-staging Category 1 cryptography & PKI files in ${EXAM_DIR}..."
mkdir -p "${EXAM_DIR}/demoCA/certs" "${EXAM_DIR}/demoCA/crl" "${EXAM_DIR}/demoCA/newcerts"
touch "${EXAM_DIR}/demoCA/index.txt"
echo "1000" > "${EXAM_DIR}/demoCA/serial"
cp /usr/lib/ssl/openssl.cnf "${EXAM_DIR}/openssl.cnf"

python3 -c 'print("Network Security Lab Exam Sample Payload - 64 Bytes Minimum! 1234567890", end="")' > "${EXAM_DIR}/sample64.txt"
echo "Official Contract Agreement - Do Not Alter Without Authorization." > "${EXAM_DIR}/contract.txt"
echo "Input text for hash and MAC verification." > "${EXAM_DIR}/Input.txt"
echo "Arbitrary text to be digitally signed." > "${EXAM_DIR}/signfile.txt"
chown -R "${STUDENT_USER}:${STUDENT_USER}" "$EXAM_DIR"

echo "[*] 5/5 Adding quick role-switcher helper (/usr/local/bin/set-role)..."
cat <<'EOF' > /usr/local/bin/set-role
#!/usr/bin/env bash
set -euo pipefail
ROLE="${1:-}"
CON_NAME="$(nmcli -t -f NAME,TYPE con show | grep ':802-3-ethernet' | head -n1 | cut -d: -f1)"

case "$ROLE" in
  vm1) IP="192.168.0.2/24";   HOST="client-vm1" ;;
  vm2) IP="192.168.0.254/24"; HOST="server-vm2" ;;
  vm3) IP="192.168.0.3/24";   HOST="gateway-vm3" ;;
  *)
    echo "Usage: sudo set-role <vm1|vm2|vm3>"
    exit 1
    ;;
esac

hostnamectl set-hostname "$HOST"
nmcli con mod "$CON_NAME" ipv4.method manual ipv4.addresses "$IP" ipv4.gateway "" ipv4.dns "192.168.0.254"
nmcli con down "$CON_NAME" || true
nmcli con up "$CON_NAME"
echo "[+] Configured as $HOST ($IP) with DNS 192.168.0.254"
EOF
chmod +x /usr/local/bin/set-role

echo "=================================================================="
echo "[+] Unified Ubuntu Desktop Golden Image is ready!"
echo "=================================================================="