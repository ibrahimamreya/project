#!/usr/bin/env bash
set -u

VM1="192.168.0.2"
VM2="192.168.0.254"
VM3="192.168.0.3"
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
echo " Cross-VM Network & Scenario Readiness Check (from VM1)"
echo "============================================================"

# 1. Basic Layer 2/3 Connectivity
check "VM1 IP is configured as ${VM1}" bash -c "ip -4 addr show | grep -q '${VM1}/24'"
check "Ping VM2 Server (${VM2})" ping -c 2 -W 1 "$VM2"
check "Ping VM3 Attacker/Proxy (${VM3})" ping -c 2 -W 1 "$VM3"

# 2. ARP Cache Population (Session 1 - Exp 9)
check "ARP table has MAC entries for VM2 and VM3" bash -c "arp -n | grep -q '${VM2}' && arp -n | grep -q '${VM3}'"

# 3. DNS Server & Cache Dump on VM2 (Session 2 - Exp 7)
check "VM1 /etc/resolv.conf points to VM2 (${VM2})" grep -q "$VM2" /etc/resolv.conf
check "Authoritative query for www.example.com resolves to 192.168.0.101 via VM2" bash -c "dig @${VM2} www.example.com +short | grep -q '192.168.0.101'"

# 4. Telnet & SSH Ports on VM2 (Session 1/2/3 - Exp 5 & 6)
check "Telnet port 23 reachable on VM2 (${VM2})" nc -zv -w 2 "$VM2" 23
check "SSH port 22 reachable on VM2 (${VM2})" nc -zv -w 2 "$VM2" 22

# 5. Apache/PHP Backend on VM2 (Session 2 - Exp 12)
check "Apache PHP backend on VM2 returns SERVER_ADDR=${VM2}" bash -c "curl -s http://${VM2}/index.php | grep -q '${VM2}'"

echo "============================================================"
echo " Summary: ${PASS} PASSED, ${FAIL} FAILED"
echo "============================================================"
[[ "$FAIL" -eq 0 ]]
