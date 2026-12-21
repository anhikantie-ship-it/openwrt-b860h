#!/usr/bin/env bash
# Build rootfs OpenWrt armsr/armv8 untuk STB B860H memakai ImageBuilder resmi.
# Pemakaian: ./scripts/build-rootfs.sh [versi]   (default: 25.12.6)
# Hasil: output/openwrt-*-armsr-armv8-generic-rootfs.tar.gz
set -euo pipefail

VERSION="${1:-25.12.6}"
if [[ ! "${VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Versi tidak valid: ${VERSION} (contoh: 25.12.6)" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

BASE_URL="https://downloads.openwrt.org/releases/${VERSION}/targets/armsr/armv8"
IB_FILE="openwrt-imagebuilder-${VERSION}-armsr-armv8.Linux-x86_64.tar.zst"
IB_DIR="imagebuilder"

echo "==> Mengunduh ImageBuilder OpenWrt ${VERSION}"
curl -fsSL -O "${BASE_URL}/${IB_FILE}"
curl -fsSL -O "${BASE_URL}/sha256sums"

echo "==> Verifikasi checksum SHA256"
grep " \*${IB_FILE}\$" sha256sums | sha256sum -c -

echo "==> Ekstrak ImageBuilder"
rm -rf "${IB_DIR}"
tar --no-same-owner -I zstd -xf "${IB_FILE}"
mv "openwrt-imagebuilder-${VERSION}-armsr-armv8.Linux-x86_64" "${IB_DIR}"
rm -f "${IB_FILE}" sha256sums

echo "==> Atur output hanya rootfs.tar.gz"
cd "${IB_DIR}"; python3 -c "import pathlib; p=pathlib.Path('Makefile'); s=p.read_text(); q=chr(39); old='grep openwrt:abiversion | awk -F= '+q+'{print '+chr(36)*2+'2; exit}'+q; new='tr '+q+' '+q+' '+q+chr(92)+'n'+q+' | grep '+q+'^openwrt:abiversion='+q+' | cut -d= -f2'; print('patch GetABISuffix ImageBuilder:', old in s); p.write_text(s.replace(old,new))"
sed -i \
  -e 's/^CONFIG_TARGET_ROOTFS_CPIOGZ=.*/# CONFIG_TARGET_ROOTFS_CPIOGZ is not set/' \
  -e 's/^CONFIG_TARGET_ROOTFS_EXT4FS=.*/# CONFIG_TARGET_ROOTFS_EXT4FS is not set/' \
  -e 's/^CONFIG_TARGET_ROOTFS_SQUASHFS=.*/# CONFIG_TARGET_ROOTFS_SQUASHFS is not set/' \
  -e 's/^CONFIG_TARGET_IMAGES_GZIP=.*/# CONFIG_TARGET_IMAGES_GZIP is not set/' \
  .config
grep -q '^CONFIG_TARGET_ROOTFS_TARGZ=y' .config || \
  echo 'CONFIG_TARGET_ROOTFS_TARGZ=y' >> .config

echo "==> Unduh luci-app-amlogic (install/update eMMC dari web UI)"
mkdir -p packages
python3 - <<'PYEOF'
import json, os, urllib.request

api = "https://api.github.com/repos/ophub/luci-app-amlogic/releases?per_page=30"
req = urllib.request.Request(api, headers={"User-Agent": "openwrt-b860h-build", **({"Authorization": "Bearer " + os.environ["GITHUB_TOKEN"]} if os.environ.get("GITHUB_TOKEN") else {})})
try:
    releases = json.load(urllib.request.urlopen(req))
except Exception as e:
    # API GitHub rate-limit (build lokal tanpa token): unduh aset
    # rilis -js terakhir yang diketahui langsung dari github.com.
    print(f"    API gagal ({e}), fallback unduhan langsung luci-app-amlogic")
    use_apk = "CONFIG_USE_APK=y" in open(".config").read()
    ext = ".apk" if use_apk else ".ipk"
    name = f"luci-app-amlogic-26.11.2801-r2{ext}"
    urllib.request.urlretrieve(
        f"https://github.com/ophub/luci-app-amlogic/releases/download/26.11.2801-js/{name}",
        f"packages/{name}")
    raise SystemExit(0)

# Ambil release "-js" terbaru (varian JavaScript, untuk LuCI modern)
candidates = [r for r in releases if r["tag_name"].endswith("-js")]
if not candidates:
    raise SystemExit("Release luci-app-amlogic varian -js tidak ditemukan")
release = candidates[0]
print(f"    luci-app-amlogic {release['tag_name']}")

use_apk = "CONFIG_USE_APK=y" in open(".config").read()
ext = ".apk" if use_apk else ".ipk"
assets = [a for a in release["assets"] if a["name"].endswith(ext)]
if not assets:
    raise SystemExit(f"Tidak ada aset {ext} pada release {release['tag_name']}")
for asset in assets:
    print(f"    unduh {asset['name']}")
    urllib.request.urlretrieve(asset["browser_download_url"],
                               f"packages/{asset['name']}")
PYEOF

echo "==> Unduh OpenClash (tunnel/proxy internet)"
python3 - <<'PYEOF'
import json, os, urllib.request

api = "https://api.github.com/repos/vernesong/OpenClash/releases/latest"
req = urllib.request.Request(api, headers={"User-Agent": "openwrt-b860h-build", **({"Authorization": "Bearer " + os.environ["GITHUB_TOKEN"]} if os.environ.get("GITHUB_TOKEN") else {})})
try:
    release = json.load(urllib.request.urlopen(req))
except Exception as e:
    print(f"    API gagal ({e}), fallback unduhan langsung OpenClash")
    use_apk = "CONFIG_USE_APK=y" in open(".config").read()
    ext = ".apk" if use_apk else ".ipk"
    name = f"luci-app-openclash-0.48.002{ext}"
    urllib.request.urlretrieve(
        f"https://github.com/vernesong/OpenClash/releases/download/v0.48.002/{name}",
        f"packages/{name}")
    raise SystemExit(0)
print(f"    OpenClash {release['tag_name']}")

use_apk = "CONFIG_USE_APK=y" in open(".config").read()
ext = ".apk" if use_apk else ".ipk"
assets = [a for a in release["assets"]
          if a["name"].startswith("luci-app-openclash") and a["name"].endswith(ext)]
if not assets:
    raise SystemExit(f"Tidak ada aset OpenClash {ext} pada release {release['tag_name']}")
for asset in assets:
    print(f"    unduh {asset['name']}")
    urllib.request.urlretrieve(asset["browser_download_url"],
                               f"packages/{asset['name']}")
PYEOF

[[ "${PACKAGES_FILE:-}" == *packages-ani*.txt ]] && curl -fL -o packages/luci-theme-argon-3.2.2-r1.apk https://github.com/jerrykuku/luci-theme-argon/releases/download/v3.2.2/luci-theme-argon-3.2.2-r1.apk && curl -fL -o packages/luci-app-argon-config-3.2.2-r1.apk https://github.com/jerrykuku/luci-theme-argon/releases/download/v3.2.2/luci-app-argon-config-3.2.2-r1.apk; true # ImageBuilder versi APK mengharuskan hash di nama file dipisah "~"
for f in packages/*.apk; do
  [[ -e "$f" ]] || continue
  new="$(echo "$f" | sed -E 's/\.([a-f0-9]{7})\.apk$/~\1/')"
  [[ "$f" == "$new" ]] || mv -f "$f" "$new"
done

echo "==> Siapkan overlay files/"
rm -rf files
cp -r "${ROOT}/files" files; chmod +x files/etc/init.d/b860h-wifi files/usr/lib/b860h-wifi-ap.sh files/etc/uci-defaults/* 2>/dev/null || true; mkdir -p files/etc/rc.d; ln -sf ../init.d/b860h-wifi files/etc/rc.d/S99b860h-wifi

if [[ "${PACKAGES_FILE:-}" == *packages-ani*.txt ]]; then
  cp -r "${ROOT}/files-ani/." files/
  chmod +x files/etc/uci-defaults/99-z-ani files/etc/hotplug.d/usb/20-usb-net files/usr/lib/ip-limit.sh files/etc/init.d/ip-limit
  mkdir -p files/etc/rc.d
  ln -sf ../init.d/ip-limit files/etc/rc.d/S99ip-limit
  chmod 600 files/etc/dropbear/authorized_keys
  ln -sf ../init.d/tailscale files/etc/rc.d/S99tailscale
  if [[ "${PACKAGES_FILE:-}" == *packages-ani-hg680.txt ]]; then
    # HG680P: sama seperti ani B860H lengkap, beda WiFi internal ON
    cp -r "${ROOT}/files-ani-hg680/." files/
    # Ani: HG680P tanpa whitelist IP sama sekali.
    rm -f files/etc/nftables.d/20-ip-whitelist-ani.nft
    test ! -e files/etc/nftables.d/20-ip-whitelist-ani.nft
    chmod +x files/etc/uci-defaults/99-zz-hg680
    ln -sf ../init.d/b860h-wifi files/etc/rc.d/S99b860h-wifi
    test -e files/etc/rc.d/S99b860h-wifi
  else
    rm -f files/etc/rc.d/S99b860h-wifi
    test ! -e files/etc/rc.d/S99b860h-wifi
  fi
fi
echo "==> Baca daftar paket ${PACKAGES_FILE:-config/packages.txt}"
PACKAGES="$(grep -vE '^\s*(#|$)' "${ROOT}/${PACKAGES_FILE:-config/packages.txt}" | tr '\n' ' ')"
echo "    ${PACKAGES}"

echo "==> Build image (make image)"
make image PROFILE="" PACKAGES="${PACKAGES}" FILES="files" -j"$(nproc)"

echo "==> Salin rootfs ke output/"
cd "${ROOT}"
mkdir -p output
cp -v "${IB_DIR}"/bin/targets/armsr/armv8/*rootfs.tar.gz output/
ls -lh output/
echo "Selesai. Rootfs siap dipaketkan untuk B860H (lihat README)."
