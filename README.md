# OpenWrt untuk STB ZTE B860H

Firmware OpenWrt siap build untuk STB **ZTE B860H** (Amlogic **S905X**),
dibangun otomatis lewat GitHub Actions:

1. **ImageBuilder resmi OpenWrt** (target `armsr/armv8`) membuat rootfs
   dengan daftar paket di [`config/packages.txt`](config/packages.txt).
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

## Cara build (GitHub Actions)

1. Buka tab **Actions** repo ini → workflow **Build OpenWrt B860H** →
   **Run workflow**.
2. Pilihan yang tersedia:
   - `openwrt_version` — versi OpenWrt resmi (default `25.12.6`, seri yang masih didukung; `24.10.8` sudah EOL).
   - `kernel` — seri kernel ophub (default `6.12.y`).
   - `board` — `s905x-b860h` (default) atau `s905x2-b860h-v5`.
   - `lan_ip` — IP default LAN (default `192.168.1.1`).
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
3. Sambungkan kabel LAN ke STB, buka `http://192.168.1.1`.
   Login user `root`, password umumnya `password` (bila kosong, langsung
   Enter). **Segera ganti password** di System → Administration.
4. Tes dulu dari microSD. Kalau sudah yakin, install permanen ke eMMC
   lewat menu **System → Amlogic Service → Install OpenWrt**, pilih
   perangkat B860H. Jangan cabut daya selama proses.

## Isi firmware

Paket bawaan (detail & cara mengubah: [`config/packages.txt`](config/packages.txt)):

- LuCI bahasa Indonesia + tema Bootstrap
- `luci-app-amlogic` — install/update ke eMMC dari web UI
- Firewall, SQM (anti bufferbloat), UPnP, DDNS, Wake-on-LAN
- WireGuard (client/server), PPPoE
- TTYD (terminal di browser), statistik & nlbwmon (pantau bandwidth)
- Dukungan USB storage, filesystem ext4/vfat/exFAT, USB-to-LAN
  (RTL8152/ASIX), dan dongle WiFi USB umum (MT7601, RTL8xxx, AR9271)
- Zona waktu Asia/Jakarta, hostname `B860H`

WiFi internal B860H umumnya **tidak terdeteksi** OpenWrt; gunakan kabel
LAN atau dongle WiFi USB. Satu port LAN bawaan + USB-to-LAN bisa jadi
router WAN/LAN terpisah.

## Struktur repo

```
.github/workflows/build-b860h.yml   Workflow build firmware
config/packages.txt                 Daftar paket firmware (edit di sini)
scripts/build-rootfs.sh             Download+verifikasi ImageBuilder, build rootfs
files/etc/uci-defaults/99-b860h     Pengaturan awal (hostname, zona waktu, bahasa)
docs/FLASHING.md                    Panduan flash, backup eMMC, pemulihan
```

## Build lokal (opsional)

Di Ubuntu/Debian:

```bash
sudo apt-get install -y build-essential libncurses-dev zlib1g-dev gawk \
  git gettext libssl-dev xsltproc rsync wget unzip python3 zstd file curl
./scripts/build-rootfs.sh 25.12.6
# rootfs jadi di output/*rootfs.tar.gz
```

Rootfs itu masih harus dipaketkan untuk B860H (kernel + u-boot + DTB)
memakai [ophub/amlogic-s9xxx-openwrt](https://github.com/ophub/amlogic-s9xxx-openwrt):
`sudo ./remake -b s905x-b860h -k 6.12.y` dengan rootfs ditaruh di folder
`openwrt-armsr/`. Cara termudah tetap lewat GitHub Actions di atas.

## Keamanan & lisensi

- ImageBuilder diunduh dari `downloads.openwrt.org` dan **diverifikasi
  checksum SHA256** sebelum diekstrak (lihat `scripts/build-rootfs.sh`).
- Action pemaketan ophub di-pin ke commit
  `57230c295951abe0f0cf93e1c9df08e392f6346a`.
- `luci-app-amlogic` diunduh dari release resmi
  [ophub/luci-app-amlogic](https://github.com/ophub/luci-app-amlogic).
- OpenWrt berlisensi GPL-2.0; proyek ophub juga GPL-2.0. Script dan
  konfigurasi di repo ini bebas dipakai/diubah.
- Flash firmware pihak ketiga berisiko brick dan menghilangkan garansi.
  Backup dulu sistem eMMC asli (lihat panduan) dan tanggung risiko sendiri.

## Referensi

- [ophub/amlogic-s9xxx-openwrt](https://github.com/ophub/amlogic-s9xxx-openwrt) — pemaketan OpenWrt untuk STB Amlogic
- [OpenWrt ImageBuilder](https://openwrt.org/docs/guide-user/additional-software/imagebuilder)
- [Unduhan resmi OpenWrt](https://downloads.openwrt.org/releases/)
