#!/usr/bin/env bash
# Reusable SMB Security Audit Script (Ubuntu / Samba)
# Usage: sudo ./smb_audit.sh [TARGET_IP] [OUTPUT_DIR]

set -u

TARGET_IP="${1:-192.168.177.129}"
OUT_DIR="${2:-./smb-audit-$(date +%Y%m%d-%H%M%S)}"

mkdir -p "$OUT_DIR"
echo "[*] SMB audit baslatiliyor -> Hedef: $TARGET_IP | Cikti: $OUT_DIR"

echo "[1/7] Samba yapilandirmasi (testparm)..."
testparm -s > "$OUT_DIR/01_testparm.txt" 2>&1

echo "[2/7] Dinlenen SMB/NetBIOS portlari (ss)..."
ss -tulnp | grep -E 'Netid|:(137|138|139|445)\b' > "$OUT_DIR/02_ports_ss.txt" 2>&1

echo "[3/7] Guvenlik duvari durumu (ufw)..."
ufw status verbose > "$OUT_DIR/03_ufw_status.txt" 2>&1

echo "[4/7] Paylasim dizin izinleri (/srv/samba)..."
ls -la /srv/samba /srv/samba/* > "$OUT_DIR/04_permissions.txt" 2>&1

echo "[5/7] Nmap SMB protokol, imzalama ve paylasim taramasi..."
nmap -sV -p 139,445 --script smb-protocols,smb-security-mode,smb2-security-mode,smb-enum-shares "$TARGET_IP" > "$OUT_DIR/05_nmap_smb.txt" 2>&1

echo "[6/7] Anonim erisim ve eski protokol testleri (smbclient)..."
{
  echo "=== Anonim Paylasim Listeleme (-N -L) ==="
  smbclient -N -L "//$TARGET_IP" 2>&1
  echo ""
  echo "=== SMB2 Protokol Testi (-m SMB2) ==="
  smbclient -m SMB2 -N -L "//$TARGET_IP" 2>&1
} > "$OUT_DIR/06_smbclient_checks.txt"

echo "[7/7] Son SMB denetim loglari (smbd_audit)..."
journalctl -t smbd_audit -n 15 --no-pager > "$OUT_DIR/07_audit_logs.txt" 2>&1

echo "[+] Denetim tamamlandi. Kanit dosyalari: $OUT_DIR"
ls -lh "$OUT_DIR"