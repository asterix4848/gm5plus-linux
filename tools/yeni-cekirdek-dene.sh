#!/bin/bash
# Dell'de calistir: RTX'te derlenen yeni cekirdegi telefonda BIR KEZLIK dener.
# Telefona hicbir sey "flash" edilmez; tekrar baslatinca eski cekirdek (7.1.3) acilir.
#   1) cekirdek paketini RTX'ten alir
#   2) modulleri telefona /lib/modules/<surum> olarak koyar (eskiye dokunmaz)
#   3) telefonun kendi initramfs'i ve acilis satiriyla test boot.img yapar
#   4) telefonu lk2nd fastboot moduna alir ve "fastboot boot" ile acar
set -e
RTX=${RTX:-kamil@kamil-MS-7B86.local}
PHONE=${PHONE:-kamil@192.168.1.34}
IS=$HOME/gm5plus-test; mkdir -p "$IS"; cd "$IS"

command -v fastboot >/dev/null && command -v abootimg >/dev/null || sudo apt-get install -y -qq fastboot abootimg

echo "== 1) cekirdek paketi RTX'ten aliniyor"
TGZ=$(ssh "$RTX" 'ls -t ~/projeler/gm5plus-cekirdek/gm5plus-cekirdek-*.tar.gz | head -1')
scp -q "$RTX:$TGZ" .
rm -rf cikti; mkdir cikti; tar -C cikti -xzf "$(basename "$TGZ")"
SURUM=$(ls cikti/moduller/lib/modules/)
echo "   surum: $SURUM"

echo "== 2) moduller telefona"
tar -C cikti/moduller/lib/modules -czf moduller.tgz "$SURUM"
scp -q moduller.tgz "$PHONE:/tmp/"
ssh -t "$PHONE" "sudo tar -C /lib/modules -xzf /tmp/moduller.tgz && sudo depmod $SURUM && echo '   moduller tamam'"

echo "== 3) test boot.img"
scp -q "$PHONE:/boot/initramfs" initramfs
CMDLINE=$(ssh "$PHONE" "grep -m1 -i append /boot/extlinux/extlinux.conf" | sed 's/^[[:space:]]*[Aa][Pp][Pp][Ee][Nn][Dd][[:space:]]*//')
echo "   acilis satiri: $CMDLINE"
cat cikti/Image.gz cikti/msm8952-generalmobile-shamrock.dtb > Image.gz-dtb
# Ubuntu/Mint'teki mkbootimg paketi bozuk (gki modulu eksik); abootimg kullaniliyor
rm -f "test-$SURUM.img"
abootimg --create "test-$SURUM.img" -k Image.gz-dtb -r initramfs \
    -c "pagesize=0x800" -c "kerneladdr=0x80008000" -c "ramdiskaddr=0x81000000" \
    -c "secondaddr=0x80f00000" -c "tagsaddr=0x80000100" -c "name=gm5plus-7.3" \
    -c "cmdline=$CMDLINE"
ls -la "test-$SURUM.img"

echo
echo "== 4) Telefon lk2nd fastboot moduna aliniyor. USB kablosu Dell'e TAKILI olmali."
read -r -p "   Hazirsan Enter: " _
ssh -t "$PHONE" "sudo reboot bootloader" || true
echo "   fastboot bekleniyor (30 sn)..."
for i in $(seq 30); do fastboot devices | grep -q . && break; sleep 1; done
fastboot devices | grep -q . || { echo "!! fastboot cihazi gorulmedi (kablo/soket?). Telefonu guc tusuyla yeniden baslat; eski cekirdek acilir."; exit 1; }
fastboot boot "test-$SURUM.img"
echo
echo "Telefon yeni cekirdekle aciliyor. 1-2 dk sonra:"
echo "  ssh $PHONE 'uname -r; uptime'"
echo "Sorun olursa guc tusuna uzun bas: eski cekirdek (7.1.3) acilir."
