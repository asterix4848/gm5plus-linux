#!/bin/bash
# GM 5 Plus donanim testi (telefonda calistir):  sudo bash donanim-test.sh
# Hicbir ayari kalici degistirmez. Sonunda bir ozet tablo yazar.
[ "$(id -u)" = 0 ] || { echo "sudo ile calistir"; exit 1; }
SONUC=()
ok()   { SONUC+=("✅ $1|$2"); echo "  ✅ $1: $2"; }
uyar() { SONUC+=("⚠️  $1|$2"); echo "  ⚠️  $1: $2"; }
yok()  { SONUC+=("❌ $1|$2"); echo "  ❌ $1: $2"; }
bolum() { echo; echo "== $1"; }
rd() { cat "$1" 2>/dev/null; }

bolum "Cekirdek"
ok "Cekirdek" "$(uname -r), acik $(uptime -p | sed 's/up //')"

bolum "Islemci"
n=$(nproc); fq=""
for p in /sys/devices/system/cpu/cpufreq/policy*; do fq="$fq $(( $(rd $p/cpuinfo_max_freq) / 1000 ))MHz"; done
[ "$n" = 8 ] && ok "Islemci" "$n cekirdek, en yuksek:$fq, $(rd /sys/devices/system/cpu/cpufreq/policy0/scaling_governor)" || uyar "Islemci" "$n cekirdek gorunuyor (8 bekleniyor)"
t0=$(date +%s.%N); timeout 20 sh -c 'i=0; while [ $i -lt 300000 ]; do i=$((i+1)); done' ; t1=$(date +%s.%N)
ok "Tek cekirdek hiz" "300k dongu $(echo "$t1 - $t0" | bc 2>/dev/null || echo ?) sn"

bolum "Sicaklik"
max=0; for z in /sys/class/thermal/thermal_zone*/temp; do v=$(rd $z); [ -n "$v" ] && [ "$v" -gt "$max" ] && max=$v; done
[ $max -gt 0 ] && { c=$((max/1000)); [ $c -lt 70 ] && ok "Sicaklik" "en sicak bolge $c °C" || uyar "Sicaklik" "en sicak bolge $c °C"; } || yok "Sicaklik" "okunamadi"

bolum "Bellek ve depolama"
ok "RAM" "$(free -m | awk '/Mem/{print $2" MB toplam, "$7" MB bos"}')"
df -h / | awk 'NR==2{print "  disk: "$2" toplam, "$4" bos"}'
w=$(dd if=/dev/zero of=/var/tmp/hiz.test bs=1M count=200 oflag=direct 2>&1 | grep -oE '[0-9.,]+ [MG]B/s' | tail -1)
sync; echo 3 > /proc/sys/vm/drop_caches
r=$(dd if=/var/tmp/hiz.test of=/dev/null bs=1M 2>&1 | grep -oE '[0-9.,]+ [MG]B/s' | tail -1); rm -f /var/tmp/hiz.test
ok "eMMC" "yazma $w, okuma $r"
ls /dev/mmcblk1 >/dev/null 2>&1 && ok "microSD" "kart takili ($(lsblk -dno SIZE /dev/mmcblk1))" || uyar "microSD" "kart yok ya da gorulmuyor"

bolum "Ekran ve isik"
[ -e /dev/fb0 ] && ok "Ekran" "$(rd /sys/class/graphics/fb0/virtual_size | tr , x) framebuffer" || yok "Ekran" "fb0 yok"
for b in /sys/class/backlight/*; do
  [ -d "$b" ] || continue; eski=$(rd $b/brightness); mx=$(rd $b/max_brightness)
  echo $((mx/4)) > $b/brightness; sleep 0.4; echo $mx > $b/brightness; sleep 0.4; echo $eski > $b/brightness
  ok "Arka isik $(basename $b)" "0..$mx, kisildi/acildi (ekrana bak)"
done

bolum "Dokunmatik ve tuslar"
ev=$(grep -l -iE 'goodix' /sys/class/input/event*/device/name 2>/dev/null | head -1)
[ -n "$ev" ] && ok "Dokunmatik" "$(rd $ev) ($(basename $(dirname $(dirname $ev))))" || yok "Dokunmatik" "Goodix bulunamadi"
for k in gpio-keys pm8941_pwrkey pm8941_resin; do grep -qs "$k" /sys/class/input/event*/device/name && ok "Tus: $k" "kayitli" || uyar "Tus: $k" "bulunamadi"; done

