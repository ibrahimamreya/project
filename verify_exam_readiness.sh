#!/usr/bin/env bash
set -u

PASS=0
FAIL=0

check() {
  local label="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "[PASS] $label"
    ((PASS++))
  else
    echo "[FAIL] $label"
    ((FAIL++))
  fi
}

echo "============================================================"
echo " Local Exam VM Readiness Check ($(hostname) - $(hostname -I | awk '{print $1}'))"
echo "============================================================"

echo "--- 1. Category 1 Tools & Staged Files (Exp 1, 2, 3) ---"
check "openssl installed" command -v openssl
check "bless hex editor installed" command -v bless
check "gcc & make installed" bash -c "command -v gcc && command -v make"
check "firefox installed" command -v firefox
check "exam_files directory exists" test -d /home/student/exam_files
check "demoCA directory & index/serial staged" bash -c "test -f /home/student/exam_files/demoCA/index.txt && test -f /home/student/exam_files/demoCA/serial"
check "openssl.cnf copied to exam_files" test -f /home/student/exam_files/openssl.cnf
check "sample64.txt (>=64 bytes) staged" bash -c 'test $(wc -c < /home/student/exam_files/sample64.txt) -ge 64'
check "contract.txt, Input.txt, signfile.txt staged" bash -c "test -f /home/student/exam_files/contract.txt && test -f /home/student/exam_files/Input.txt && test -f /home/student/exam_files/signfile.txt"

# Functional Crypto Test (in /tmp so nothing is left behind)
TMP_DIR=$(mktemp -d)
check "OpenSSL RSA keygen + SHA256 sign/verify works" bash -c "
  openssl genrsa -out $TMP_DIR/priv.pem 1024 &&
  openssl rsa -in $TMP_DIR/priv.pem -pubout -out $TMP_DIR/pub.pem &&
  openssl dgst -sha256 -sign $TMP_DIR/priv.pem -out $TMP_DIR/sig /home/student/exam_files/contract.txt &&
  openssl dgst -sha256 -verify $TMP_DIR/pub.pem -signature $TMP_DIR/sig /home/student/exam_files/contract.txt
"
check "OpenSSL AES-128-CBC encrypt/decrypt works" bash -c "
  openssl enc -aes-128-cbc -in /home/student/exam_files/sample64.txt -out $TMP_DIR/enc.bin -K 0102030405060708090a0b0c0d0e0f10 -iv 0102030405060708090a0b0c0d0e0f10 &&
  openssl enc -d -aes-128-cbc -in $TMP_DIR/enc.bin -out $TMP_DIR/dec.txt -K 0102030405060708090a0b0c0d0e0f10 -iv 0102030405060708090a0b0c0d0e0f10 &&
  cmp -s /home/student/exam_files/sample64.txt $TMP_DIR/dec.txt
"
check "OpenSSL HMAC-SHA256 works" bash -c "openssl dgst -sha256 -hmac 'TestKey' /home/student/exam_files/Input.txt"
rm -rf "$TMP_DIR"

echo "--- 2. Category 2 Tools & Services (Exp 4, 6, 7, 9) ---"
check "wireshark & tcpdump installed" bash -c "command -v wireshark && command -v tcpdump"
check "netcat (nc) installed" command -v nc
check "telnet client installed" command -v telnet
check "dig & nslookup (dnsutils) installed" bash -c "command -v dig && command -v nslookup"
check "netwox installed" command -v netwox
check "python3 scapy module importable" python3 -c "import scapy.all"
check "openbsd-inetd (Telnet server) active on port 23" bash -c "systemctl is-active openbsd-inetd && ss -tln | grep -q ':23 '"
check "BIND9 (named) DNS service active on port 53" bash -c "systemctl is-active named && ss -uln | grep -q ':53 '"
check "BIND9 dump-file configured in named.conf.options" grep -q "dump.db" /etc/bind/named.conf.options
check "sysctl tcp_syncookies accessible" sysctl net.ipv4.tcp_syncookies
check "sysctl ip_forward accessible" sysctl net.ipv4.ip_forward

echo "--- 3. Category 3 Tools & Services (Exp 5, 12) ---"
check "strongSwan (ipsec) installed & active" bash -c "command -v ipsec && systemctl is-active strongswan-starter"
check "SSH server active on port 22" bash -c "systemctl is-active ssh && ss -tln | grep -q ':22 '"
check "Apache2 active on port 80" bash -c "systemctl is-active apache2 && ss -tln | grep -q ':80 '"
check "PHP backend index.php responds locally" bash -c "curl -s http://127.0.0.1/index.php | grep -q 'Welcome To Webserver 1'"
check "nginx installed (stopped by default to avoid port 80 clash)" bash -c "command -v nginx && ! systemctl is-active nginx"
check "set-role helper installed" test -x /usr/local/bin/set-role

echo "============================================================"
echo " Summary: ${PASS} PASSED, ${FAIL} FAILED"
echo "============================================================"
[[ "$FAIL" -eq 0 ]]