#!/bin/sh
# AP WiFi internal B860H (chip rtl8189es, driver kernel rtl8189fs/es).
# Driver staging ini tidak tampil sebagai radio mac80211 di LuCI,
# jadi hostapd dijalankan langsung dan wlan di-bridge ke br-lan.
# Konfigurasi: /etc/config/b860h-wifi

enabled=$(uci -q get b860h-wifi.ap.enabled)
[ "$enabled" = "0" ] && { logger -t b860h-wifi "AP dimatikan di konfigurasi"; exit 0; }
ssid=$(uci -q get b860h-wifi.ap.ssid); ssid=${ssid:-B860H-WiFi}
key=$(uci -q get b860h-wifi.ap.key); key=${key:-b860h1234}
channel=$(uci -q get b860h-wifi.ap.channel); channel=${channel:-6}
country=$(uci -q get b860h-wifi.ap.country); country=${country:-ID}

# Muat driver internal bila belum termuat.
modprobe rtl8189fs 2>/dev/null
modprobe rtl8189es 2>/dev/null

# Tunggu antarmuka wlan dari driver internal (maks ~60 detik).
iface=""
i=0
while [ $i -lt 30 ]; do
  for dev in /sys/class/net/wlan*; do
    [ -e "$dev" ] || continue
    drv=$(basename "$(readlink "$dev/device/driver" 2>/dev/null)" 2>/dev/null)
    case "$drv" in
      *8189*|*rtl8*) iface=$(basename "$dev"); break ;;
    esac
  done
  [ -n "$iface" ] && break
  # Cadangan: wlan0 tanpa phy mac80211 dianggap WiFi internal.
  if [ -e /sys/class/net/wlan0 ] && [ ! -e /sys/class/net/wlan0/phy80211 ]; then
    iface=wlan0; break
  fi
  i=$((i+1)); sleep 2
done
if [ -z "$iface" ]; then
  logger -t b860h-wifi "antarmuka WiFi internal tidak ditemukan"
  exit 1
fi

# Tunggu bridge LAN siap.
i=0
while [ ! -e /sys/class/net/br-lan ] && [ $i -lt 30 ]; do i=$((i+1)); sleep 2; done

conf=/tmp/hostapd-b860h.conf
cat > "$conf" <<EOF
interface=$iface
bridge=br-lan
driver=nl80211
ssid=$ssid
country_code=$country
hw_mode=g
channel=$channel
ieee80211n=1
wmm_enabled=1
auth_algs=1
wpa=2
wpa_passphrase=$key
wpa_key_mgmt=WPA-PSK
rsn_pairwise=CCMP
ignore_broadcast_ssid=0
EOF

ip link set "$iface" up 2>/dev/null
logger -t b860h-wifi "menjalankan AP $ssid di $iface (channel $channel)"
exec /usr/sbin/hostapd "$conf"
