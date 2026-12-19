#!/bin/sh
# Pil 3 dakika ust uste 3.40 V altinda kalirsa telefonu duzgunce kapatir.
# Anlik yuk dususlerinde (video vb.) yanlislikla kapatmaz.
V=$(cat /sys/class/power_supply/qcom-battery/voltage_now)
F=/run/lowbat.count
if [ "$V" -lt 3400000 ]; then
  N=$(( $(cat $F 2>/dev/null || echo 0) + 1 )); echo $N > $F
  logger "lowbat: $V uV, dusuk sayac=$N/3"
  [ $N -ge 3 ] && { logger "lowbat: kapatiliyor"; poweroff; }
else
  rm -f $F
fi