bolum "Pil ve sarj"
B=/sys/class/power_supply
ok "Pil" "%$(rd $B/qcom-battery/capacity), $(echo "scale=2;$(rd $B/qcom-battery/voltage_now)/1000000" | bc 2>/dev/null)V, $(( $(rd $B/qcom-battery/current_now)/1000 )) mA, $(( $(rd $B/qcom-battery/temp)/10 ))°C, $(rd $B/qcom-battery/health)"
[ "$(rd $B/qcom-smbchg-usb/online)" = 1 ] && ok "Sarj" "kablo takili, sinir $(( $(rd $B/qcom-smbchg-usb/input_current_limit)/1000 )) mA" || uyar "Sarj" "kablo algilanmiyor"

bolum "Wi-Fi ve ag"
if iw dev wlan0 link 2>/dev/null | grep -q Connected; then
  ok "Wi-Fi" "$(iw dev wlan0 link | awk -F': ' '/SSID/{s=$2} /signal/{g=$2} /tx bitrate/{t=$2} END{print s", sinyal "g", hiz "t}')"
else yok "Wi-Fi" "bagli degil"; fi
ping -c3 -W2 1.1.1.1 >/dev/null 2>&1 && ok "Internet" "$(ping -c5 -q 1.1.1.1 | awk -F/ '/rtt/{print "ortalama gecikme "$5" ms"}')" || yok "Internet" "ping yok"
command -v bluetoothctl >/dev/null && { bluetoothctl list 2>/dev/null | grep -q Controller && ok "Bluetooth" "denetleyici var" || uyar "Bluetooth" "denetleyici gorulmedi"; } || uyar "Bluetooth" "bluetoothctl kurulu degil"

bolum "Kameralar"
media-ctl -d /dev/media0 -p 2>/dev/null | grep -qi imx258 && ok "Arka kamera" "IMX258 kayitli" || yok "Arka kamera" "IMX258 yok"
media-ctl -d /dev/media0 -p 2>/dev/null | grep -qi s5k3l2 && ok "On kamera" "S5K3L2 kayitli" || yok "On kamera" "S5K3L2 yok"
ls /sys/class/leds | grep -q flash && ok "Flas" "$(ls /sys/class/leds | grep flash | tr '\n' ' ')" || uyar "Flas" "LED yok"

bolum "LED ve titresim"
leds=$(ls /sys/class/leds 2>/dev/null | grep -vE 'mmc|flash|torch|kbd' | tr '\n' ' ')
[ -n "$leds" ] && ok "LED" "$leds" || uyar "LED" "bildirim LED'i yok"
for l in red:status green:status blue:status; do [ -e /sys/class/leds/$l ] && { echo 255 > /sys/class/leds/$l/brightness; sleep 0.3; echo 0 > /sys/class/leds/$l/brightness; }; done
grep -qsi -E 'vibra|haptic' /sys/class/input/event*/device/name && ok "Titresim" "cihaz kayitli" || uyar "Titresim" "bulunamadi"

bolum "Ses"
aplay -l 2>/dev/null | grep -q card && ok "Ses karti" "$(aplay -l | awk -F'[][]' '/^card/{print $2; exit}')" || yok "Ses karti" "yok"

bolum "Sensorler"
s=""; for d in /sys/bus/iio/devices/iio:device*; do [ -d "$d" ] && s="$s $(rd $d/name)"; done
[ -n "$s" ] && ok "Sensorler (IIO)" "$s" || uyar "Sensorler" "IIO aygiti yok"

bolum "Modem ve uzak islemciler"
for r in /sys/class/remoteproc/remoteproc*; do ok "remoteproc $(rd $r/name)" "$(rd $r/state)"; done
lsmod | grep -q '^ipa' && uyar "Modem" "ipa yuklu (cokme yapabilir)" || ok "Modem" "ipa engelli (beklenen)"

bolum "Hata veren servisler"
f=$(systemctl --failed --no-legend | wc -l); [ "$f" = 0 ] && ok "Servisler" "hata yok" || uyar "Servisler" "$f servis hatali: $(systemctl --failed --no-legend | awk '{print $2}' | tr '\n' ' ')"

echo; echo "================ OZET ================"
printf '%s\n' "${SONUC[@]}" | column -t -s '|'
