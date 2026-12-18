# Panduan Flash OpenWrt ke STB ZTE B860H

> ⚠️ Flash firmware pihak ketiga berisiko membuat STB brick dan
> menghilangkan garansi. Ikuti urutan ini: **backup dulu, tes dari
> microSD, baru install ke eMMC**. Risiko ditanggung sendiri.

## 0. Pastikan varian STB

- **B860H v1** (IndiHome lama): SoC Amlogic **S905X** → firmware
  `openwrt_s905x_b860h_*.img.gz`, board `s905x-b860h`.
- **B860H V5**: SoC Amlogic **S905X2** → board `s905x2-b860h-v5`.

Cek label di bawah STB. Firmware varian yang salah umumnya tidak mau
boot dari microSD (aman, tinggal ganti file), tapi jangan install ke
eMMC sebelum yakin variannya benar dan OpenWrt jalan normal dari microSD.

STB yang bootloader-nya masih terkunci penuh mungkin tidak mau boot dari
microSD; STB bekas IndiHome yang sudah unlock/root umumnya bisa.

## 1. Siapkan bahan

- File firmware `.img.gz` dari artifact/Release repo ini
- microSD ≥8 GB class 10 (atau flashdisk) + card reader
- [balenaEtcher](https://etcher.balena.io/) atau [Rufus](https://rufus.ie/)
- Kabel LAN, adaptor daya STB, tusuk gigi/klip kertas
- Laptop/PC untuk membuka web UI

## 2. Tulis firmware ke microSD

1. Buka balenaEtcher → **Flash from file** → pilih file `.img.gz`
   (tidak perlu diekstrak dulu).
2. **Select target** → microSD/flashdisk. ⚠️ Pastikan bukan harddisk
   laptop — semua isi target akan terhapus.
3. **Flash**, tunggu sampai verifikasi selesai, lalu eject.

## 3. Boot dari microSD

1. Colok microSD ke STB, sambungkan kabel LAN dari STB ke laptop
   (atau ke switch/router yang sama).
2. Tusuk dan **tahan tombol reset** (di dalam lubang AV di belakang STB)
   sambil mencolok adaptor daya. Tahan ±5–10 detik, lalu lepas.
3. Tunggu 1–2 menit. Atur IP laptop otomatis (DHCP), lalu buka
   `http://192.168.1.1`.
4. Login user `root`, password umumnya `password`. Bila ditolak, coba
   password kosong (langsung klik Login). **Segera ganti password** di
   **System → Administration**.

Kalau halaman tidak terbuka: cek lampu LED STB, coba port USB lain,
tulis ulang microSD, atau coba file firmware varian satunya.

## 4. Backup sistem eMMC asli (sangat disarankan)

Sebelum install permanen, backup Android asli supaya bisa dikembalikan:

1. Di web UI: **System → TTYD Terminal** (atau SSH `root@192.168.1.1`).
2. Jalankan:

   ```
   openwrt-ddbr
   ```

3. Ikuti petunjuk, pilih `b` (backup). Hasil backup tersimpan di
   microSD/flashdisk — simpan salinannya di tempat aman.

Untuk mengembalikan: boot lagi dari microSD, jalankan `openwrt-ddbr`,
pilih `r` (restore).

## 5. Install permanen ke eMMC

Hanya lakukan bila OpenWrt dari microSD sudah jalan normal
(LAN terdeteksi, web UI stabil):

1. Web UI → **System → Amlogic Service** (di sebagian versi namanya
   **Amlogic Treasure Box**) → **Install OpenWrt**.
2. Pilih perangkat **B860H** sesuai varian, klik **Install OpenWrt**.
3. Tunggu sampai selesai dan STB reboot sendiri. **Jangan cabut daya**
   selama proses (beberapa menit).
4. Matikan STB, cabut microSD, nyalakan lagi. OpenWrt kini boot dari
   eMMC di `http://192.168.1.1`.

## 6. Pengaturan awal yang disarankan

- Ganti password root (System → Administration).
- Atur WAN/LAN: port LAN bawaan default-nya LAN. Untuk router dua port,
  tambah USB-to-LAN lalu atur di **Network → Interfaces**.
- WiFi internal B860H umumnya tidak terdeteksi; pakai dongle WiFi USB
  (MT7601/RTL8xxx/AR9271 didukung firmware ini) lalu aktifkan di
  **Network → Wireless**.
- SQM untuk anti-lemot saat ramai: **Network → SQM QoS**, isi kecepatan
  internet kamu (85–95% dari kecepatan asli).
- Swap bila RAM terasa kurang (mis. untuk Docker): di terminal
  `openwrt-swap 1` (1 GB).

## 7. Update firmware

Build firmware baru dari repo ini, lalu di web UI:
**System → Amlogic Service → Update OpenWrt** → upload file `.img.gz`
baru (upload versi terkompresinya, jangan diekstrak). Pengaturan lama
umumnya dipertahankan, tapi tetap backup config dulu di
**System → Backup / Flash Firmware → Generate archive**.

## 8. Pemulihan bila bermasalah

- **Lupa password / config rusak**: boot dari microSD firmware, atau
  jalankan `firstboot` di terminal untuk reset ke pengaturan awal
  (semua config hilang).
- **Tidak boot setelah install eMMC**: boot ulang dari microSD
  (tombol reset), lalu install ulang atau restore backup `openwrt-ddbr`.
- **Kernel bermasalah setelah update kernel**: perintah
  `openwrt-kernel -s` untuk pemulihan kernel (lihat dokumentasi ophub).

## Referensi

- [ophub/amlogic-s9xxx-openwrt](https://github.com/ophub/amlogic-s9xxx-openwrt)
- [Dokumentasi OpenWrt](https://openwrt.org/docs/start)


## Troubleshooting: tidak bisa booting dari microSD

- **Kernel**: B860H v1 (S905X, RAM 1GB) diketahui gagal booting dengan
  kernel ophub seri baru (mis. 6.12.y); build default repo ini memakai
  kernel **6.1.y**. Pastikan nama file image mengandung `k6.1.`
  (mis. `openwrt_amlogic_s905x-b860h_k6.1.x_*.img.gz`), bukan `k6.12.`.
- **DTB / extlinux.conf**: di partisi BOOT pada microSD, file
  `extlinux/extlinux.conf` harus menunjuk dtb
  `meson-gxl-s905x-b860h.dtb` untuk B860H v1. Workflow build kini
  memverifikasi ini otomatis sebelum rilis diterbitkan.
- **aml_autoscript / u-boot**: partisi BOOT harus berisi
  `aml_autoscript` dan file `u-boot*`. Tanpa itu STB tidak akan
  beralih boot dari microSD meski tombol reset ditahan.
- **Cara memicu boot**: tahan tombol reset di lubang AV **sebelum**
  mencolok adaptor, tahan 5-10 detik setelah daya masuk, lalu lepas.
  Coba juga port USB lain, microSD lain (class 10), dan adaptor daya
  yang sehat; LED merah terus tanpa aktivitas LAN biasanya berarti
  kernel/dtb tidak cocok atau microSD tidak terbaca.
- Jangan install ke eMMC sebelum OpenWrt terbukti jalan normal dari
  microSD dan backup eMMC asli sudah dibuat.
