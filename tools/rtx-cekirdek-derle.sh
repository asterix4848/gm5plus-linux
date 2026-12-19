#!/bin/bash
# GM 5 Plus (shamrock) icin yeni cekirdek denemesi - RTX makinesinde calisir.
#  - Proje klasoru: ~/projeler/gm5plus-cekirdek  (PROJE=... ile degistirilebilir)
#  - msm89x7/7.1.3 agacindaki tum MSM8952/shamrock degisikliklerini alir,
#    yeni surume (varsayilan v7.3.8, LTS adayi) tasir, bizim yamalari ekler, derler.
#  - Telefona HICBIR SEY yuklemez; cikti klasorde bekler.
# Kullanim:  bash derle.sh            (ilk sefer: paketleri kurar, derlemeyi arka planda baslatir)
#            HEDEF=v7.4 bash derle.sh (baska surum)
#            tail -f ~/projeler/gm5plus-cekirdek/derleme.log
set -e
PROJE=${PROJE:-$HOME/projeler/gm5plus-cekirdek}
HEDEF=${HEDEF:-v7.3.8}
TABAN=v7.1.3
FORK=https://github.com/bukkitcraft/linux
FORK_DAL=msm89x7/7.1.3
STABLE=https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git
YAMALAR=https://github.com/asterix4848/gm5plus-linux
mkdir -p "$PROJE"
LOG="$PROJE/derleme.log"

if [ "$1" != "--derle" ]; then
    echo "== Gerekli paketler (sudo sifresi sorulabilir)"
    sudo apt-get update -qq
    sudo apt-get install -y -qq git build-essential bc bison flex libssl-dev libelf-dev \
        gcc-aarch64-linux-gnu python3 cpio kmod rsync dwarves zstd pahole 2>/dev/null ||
    sudo apt-get install -y -qq git build-essential bc bison flex libssl-dev libelf-dev \
        gcc-aarch64-linux-gnu python3 cpio kmod rsync dwarves zstd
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

# 1) kaynaklar (sig: sadece gereken uc agac)
if [ ! -d kaynak/.git ]; then
    git init -q kaynak
    git -C kaynak remote add stable "$STABLE"
    git -C kaynak remote add gm5 "$FORK"
fi
cd kaynak
git config user.name gm5plus; git config user.email gm5plus@localhost
ts "indiriliyor: $TABAN, $HEDEF (kernel.org) ve $FORK_DAL (shamrock agaci) - birkac dakika"
git fetch -q --depth=1 stable "refs/tags/$TABAN:refs/tags/$TABAN"
git fetch -q --depth=1 stable "refs/tags/$HEDEF:refs/tags/$HEDEF"
git fetch -q --depth=1 gm5 "refs/heads/$FORK_DAL:refs/remotes/gm5/$FORK_DAL"

# 2) shamrock agacinin farki - sadece MSM8952/shamrock icin gerekenler
#    (diger cihazlarin dts dosyalari ve 32 bit arm haric; yeniden adlandirma algilama kapali)
DTSQ=arch/arm64/boot/dts/qcom
git diff --no-renames --binary "$TABAN" "gm5/$FORK_DAL" -- . \
    ':(exclude)arch/arm' ':(exclude)arch/arm64/boot/dts' ':(exclude)Documentation' \
    ':(exclude)MAINTAINERS' > ../msm89x7-degisiklikleri.diff
git diff --no-renames --binary "$TABAN" "gm5/$FORK_DAL" -- \
    "$DTSQ/msm8952*" "$DTSQ/*shamrock*" "$DTSQ/pm8950*" "$DTSQ/pmi8950*" \
    >> ../msm89x7-degisiklikleri.diff
N=$(grep -c '^diff --git' ../msm89x7-degisiklikleri.diff || true)
ts "msm89x7 farki (filtreli): $N dosya"

# 3) yeni surume uygula
DAL=gm5plus-${HEDEF#v}
git reset -q --hard; git clean -qfdx
git checkout -q -B "$DAL" "$HEDEF"
ts "$HEDEF uzerine uygulaniyor"
if ! git apply --3way --index ../msm89x7-degisiklikleri.diff 2> ../uygulama.log; then
    if git diff --name-only --diff-filter=U | grep -q .; then
        git diff --name-only --diff-filter=U > ../cakismalar.txt
        ts "CAKISMA: $(wc -l < ../cakismalar.txt) dosya (icinde <<<<<<< isaretleri var)"
    else
        # 3 yollu birlestirme hic baslamadiysa: uyanlari uygula, uymayanlari .rej olarak birak
        git reset -q --hard; git clean -qfdx
        git apply --reject --index ../msm89x7-degisiklikleri.diff 2> ../uygulama.log || true
        find . -name '*.rej' -not -path './.git/*' | sed 's#^\./##; s#\.rej$##' > ../cakismalar.txt
        ts "UYMAYAN: $(wc -l < ../cakismalar.txt) dosya (*.rej)"
    fi
    if [ -s ../cakismalar.txt ]; then
        cat ../cakismalar.txt
        ts "Durdu. Claude'a gonder:  cat $PROJE/cakismalar.txt; grep -E '^error' $PROJE/uygulama.log | head -30"
        exit 2
    fi
fi
# shamrock dtb'sini Makefile'a ekle (diger cihazlarinkini almadik)
grep -q msm8952-generalmobile-shamrock.dtb "$DTSQ/Makefile" ||
    echo 'dtb-$(CONFIG_ARCH_QCOM)	+= msm8952-generalmobile-shamrock.dtb' >> "$DTSQ/Makefile"
git add -A
git commit -qm "msm89x7 (MSM8952/shamrock) degisiklikleri $TABAN -> $HEDEF"

# 4) bizim yamalar
[ -d ../gm5plus-linux ] && git -C ../gm5plus-linux pull -q || git clone -q "$YAMALAR" ../gm5plus-linux
for p in ../gm5plus-linux/kernel/*.patch; do
    ts "yama: $(basename "$p")"
    git apply --index "$p" 2>/dev/null || git apply --3way --index "$p" ||
        { ts "HATA: $(basename "$p") uygulanamadi"; exit 3; }
    git commit -qm "$(basename "$p")"
done

# 5) derleme
cd ..
mkdir -p build
cp config-shamrock build/.config
# Ubuntu 22.04'teki clang 14 yeni cekirdek icin eski (en az 15 gerekir); GCC capraz derleyici kullaniliyor
M="make -C kaynak O=$PROJE/build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j$(nproc)"
ts "ayarlar ($HEDEF yeni secenekleri varsayilanla)"
$M olddefconfig >/dev/null
ts "derleniyor ($(nproc) cekirdek)"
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
