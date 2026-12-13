**English** | [Türkçe](README.tr.md)

# SMB Service Security Hardening Lab (Ubuntu Server 24.04)

This project documents an end-to-end security audit, hardening, verification, and automation workflow for a Samba (SMB) file-sharing service running on Ubuntu Server 24.04 LTS, with the primary objective of **minimizing the attack surface**.

The lab begins by intentionally deploying an insecure baseline configuration, capturing objective evidence of exposed risks using `nmap`, `smbclient`, `ss`, and `ufw`, and then applying least-privilege and defense-in-depth controls followed by post-hardening verification.

---

## Lab Environment

| Component | Details |
| :--- | :--- |
| **Operating System** | Ubuntu Server 24.04 LTS (VMware) |
| **SMB Service** | Samba `4.19.5-Ubuntu` |
| **Audit Tools** | `nmap 7.94SVN`, `smbclient`, `testparm`, `ss`, `ufw`, `journalctl` |
| **Network Layout** | NAT (`192.168.133.130`) + Host-Only (`192.168.177.129` / `ens34`) |
| **Authorized Account** | `finuser` (`/usr/sbin/nologin`, group: `smb_finance`) |

---

## Before vs. After Security Posture

| Security Control | Before Hardening (Insecure Baseline) | After Hardening | Evidence |
| :--- | :--- | :--- | :--- |
| **Supported Protocols** | `NT LM 0.12 (SMBv1)`, `SMB 2.x`, `SMB 3.x` | `SMB 3.1.1` only (`server min protocol = SMB3`) | [Before](evidence/before/05_nmap_smb.txt) / [After](evidence/after/05_nmap_smb.txt) |
| **Message Signing** | `disabled` (`not required`) | `mandatory` (`enabled and required`) | [Before](evidence/before/05_nmap_smb.txt) / [After](evidence/after/05_nmap_smb.txt) |
| **Traffic Encryption** | `off` | `required` (verified via `--client-protection=encrypt`) | [After Auth](evidence/after/07_smbclient_auth.txt) |
| **NetBIOS & Open Ports** | `nmbd` active (UDP 137/138); TCP 139 & 445 on all interfaces (`0.0.0.0`) | `nmbd` disabled; TCP 139 `closed`; TCP 445 bound only to Host-Only & loopback | [Before](evidence/before/02_ports_ss.txt) / [After](evidence/after/02_ports_ss.txt) |
| **Firewall (UFW)** | `inactive` | `active` (`default deny incoming`; only TCP 22 & 445 allowed on `ens34`) | [Before](evidence/before/03_ufw_status.txt) / [After](evidence/after/03_ufw_status.txt) |
| **Shares & Anonymous Access** | `public`, `backup`, `finance` — all allowing anonymous `READ/WRITE` | `public` & `backup` removed; anonymous access blocked (`NT_STATUS_ACCESS_DENIED`) | [Before](evidence/before/06_smbclient_anon.txt) / [After](evidence/after/06_smbclient_denied.txt) |
| **POSIX Permissions** | `0777` (`drwxrwxrwx`) on `/srv/samba/*` | `2770` (`drwxrws--- root:smb_finance`) on `/srv/samba/finance`; files `0660` | [Before](evidence/before/04_permissions.txt) / [After](evidence/after/04_permissions.txt) |
| **Audit Logging** | Basic file logging | `auth_audit:3` + `vfs_full_audit` (`smbd_audit` file-level events) | [Audit Logs](evidence/after/08_audit_logs.txt) |

---

## Hardening Measures Implemented

1. **Account & Group Isolation:** Created a dedicated non-interactive SMB account (`finuser`, shell `/usr/sbin/nologin`) assigned to the `smb_finance` group.
2. **Attack Surface Reduction:** Removed unnecessary `public` and `backup` shares along with their backing directories.
3. **POSIX Permission Hardening:** Enforced `root:smb_finance` ownership and `2770` (setgid) permissions on `/srv/samba/finance`, blocking unauthorized local access.
4. **Samba (`smb.conf`) Hardening:**
   * Enforced `server min protocol = SMB3`, `server signing = mandatory`, and `smb encrypt = required`.
   * Disabled guest and anonymous enumeration via `map to guest = Never`, `restrict anonymous = 2`, `guest ok = no`, and `valid users = @smb_finance`.
   * Restricted network exposure with `disable netbios = yes`, `smb ports = 445`, `interfaces = lo ens34`, `bind interfaces only = yes`, and `hosts allow = 127.0.0.1 192.168.177.0/24`.
   * Enabled `vfs objects = full_audit` to log connections, reads, writes, and deletions.
5. **Service & Host Firewall Defense:** Permanently disabled `nmbd` (`systemctl disable --now nmbd`) and configured `ufw` with a default-deny incoming policy permitting only TCP `22` and `445` from the Host-Only subnet (`192.168.177.0/24`) on `ens34`.

---

## Repository Structure

```text
smb-hardening-lab/
├── configs/
│   ├── smb.conf.before          # Insecure baseline configuration
│   └── smb.conf.after           # Hardened Samba configuration
├── evidence/
│   ├── before/                  # Pre-hardening audit outputs (01-06)
│   └── after/                   # Post-hardening verification & audit logs (01-08)
├── scripts/
│   └── smb_audit.sh             # Reusable SMB security audit script
├── README.md                    # English documentation
└── README.tr.md                 # Turkish documentation