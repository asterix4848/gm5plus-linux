#!/bin/bash
# GM 5 Plus: 5000 mAh pil + yipranmis USB portu icin cekirdek yamasi.
#  - Pil: Xiaomi BN62 (5900 mAh, 4.45 V sinirli HV hucre); dolum 4.4 V kalir
#  - Pil kapasitesi 3100 -> 5900 mAh, pil sarj akimi en fazla 2 A
#  - Port tanimlanamazsa ya da yanlislikla SDP gorunurse 100 mA yerine AICL ile 1 A.e kadar sarj
#  - Pil yuzdesi gerilimden hesaplanir (TP4056 ile disaridan sarjda da dogru)
# Kullanim (Dell'de, bu klasorun icinden):  bash kur.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
PMB="$HOME/pmbootstrap/pmbootstrap.py -c $HOME/.config/pmbootstrap_gm5.cfg"
PKG=linux-generalmobile-shamrock
DIR=/mnt/ssd/pmbootstrap/cache_git/pmaports/device/testing/$PKG
PATCH=0001-gm5plus-5000mah-pil-ve-sarj.patch
PHONE=${PHONE:-192.168.1.34}

[ -f "$DIR/APKBUILD" ] || { echo "APKBUILD bulunamadi: $DIR"; exit 1; }
cp "$HERE/../$PATCH" "$DIR/"
cp "$DIR/APKBUILD" "$DIR/APKBUILD.yedek"

python3 - "$DIR/APKBUILD" "$PATCH" <<'PY'
import re, sys
p, patch = sys.argv[1], sys.argv[2]
s = open(p).read()
if patch not in s:
    i = s.index('source="')
    j = s.index('\n"', i)            # source blogunun kapanan tirnagi
    s = s[:j] + '\n\t' + patch + s[j:]
m = re.search(r'^pkgrel=(\d+)', s, re.M)
s = s[:m.start()] + f'pkgrel={int(m.group(1)) + 1}' + s[m.end():]
open(p, 'w').write(s)
print("APKBUILD guncellendi, yeni", re.search(r'^pkgrel=\d+', s, re.M).group(0))
PY

echo "== sha512 toplamlari"
$PMB checksum $PKG
echo "== cekirdek derleniyor (Dell'de 30-60 dk surebilir)"
$PMB build $PKG --force
echo "== telefona gonderiliyor ($PHONE)"
$PMB sideload --host "$PHONE" --user kamil $PKG
echo
echo "Bitti. Telefonu yeniden baslat:  ssh -t kamil@$PHONE sudo reboot"
echo "Eski APKBUILD yedegi: $DIR/APKBUILD.yedek"
