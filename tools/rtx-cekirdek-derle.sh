#!/bin/bash
# GM 5 Plus (shamrock) icin Linux 7.3.8 - RTX makinesinde derler.
#  - Proje klasoru: ~/projeler/gm5plus-cekirdek  (PROJE=... ile degistirilebilir)
#  - Kaynak: kernel.org 7.3.8 (GitHub aynasi) + depodaki hazir yama
#    (kernel/7.3/gm5plus-msm8952-v7.3.8.patch.xz: msm89x7 shamrock-fixes agaci 7.1.3'ten
#     7.3.8'e tasindi, cakismalar cozuldu, pil/sarj ve on kamera yamalari dahil)
#  - Telefona HICBIR SEY yuklemez; cikti klasorde bekler.
# Kullanim:  bash derle.sh            (ilk sefer: paketleri kurar, derlemeyi arka planda baslatir)
#            tail -f ~/projeler/gm5plus-cekirdek/derleme.log
set -e
PROJE=${PROJE:-$HOME/projeler/gm5plus-cekirdek}
HEDEF=v7.3.8
STABLE=https://github.com/gregkh/linux
YAMALAR=https://github.com/asterix4848/gm5plus-linux
mkdir -p "$PROJE"
LOG="$PROJE/derleme.log"

if [ "$1" != "--derle" ]; then
    echo "== Gerekli paketler (sudo sifresi sorulabilir)"
    sudo apt-get install -y -qq git build-essential bc bison flex libssl-dev libelf-dev \
        gcc-aarch64-linux-gnu python3 cpio kmod rsync dwarves zstd xz-utils
    cp "$0" "$PROJE/derle.sh" 2>/dev/null || true
    [ -f "$PROJE/config-shamrock" ] || { echo "!! $PROJE/config-shamrock yok; once Dell'den kopyala"; exit 1; }
    echo "== Derleme arka planda basliyor. Izlemek icin:"
    echo "   tail -f $LOG"
    nohup bash "$PROJE/derle.sh" --derle > "$LOG" 2>&1 &
    exit 0
fi

ts() { echo "[$(date +%H:%M:%S)] $*"; }
cd "$PROJE"
[ -f config-shamrock ] || { ts "HATA: config-shamrock yok"; exit 1; }

# 1) yamalar deposu
if [ -d gm5plus-linux/.git ]; then git -C gm5plus-linux pull -q; else git clone -q "$YAMALAR" gm5plus-linux; fi
YAMA=gm5plus-linux/kernel/7.3/gm5plus-msm8952-v7.3.8.patch.xz

# 2) temiz 7.3.8 kaynagi
if [ ! -d linux-7.3/.git ]; then
    ts "Linux $HEDEF indiriliyor (~250 MB)"
    git clone -q --depth 1 --branch "$HEDEF" "$STABLE" linux-7.3
fi
cd linux-7.3
git config user.name gm5plus; git config user.email gm5plus@localhost
git reset -q --hard "$HEDEF"; git clean -qfdx
git checkout -q -B gm5plus-7.3.8
ts "yama uygulaniyor"
xz -dc "../$YAMA" | git apply --index --whitespace=nowarn
git commit -qm "GM 5 Plus: MSM8952/shamrock + pil/sarj + on kamera ($HEDEF)"
cd ..

# 3) derleme
mkdir -p build
cp config-shamrock build/.config
M="make -C linux-7.3 O=$PROJE/build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j$(nproc)"
ts "ayarlar: yeni secenekler varsayilanla, clang'e ozel secenekler kapatiliyor"
linux-7.3/scripts/config --file build/.config -d LTO_CLANG -d LTO_CLANG_THIN -d CFI_CLANG -d SHADOW_CALL_STACK -d WERROR
$M olddefconfig >/dev/null
ts "derleniyor ($(nproc) is parcacigi)"
$M Image.gz qcom/msm8952-generalmobile-shamrock.dtb modules
rm -rf cikti; mkdir -p cikti
cp build/arch/arm64/boot/Image.gz cikti/
cp build/arch/arm64/boot/dts/qcom/msm8952-generalmobile-shamrock.dtb cikti/
$M INSTALL_MOD_PATH="$PROJE/cikti/moduller" INSTALL_MOD_STRIP=1 modules_install >/dev/null
cp build/.config cikti/config
SURUM=$(cat build/include/config/kernel.release)
tar -C cikti -czf "gm5plus-cekirdek-$SURUM.tar.gz" .
ts "BITTI: surum $SURUM"
ts "cikti: $PROJE/gm5plus-cekirdek-$SURUM.tar.gz"
ls -la cikti
