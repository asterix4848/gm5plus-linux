#!/bin/sh
# Telefonda calistir: sudo sh scripts/install.sh
set -e
cd "$(dirname "$0")/.."
apk add -q py3-evdev alsa-utils py3-pillow font-dejavu iw v4l-utils py3-numpy
install -m755 scripts/lowbat.sh scripts/vol-brightness.py scripts/gm5-panel.py \
	scripts/kamera.py scripts/ekran-goruntusu.py /usr/local/bin/
install -m644 systemd/*.service systemd/*.timer /etc/systemd/system/
install -m644 config/no-modem.conf /etc/modprobe.d/
systemctl daemon-reload
systemctl enable --now lowbat.timer vol-brightness.service gm5-panel.service
echo "Kuruldu. Modem ayari icin yeniden baslat."
