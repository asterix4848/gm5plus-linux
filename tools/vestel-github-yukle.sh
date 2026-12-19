#!/bin/bash
# Dell'de calistir: Vestel Venus 5.5 X (VSP355s / S55) calismalarini toplar ve
# https://github.com/asterix4848/vestel-venus-5.5x-linux deposuna yukler.
# Ikili dosyalar (img, bin, mbn, apk), sifreler ve ag ayarlari ALINMAZ.
# Yuklemeden once dosya listesini gosterip onay ister.
set -e
REPO=https://github.com/asterix4848/vestel-venus-5.5x-linux.git
WORK=$HOME/vestel-venus-5.5x-linux
APORTS=${APORTS:-/mnt/ssd/pmbootstrap/cache_git/pmaports}

[ -d "$WORK/.git" ] || git clone -q "$REPO" "$WORK" 2>/dev/null || { mkdir -p "$WORK"; git -C "$WORK" init -q -b main; git -C "$WORK" remote add origin "$REPO"; }
cd "$WORK"
mkdir -p pmaports dts docs scripts lk2nd

echo "== pmaports paketleri (vestel / s55)"
find "$APORTS" -mindepth 2 -maxdepth 3 -type d \( -iname '*vestel*' -o -iname '*-s55' -o -iname '*s55*' \) 2>/dev/null | while read -r d; do
    echo "   $d"; rel=${d#"$APORTS"/}; mkdir -p "pmaports/$rel"; rsync -a --exclude '*.apk' "$d/" "pmaports/$rel/"
done

echo "== aygit agaci ve notlar"
for d in "$HOME/s55-test" "$HOME/vsp355s" "$HOME/vestel"; do
    [ -d "$d" ] || continue
    echo "   $d"
    find "$d" -maxdepth 2 -type f \( -name '*.dts' -o -name '*.dtsi' -o -name '*.patch' -o -name '*.diff' \) -exec cp {} dts/ \;
    find "$d" -maxdepth 2 -type f \( -name '*.md' -o -name '*.txt' \) -exec cp {} docs/ \;
    find "$d" -maxdepth 2 -type f \( -name '*.sh' -o -name '*.py' \) -exec cp {} scripts/ \;
done
find "$HOME" -maxdepth 3 -name 'vsp355s-pmos-port-notes*.md' -exec cp {} docs/ \; 2>/dev/null || true
if [ -d "$HOME/lk2nd/.git" ] && ! git -C "$HOME/lk2nd" diff --quiet; then
    git -C "$HOME/lk2nd" diff > lk2nd/s55-qcdt.patch; echo "   lk2nd degisiklikleri: lk2nd/s55-qcdt.patch"
fi

echo "== telefondaki betikler (vestel 192.168.1.24, erisilebilirse)"
if ssh -o ConnectTimeout=5 -o BatchMode=yes vestel@192.168.1.24 true 2>/dev/null || ssh -o ConnectTimeout=5 -o BatchMode=yes kamil@192.168.1.24 true 2>/dev/null; then
    U=$(ssh -o BatchMode=yes vestel@192.168.1.24 true 2>/dev/null && echo vestel || echo kamil)
    mkdir -p scripts/telefon
    ssh "$U@192.168.1.24" 'cd /usr/local/bin 2>/dev/null && for f in *; do file -b "$f" | grep -qi text && echo "$f"; done' 2>/dev/null | while read -r f; do
        scp -q "$U@192.168.1.24:/usr/local/bin/$f" scripts/telefon/ && echo "   $f"
    done
else
    echo "   telefon erisilemedi, atlandi"
fi

echo "== guvenlik temizligi"
find . -path ./.git -prune -o -type f \( -iname '*.img' -o -iname '*.bin' -o -iname '*.mbn' -o -iname '*.apk' -o -iname '*.elf' \
    -o -iname '*.env' -o -iname '*.key' -o -iname '*.pem' -o -iname '*.nmconnection' -o -iname '*passw*' -o -iname 'AdGuardHome.yaml' \) -print -delete
grep -rIl -iE 'psk=|password *[:=]|passwd *[:=]|token *[:=]' --exclude-dir=.git . 2>/dev/null | while read -r f; do echo "   gizli bilgi olabilir, cikarildi: $f"; rm -f "$f"; done

[ -f README.md ] || cp "$(dirname "$0")/vestel-README.md" README.md 2>/dev/null || true
printf '*.img\n*.bin\n*.mbn\n*.apk\n*.env\n*.key\n' > .gitignore

echo; echo "== Yuklenecek dosyalar:"; git add -A; git status --short; echo
read -r -p "Bunlar herkese acik depoya yuklensin mi? [e/H] " c
[ "$c" = e ] || [ "$c" = E ] || { echo "Iptal edildi, hicbir sey yuklenmedi."; exit 0; }
git -c user.name=asterix4848 -c user.email=asterix4848@users.noreply.github.com commit -qm "Vestel Venus 5.5 X (S55) postmarketOS port calismalari"
git branch -M main
git push -u origin main
echo "Yuklendi: ${REPO%.git}"
