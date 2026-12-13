[English](README.md) | **Türkçe**

# SMB Servisi Güvenlik Sıkılaştırma Laboratuvarı (Ubuntu Server 24.04)

Bu proje, Ubuntu Server 24.04 LTS üzerinde çalışan bir Samba (SMB) dosya paylaşım servisinin **saldırı yüzeyini daraltmak** amacıyla gerçekleştirilen uçtan uca güvenlik denetimi, sıkılaştırma (hardening), doğrulama ve otomasyon çalışmasını belgelemektedir.

Çalışma boyunca önce kasıtlı olarak zafiyetli bir başlangıç (baseline) ortamı kurulmuş, `nmap`, `smbclient`, `ss` ve `ufw` ile mevcut riskler kanıtlanmış; ardından en az ayrıcalık (least privilege) ve derinlemesine savunma (defense in depth) ilkeleriyle servis sıkılaştırılarak tüm iyileştirmeler tekrar doğrulanmıştır.

---

## Laboratuvar Ortamı

| Bileşen | Detay |
| :--- | :--- |
| **İşletim Sistemi** | Ubuntu Server 24.04 LTS (VMware) |
| **SMB Servisi** | Samba `4.19.5-Ubuntu` |
| **Denetim Araçları** | `nmap 7.94SVN`, `smbclient`, `testparm`, `ss`, `ufw`, `journalctl` |
| **Ağ Yapısı** | NAT (`192.168.133.130`) + Host-Only (`192.168.177.129` / `ens34`) |
| **Yetkili Test Hesabı** | `finuser` (`/usr/sbin/nologin`, grup: `smb_finance`) |

---

## Öncesi vs. Sonrası Güvenlik Karşılaştırması

| Güvenlik Kontrolü | Sıkılaştırma Öncesi (Baseline) | Sıkılaştırma Sonrası (Hardened) | Kanıt |
| :--- | :--- | :--- | :--- |
| **Desteklenen Protokoller** | `NT LM 0.12 (SMBv1)`, `SMB 2.x`, `SMB 3.x` | Yalnızca `SMB 3.1.1` (`server min protocol = SMB3`) | [Before](evidence/before/05_nmap_smb.txt) / [After](evidence/after/05_nmap_smb.txt) |
| **Mesaj İmzalama** | `disabled` (`not required`) | `mandatory` (`enabled and required`) | [Before](evidence/before/05_nmap_smb.txt) / [After](evidence/after/05_nmap_smb.txt) |
| **Trafik Şifreleme** | `off` | `required` (`--client-protection=encrypt` doğrulandı) | [After Auth](evidence/after/07_smbclient_auth.txt) |
| **NetBIOS ve Açık Portlar** | `nmbd` aktif (UDP 137/138), TCP 139 & 445 tüm arayüzlerde (`0.0.0.0`) | `nmbd` kapalı, TCP 139 `closed`, yalnızca Host-Only/Loopback TCP 445 | [Before](evidence/before/02_ports_ss.txt) / [After](evidence/after/02_ports_ss.txt) |
| **Güvenlik Duvarı (UFW)** | `inactive` | `active` (`default deny incoming`, `ens34` üzerinden yalnızca TCP 22 ve 445) | [Before](evidence/before/03_ufw_status.txt) / [After](evidence/after/03_ufw_status.txt) |
| **Paylaşımlar & Anonim Erişim** | `public`, `backup`, `finance` — tümünde anonim `READ/WRITE` | `public` ve `backup` silindi; anonim erişim `NT_STATUS_ACCESS_DENIED` | [Before](evidence/before/06_smbclient_anon.txt) / [After](evidence/after/06_smbclient_denied.txt) |
| **POSIX Dizin İzinleri** | `/srv/samba/*` için `0777` (`drwxrwxrwx`) | `/srv/samba/finance` için `2770` (`drwxrws--- root:smb_finance`), dosyalar `0660` | [Before](evidence/before/04_permissions.txt) / [After](evidence/after/04_permissions.txt) |
| **Denetim Loglaması** | Temel dosya loglaması | `auth_audit:3` + `vfs_full_audit` (`smbd_audit` dosya olayları) | [Audit Logs](evidence/after/08_audit_logs.txt) |

