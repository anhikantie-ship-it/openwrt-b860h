#!/bin/sh
# AP WiFi internal B860H (chip Realtek 8189FS/ES di bus SDIO).
# Nama modul di kernel ophub adalah 8189fs/8189es (bukan rtl8189fs/es);
# modul itu hanya ada di seri kernel tertentu (mis. 5.15.y), tidak ada
# di kernel ophub 6.1.y/6.12.y sehingga AP tidak akan naik di seri itu.
# Driver vendor ini tidak tampil sebagai radio mac80211 di LuCI,
# jadi hostapd (dari paket wpad) dijalankan langsung dan wlan
# di-bridge ke br-lan agar klien dapat DHCP dari LAN.
# Konfigurasi: /etc/config/b860h-wifi

enabled=$(uci -q get b860h-wifi.ap.enabled)
[ "$enabled" = "0" ] && { logger -t b860h-wifi "AP dimatikan di konfigurasi"; exit 0; }
ssid=$(uci -q get b860h-wifi.ap.ssid); ssid=${ssid:-B860H-WiFi}
key=$(uci -q get b860h-wifi.ap.key); key=${key:-b860h1234}
channel=$(uci -q get b860h-wifi.ap.channel); channel=${channel:-6}
country=$(uci -q get b860h-wifi.ap.country); country=${country:-ID}

# Muat driver internal bila belum termuat (nama ophub dulu, lalu staging).
for mod in 8189fs 8189es rtl8189fs rtl8189es 8188fu 8188eu rtl8188fu rtl8188eu; do
  modprobe "$mod" 2>/dev/null && logger -t b860h-wifi "modul $mod termuat"
done

# Tunggu antarmuka wlan dari driver internal (maks ~5 menit).
iface=""
i=0
while [ $i -lt 150 ]; do
  for dev in /sys/class/net/wlan*; do
    [ -e "$dev" ] || continue
    drv=$(basename "$(readlink "$dev/device/driver" 2>/dev/null)" 2>/dev/null)
    case "$drv" in
      *8189*|*8188*|*rtl8*) iface=$(basename "$dev"); break ;;
    esac
  done
  [ -n "$iface" ] && break
  # Cadangan: wlan0 tanpa phy mac80211 dianggap WiFi internal.
  if [ -e /sys/class/net/wlan0 ] && [ ! -e /sys/class/net/wlan0/phy80211 ]; then
    iface=wlan0; break
  fi
  # SDIO/USB internal kadang muncul lambat: muat ulang driver berkala.
  if [ $((i % 15)) -eq 14 ]; then
    for mod in 8189fs 8189es 8188fu 8188eu; do modprobe "$mod" 2>/dev/null; done
  fi
  i=$((i+1)); sleep 2
done

if [ -z "$iface" ]; then
  logger -t b860h-wifi "antarmuka WiFi internal tidak ditemukan; perangkat SDIO: $(ls /sys/bus/sdio/devices 2>/dev/null | tr '\n' ' ')"
  logger -t b860h-wifi "cek: lsmod | grep 8189; dmesg | grep -i 8189; kernel ini mungkin tidak memuat driver 8189fs/es"
  exit 1
fi

# Tunggu bridge LAN siap agar klien WiFi satu jaringan dengan eth0.
i=0
while [ ! -e /sys/class/net/br-lan ] && [ $i -lt 30 ]; do i=$((i+1)); sleep 2; done

command -v rfkill >/dev/null 2>&1 && rfkill unblock wifi 2>/dev/null
ip link set "$iface" up 2>/dev/null
command -v iw >/dev/null 2>&1 && iw reg set "$country" 2>/dev/null

conf=/tmp/hostapd-b860h.conf
cat > "$conf" <<EOF
interface=$iface
bridge=br-lan
driver=nl80211
ctrl_interface=/var/run/hostapd
ssid=$ssid
country_code=$country
ieee80211d=1
hw_mode=g
channel=$channel
ieee80211n=1
ht_capab=[HT20][SHORT-GI-20]
wmm_enabled=1
auth_algs=1
wpa=2
wpa_passphrase=$key
wpa_key_mgmt=WPA-PSK
rsn_pairwise=CCMP
ignore_broadcast_ssid=0
EOF

if [ ! -x /usr/sbin/hostapd ]; then
  logger -t b860h-wifi "hostapd tidak ditemukan (paket wpad belum terpasang)"
  exit 1
fi

logger -t b860h-wifi "menjalankan AP $ssid di $iface kanal $channel (bridge br-lan)"
exec /usr/sbin/hostapd "$conf"
