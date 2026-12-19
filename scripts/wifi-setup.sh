#!/bin/sh
# Kullanim: sudo sh wifi-setup.sh "AG_ADI"
# Sabit MAC, guc tasarrufu kapali, 2.4 GHz bant kilidi, otomatik baglanti.
C="$1"; [ -z "$C" ] && { echo "Kullanim: $0 \"AG_ADI\""; exit 1; }
nmcli connection modify "$C" \
  802-11-wireless.cloned-mac-address 02:00:fa:35:e0:ca \
  802-11-wireless.mac-address-randomization never \
  802-11-wireless.powersave 2 \
  802-11-wireless.band bg \
  connection.autoconnect yes
nmcli connection up "$C"