---

## Uygulanan Sıkılaştırma Adımları

1. **Hesap ve Grup İzolasyonu:** Kabuk erişimi kapalı (`/usr/sbin/nologin`) özel servis kullanıcısı (`finuser`) ve `smb_finance` grubu oluşturuldu.
2. **Saldırı Yüzeyi Daraltma:** Gereksiz `public` ve `backup` paylaşımları ile dizinleri tamamen kaldırıldı.
3. **POSIX İzin Sıkılaştırması:** `/srv/samba/finance` dizinine `root:smb_finance` sahipliği ve `2770` (setgid) izni uygulanarak grup dışı yerel erişim engellendi.
4. **Samba (`smb.conf`) Sıkılaştırması:**
   * `server min protocol = SMB3`, `server signing = mandatory`, `smb encrypt = required`
   * `map to guest = Never`, `restrict anonymous = 2`, `guest ok = no`, `valid users = @smb_finance`
   * `disable netbios = yes`, `smb ports = 445`, `interfaces = lo ens34`, `bind interfaces only = yes`
   * `hosts allow = 127.0.0.1 192.168.177.0/24`, `hosts deny = 0.0.0.0/0`
   * `vfs objects = full_audit` ile dosya okuma, yazma, silme ve bağlantı olaylarının kaydedilmesi sağlandı.
5. **Servis ve Ağ Katmanı Savunması:** `nmbd` servisi kalıcı olarak devre dışı bırakıldı (`systemctl disable --now nmbd`); `ufw` üzerinde varsayılan gelen trafik engellenip yalnızca `ens34` Host-Only alt ağından TCP `22` ve `445` portlarına izin verildi.

---

## Depo Yapısı

```text
smb-hardening-lab/
├── configs/
│   ├── smb.conf.before          # Zafiyetli başlangıç yapılandırması
│   └── smb.conf.after           # Sıkılaştırılmış nihai yapılandırma
├── evidence/
│   ├── before/                  # Sıkılaştırma öncesi denetim çıktıları (01-06)
│   └── after/                   # Sıkılaştırma sonrası doğrulama ve audit logları (01-08)
├── scripts/
│   └── smb_audit.sh             # Tekrar kullanılabilir SMB güvenlik denetim betiği
├── README.md                    # İngilizce dokümantasyon
└── README.tr.md                 # Türkçe dokümantasyon
```

---

## Otomatik Denetim Betiği Kullanımı

`scripts/smb_audit.sh` betiği, sunucu üzerindeki Samba yapılandırmasını, açık portları, UFW kurallarını, dizin izinlerini, Nmap SMB taramasını, anonim/eski protokol reddi testlerini ve `smbd_audit` loglarını tek seferde toplar:

```bash
chmod +x scripts/smb_audit.sh
sudo ./scripts/smb_audit.sh 192.168.177.129 ./audit-output
```

---

## Öne Çıkan Doğrulama Bulguları

* **Anonim Erişim Engeli:** `smbclient -N -L //192.168.177.129` ve `//192.168.177.129/finance` istekleri `NT_STATUS_ACCESS_DENIED` ile reddedildi.
* **Eski Protokol Reddi:** `SMB2` bağlantı denemesi `NT_STATUS_NOT_SUPPORTED` ile engellendi; `nmap` çıktısında yalnızca `3:1:1` protokolü ve zorunlu imzalama doğrulandı.
* **Yetkili Şifreli Erişim:** `finuser` hesabı ile `smbclient -U finuser -m SMB3 --client-protection=encrypt` üzerinden okuma, yazma ve silme işlemleri sorunsuz tamamlandı ve `smbd_audit` günlüklerinde (`openat`, `unlinkat`, `disconnect`) kaydedildi.