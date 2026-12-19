#!/bin/bash
# Dell'de calistir: GM 5 Plus cekirdek paketini 7.3.8'e gecirir ve telefona kurar.
#  - Eski 7.1.3 paket tarifi ~/gm5plus-yedek/ altina yedeklenir
#  - Geri donus:  bash tools/cekirdek-7.3-kalici.sh --geri
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
PMB="${PMB:-$HOME/pmbootstrap/pmbootstrap.py -c $HOME/.config/pmbootstrap_gm5.cfg}"
PKG=linux-generalmobile-shamrock
DIR=${DIR:-/mnt/ssd/pmbootstrap/cache_git/pmaports/device/testing/$PKG}
RTX=${RTX:-kamil@kamil-MS-7B86.local}
PHONE=${PHONE:-192.168.1.34}
YEDEK=$HOME/gm5plus-yedek/$PKG-7.1.3
YAMA=gm5plus-msm8952-v7.3.8.patch
CFG=config-generalmobile-shamrock.aarch64

if [ "$1" = "--geri" ]; then
    [ -f "$YEDEK/APKBUILD" ] || { echo "Yedek yok: $YEDEK"; exit 1; }
    echo "== 7.1.3 tarifi geri yukleniyor"
    rm -f "$DIR/$YAMA"
    cp -a "$YEDEK/." "$DIR/"
    sed -i 's/^pkgrel=\([0-9]*\)/echo "pkgrel=$((\1+20))"/e' "$DIR/APKBUILD"   # 7.3.8'den eski oldugu icin apk'ya zorla kurulacak
    $PMB checksum $PKG && $PMB build $PKG --force
    $PMB sideload --host "$PHONE" --user kamil $PKG
    echo "Not: surum numarasi geri gittigi icin telefonda gerekirse: sudo apk add --upgrade --available $PKG"
    exit 0
fi

[ -f "$DIR/APKBUILD" ] || { echo "APKBUILD bulunamadi: $DIR"; exit 1; }
if [ ! -f "$YEDEK/APKBUILD" ]; then
    mkdir -p "$YEDEK" && cp -a "$DIR/." "$YEDEK/"
    echo "== 7.1.3 tarifi yedeklendi: $YEDEK"
fi

echo "== 7.3.8 yamasi ve ayarlari"
xz -dc "$HERE/kernel/7.3/$YAMA.xz" > "$DIR/$YAMA"
scp -q "$RTX:projeler/gm5plus-cekirdek/cikti/config" "$DIR/$CFG"
grep -E '^CONFIG_(VIDEO_S5K3L2|CHARGER_QCOM_SMBCHG|BATTERY_PMI8994_FG|REGULATOR_QCOM_LABIBB)=' "$DIR/$CFG"

python3 - "$DIR/APKBUILD" "$YAMA" <<'PY'
import re, sys
p, yama = sys.argv[1], sys.argv[2]
s = open(p).read()
s = re.sub(r'^pkgver=.*$', 'pkgver=7.3.8', s, flags=re.M)
s = re.sub(r'^pkgrel=.*$', 'pkgrel=0', s, flags=re.M)
s = re.sub(r'^pkgdesc=.*$', 'pkgdesc="Linux 7.3.8 + msm89x7 shamrock-fixes for General Mobile GM 5 Plus"', s, flags=re.M)
s = re.sub(r'^url=.*$', 'url="https://github.com/asterix4848/gm5plus-linux"', s, flags=re.M)
s = re.sub(r'^_commit=.*\n', '', s, flags=re.M)
s = re.sub(r'source="[^"]*"', 'source="\n\thttps://cdn.kernel.org/pub/linux/kernel/v7.x/linux-$pkgver.tar.xz\n\t$_config\n\t' + yama + '\n"', s, count=1)
s = re.sub(r'^builddir=.*$', 'builddir="$srcdir/linux-$pkgver"', s, flags=re.M)
if 'olddefconfig' not in s:
    s = s.replace('\tcp "$srcdir/config-$_flavor.$arch" .config\n',
                  '\tcp "$srcdir/config-$_flavor.$arch" .config\n\tmake ARCH="$_carch" LLVM=1 olddefconfig\n')
s = re.sub(r'\nsha512sums="[^"]*"\n?', '\n', s)
open(p, 'w').write(s)
PY
echo "== yeni tarif:"; grep -E '^(pkgver|pkgrel|builddir)=|cdn.kernel|olddefconfig|\.patch' "$DIR/APKBUILD"

echo "== telefondaki gecici 7.3.8 modulleri siliniyor (paketle cakismasin)"
ssh -t "kamil@$PHONE" "sudo rm -rf /lib/modules/7.3.8-msm89x7+" || true

echo "== sha512 toplamlari (7.3.8 kaynagi ~150 MB indirilir)"
$PMB checksum $PKG
echo "== derleniyor (Dell'de ~30-60 dk)"
$PMB build $PKG --force
echo "== telefona kuruluyor"
$PMB sideload --host "$PHONE" --user kamil $PKG
echo
echo "Bitti. Yeniden baslat:  ssh -t kamil@$PHONE sudo reboot"
echo "Sonra kontrol:          ssh kamil@$PHONE uname -r     (7.3.8-msm89x7 beklenir)"
echo "Geri donmek icin:       bash tools/cekirdek-7.3-kalici.sh --geri"
