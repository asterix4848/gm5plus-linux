#!/bin/bash
# GM 5 Plus on kamera (Samsung S5K3L2) cekirdek yamasi.
#  - Yeni surucu: drivers/media/i2c/s5k3l2.c (S5K3M5 surucusu temel alindi,
#    yazmac tablolari telefonun Android kamera kutuphanesinden cikarildi)
#  - DTS: CCI1 uzerinde sensor (0x10), MCLK1 24 MHz, reset gpio40,
#    CSIPHY1'e 4 serit baglanti; 2104x1560 (varsayilan), 4208x3120, 1920x1080
#  - Cekirdek ayari: CONFIG_VIDEO_S5K3L2=m
# Pil yamasi (0001) zaten kurulu olmali.
# Kullanim (Dell'de ya da RTX'te, bu klasorun icinden):  bash kur.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
PMB="${PMB:-$HOME/pmbootstrap/pmbootstrap.py -c $HOME/.config/pmbootstrap_gm5.cfg}"
PKG=linux-generalmobile-shamrock
DIR=${DIR:-/mnt/ssd/pmbootstrap/cache_git/pmaports/device/testing/$PKG}
PATCH=0002-gm5plus-on-kamera-s5k3l2.patch
PHONE=${PHONE:-192.168.1.34}

[ -f "$DIR/APKBUILD" ] || { echo "APKBUILD bulunamadi: $DIR  (DIR=... ile ver)"; exit 1; }
CFG=$(ls "$DIR"/config-*.aarch64 2>/dev/null | head -1)
[ -n "$CFG" ] || { echo "Cekirdek ayar dosyasi (config-*.aarch64) bulunamadi"; exit 1; }

cp "$DIR/APKBUILD" "$DIR/APKBUILD.yedek-kamera"
cp "$CFG" "$CFG.yedek-kamera"
geri_al() {
    echo "!! Hata: APKBUILD ve config eski haline getiriliyor"
    cp "$DIR/APKBUILD.yedek-kamera" "$DIR/APKBUILD"
    cp "$CFG.yedek-kamera" "$CFG"
}
trap geri_al ERR

cp "$HERE/../$PATCH" "$DIR/"

# cekirdek ayari
if grep -q '^CONFIG_VIDEO_S5K3L2=' "$CFG"; then
    sed -i 's/^CONFIG_VIDEO_S5K3L2=.*/CONFIG_VIDEO_S5K3L2=m/' "$CFG"
else
    sed -i '/^# CONFIG_VIDEO_S5K3L2 is not set/d' "$CFG"
    echo 'CONFIG_VIDEO_S5K3L2=m' >> "$CFG"
fi
grep -q '^CONFIG_V4L2_CCI_I2C=' "$CFG" || echo 'CONFIG_V4L2_CCI_I2C=m' >> "$CFG"
echo "== ayar: $(grep -E '^CONFIG_VIDEO_(S5K3L2|IMX258)=' "$CFG" | tr '\n' ' ')"

python3 - "$DIR/APKBUILD" "$PATCH" <<'PY'
import re, sys
p, patch = sys.argv[1], sys.argv[2]
s = open(p).read()
if patch not in s:
    i = s.index('source="')
    j = s.index('\n"', i)
    s = s[:j] + '\n\t' + patch + s[j:]
m = re.search(r'^pkgrel=(\d+)', s, re.M)
s = s[:m.start()] + f'pkgrel={int(m.group(1)) + 1}' + s[m.end():]
open(p, 'w').write(s)
print("APKBUILD guncellendi, yeni", re.search(r'^pkgrel=\d+', s, re.M).group(0))
PY

echo "== sha512 toplamlari"
$PMB checksum $PKG
echo "== cekirdek derleniyor"
$PMB build $PKG --force
trap - ERR
echo "== telefona gonderiliyor ($PHONE)"
$PMB sideload --host "$PHONE" --user kamil $PKG
echo
echo "Bitti. Telefonu yeniden baslat:  ssh -t kamil@$PHONE sudo reboot"
echo "Sonra telefonda:"
echo "  sudo dmesg | grep -i s5k3l2"
echo "  sudo python3 kamera.py /tmp/on.jpg --on"
