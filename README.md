# OpenWrt untuk STB ZTE B860H

Firmware OpenWrt siap build untuk STB **ZTE B860H** (Amlogic **S905X**),
dibangun otomatis lewat GitHub Actions:

1. **ImageBuilder resmi OpenWrt** (target `armsr/armv8`) membuat rootfs
   dengan daftar paket di [`config/packages.txt`](config/packages.txt)
   (varian `full`) atau [`config/packages-lite.txt`](config/packages-lite.txt)
   (varian `lite`).
2. Rootfs dipaketkan menjadi image bootable untuk B860H memakai action
   [ophub/amlogic-s9xxx-openwrt](https://github.com/ophub/amlogic-s9xxx-openwrt)
   (di-pin ke commit tertentu, bukan `@main`).
3. Hasilnya file `openwrt_s905x_b860h_*.img.gz` yang bisa ditulis ke
   microSD/flashdisk, dicoba boot, lalu di-install permanen ke eMMC.

## ⚠️ Cek varian STB dulu

| Varian | SoC | Pilihan `board` saat build |
|---|---|---|
| B860H (v1, IndiHome lama) | Amlogic S905X | `s905x-b860h` (default) |
| B860H V5 | Amlogic S905X2 | `s905x2-b860h-v5` |

Salah pilih varian bisa membuat STB tidak mau boot. Lihat label di bawah
STB dan/atau cek SoC dari firmware Android aslinya sebelum build/flash.

## Login & WiFi default

| Akses | Nilai default |
|---|---|
| LuCI / SSH | `http://192.168.1.1`, user `root`, password `password` |
| WiFi AP internal (rtl8189es) | SSID `B860H-WiFi`, password `b860h1234`, channel 6 |

**Segera ganti keduanya setelah instalasi pertama.** Password root diganti
di System → Administration. SSID/password WiFi internal diubah lewat SSH di
`/etc/config/b860h-wifi`, lalu jalankan `/etc/init.d/b860h-wifi restart`
(driver staging rtl8189fs/es tidak tampil sebagai radio di LuCI, jadi AP
dijalankan oleh layanan `b860h-wifi` via hostapd dan di-bridge ke LAN).

## Cara build (GitHub Actions)

1. Buka tab **Actions** repo ini → workflow **Build OpenWrt B860H** →
   **Run workflow**.
2. Pilihan yang tersedia:
   - `openwrt_version` — versi OpenWrt resmi (default `25.12.6`).
   - `kernel` — seri kernel ophub (default **`6.1.y`**; untuk B860H v1
     RAM 1 GB seri ini yang terbukti booting, `6.12.y` dilaporkan gagal).
   - `board` — `s905x-b860h` (default) atau `s905x2-b860h-v5`.
   - `lan_ip` — IP default LAN (default `192.168.1.1`).
   - `variant` — `full` (default, tunnel lengkap) atau `lite` (inti saja:
     LuCI, modem USB, WiFi AP internal, WireGuard).
   - `publish_release` — centang bila hasil build mau diterbitkan sebagai
     GitHub Release; bila tidak, hasil hanya jadi artifact workflow.
3. Tunggu build selesai (±15–30 menit), unduh artifact
   `openwrt-b860h-firmware` atau file dari Release.

> Catatan: untuk menerbitkan Release, workflow memakai `GITHUB_TOKEN`
> bawaan dengan izin `contents: write` yang sudah dinyatakan di file
> workflow. Tidak perlu secret tambahan.

## Cara flash

Panduan lengkap ada di [`docs/FLASHING.md`](docs/FLASHING.md). Ringkasnya:

1. Tulis file `.img.gz` ke microSD (≥8 GB) / flashdisk dengan
   [balenaEtcher](https://etcher.balena.io/) atau [Rufus](https://rufus.ie/).
2. Colok ke STB, tahan tombol reset (di dalam lubang AV) sambil colok
   adaptor daya, lepas setelah beberapa detik.
3. Sambungkan kabel LAN ke STB (atau sambung WiFi `B860H-WiFi`),
   buka `http://192.168.1.1`. Login user `root`, password `password`.
   **Segera ganti password** di System → Administration.
4. Tes dulu dari microSD. Kalau sudah yakin, install permanen ke eMMC
   lewat menu **System → Amlogic Service → Install OpenWrt**, pilih
   perangkat B860H. Jangan cabut daya selama proses.

## Isi firmware (varian full)

Paket bawaan (detail & cara mengubah: [`config/packages.txt`](config/packages.txt)):

- LuCI tema Bootstrap (bahasa bawaan/auto — paket bahasa Indonesia
  `luci-i18n-base-id` tidak tersedia di feed resmi 25.12.6)
- `luci-app-amlogic` — install/update ke eMMC dari web UI
- **WiFi AP internal rtl8189es** aktif saat boot (SSID `B860H-WiFi`),
  plus driver dongle WiFi USB (MT7601U, rtl8xxxu, ath9k-htc)
- **Tunnel/proxy**: OpenClash, **Tailscale** (`luci-app-tailscale-community`),
  **sing-box**, WireGuard, OpenVPN
- **AdGuard Home** (`luci-app-adguardhome`) — terpasang tetapi **tidak
  diaktifkan otomatis** agar tidak bentrok dengan dnsmasq di port 53;
  aktifkan manual dari LuCI bila perlu
- PassWall dan Nikki **tidak** disertakan karena tidak ada di feed resmi
  OpenWrt 25.12.6 (tidak dipaksakan dari sumber tidak resmi)
- Modem USB (QMI/MBIM/Hilink) sebagai WAN, SQM, UPnP, DDNS, Wake-on-LAN,
  nlbwmon, USB storage, alat bantu (bash, curl, htop, nano, iperf3, dll.)

Varian `lite` hanya berisi inti di atas tanpa OpenClash/Tailscale/
AdGuard Home/sing-box (lihat `config/packages-lite.txt`).

## Jaringan default

- **WAN**: modem USB (ModemManager, APN `internet` — sesuaikan dengan
  provider di LuCI) dan modem Hilink/RNDIS/tethering USB (`usb0`, DHCP).
- **LAN**: port RJ45 `eth0` + WiFi AP internal, IP `192.168.1.1`,
  DHCP `192.168.1.100`–`192.168.1.249`.
- Zona waktu `Asia/Jakarta`, hostname `B860H`.

## Struktur repo

- `.github/workflows/build-b860h.yml` — workflow build + release.
- `config/packages.txt` / `config/packages-lite.txt` — daftar paket.
- `scripts/build-rootfs.sh` — unduh ImageBuilder, buat rootfs
  (termasuk mengunduh OpenClash & luci-app-amlogic).
- `files/` — overlay rootfs: konfigurasi awal
  (`etc/uci-defaults/99-b860h`), AP WiFi internal
  (`etc/init.d/b860h-wifi`, `etc/config/b860h-wifi`,
  `etc/modules.d/rtl8189fs`).
- `docs/FLASHING.md` — panduan flash & install ke eMMC.

## Referensi

- [OpenWrt](https://openwrt.org/) — firmware & ImageBuilder resmi.
- [ophub/amlogic-s9xxx-openwrt](https://github.com/ophub/amlogic-s9xxx-openwrt)
  — pemaketan image & kernel untuk Amlogic S9xxx.
- [vernesong/OpenClash](https://github.com/vernesong/OpenClash) — tunnel/proxy.

Fitur di repo ini terinspirasi konsep firmware STB sejenis (AP WiFi internal,
paket tunnel, varian lite); kodenya ditulis sendiri dari dokumentasi dan
paket resmi di atas, bukan menyalin kode proyek lain.

## Varian `ani` (ringan)

Berbasis konfigurasi sebelum peniruan Mutiara-Wrt, dipangkas seringan mungkin, tanpa sing-box/OpenVPN, dengan **Tailscale** (`luci-app-tailscale-community`) untuk manajemen jarak jauh Muse lewat tailnet pribadi Ani. Isi wajib: net monitor (nlbwmon, vnstat2), fungsi MikroTik inti (mwan3, hotspot CoovaChilli, PPPoE, WireGuard, UPnP, DDNS, Wake-on-LAN), tema LuCI **Argon sebagai default** (Bootstrap tetap terpasang, bisa diganti di LuCI), limit bandwidth per IP LAN bawaan (jaminan min 4 Mbps, maks 10 Mbps per IP, total cap 1000 Mbps agar WAN paket 100 Mbps tidak tercekik; SQM/QoS dihapus, flow offloading tidak diaktifkan karena melewati tc dan merusak limit per IP; `files-ani/usr/lib/ip-limit.sh` + init `ip-limit`), dan AP WiFi internal rtl8189es **OFF secara default** (driver/script tetap ada; nyalakan manual `/etc/init.d/b860h-wifi enable && /etc/init.d/b860h-wifi start`, SSID `B860H-WiFi` / `b860h1234`). LuCI dibuka di `http://192.168.0.1` (uhttpd HTTP 80, tanpa redirect paksa ke HTTPS). **AdGuard Home dan OpenClash/xray-core dihapus** (2026-12-21) agar firmware ringan di RAM 1 GB. Whitelist firewall 28 IP + 26 reservasi DHCP statis + `dynamicdhcp=0` ikut dibakukan di firmware (`.116`/`.160` whitelist tanpa reservasi). Driver adaptor USB-to-LAN umum (r8152/RTL8153, ASIX AX88179/AX88772, Pegasus, DM9601, MCS7830, SMSC95xx, CDC-Ether, RNDIS) dimuat sejak boot lewat `files-ani/etc/modules.d/usb-net-ani`.

- Login LuCI/SSH: `root` / `root` di `192.168.0.1` (segera ganti password).
- WAN modem USB: colok modem; pakai interface `wan` (ModemManager, sesuaikan APN di Network > Interfaces > wan) atau `wan_usb` DHCP untuk modem RNDIS/HiLink. Driver QMI/MBIM/RNDIS + usb-modeswitch sudah termasuk.
- WAN ISP PPPoE/DHCP: di LuCI buat/ubah interface dengan proto PPPoE (isi username/password ISP) atau DHCP client pada port ethernet USB (`eth1`), lalu masukkan ke firewall zone `wan`.
- Build: Actions > Build OpenWrt B860H > Run workflow, `variant=ani`, `publish_release=true`.

### Manajemen Muse via Tailscale (varian `ani`)

- Firmware menanam kunci **publik** SSH Muse di
  `/etc/dropbear/authorized_keys` (bisa dihapus Ani kapan saja dari file
  itu). SSH hanya dibuka dari zona firewall `tailscale` (port 22),
  **tidak** dibuka ke WAN/internet.
- Tailscale **tidak** di-login-kan dari firmware dan tidak ada auth key
  yang ditanam. Setelah flash: login LuCI `192.168.0.1` root/root,
  **ganti password root**, buka menu **Tailscale**, login akun Tailscale
  Ani, lalu kabari Muse untuk menyetujui perangkat Muse di tailnet
  yang sama. Setelah itu Muse bisa masuk SSH lewat tailnet untuk
  manajemen (cek/atur OpenClash, QoS, WiFi, WAN, dll.).
- Akses bisa dicabut kapan saja: hapus perangkat Muse/STB dari admin
  Tailscale, atau hapus baris kunci Muse di
  `/etc/dropbear/authorized_keys`.
