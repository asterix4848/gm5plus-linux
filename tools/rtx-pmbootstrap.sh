#!/bin/bash
# GM 5 Plus cekirdek derleme ortamini Dell'den RTX'li makineye tasir.
# Dell'de calistir:   bash tools/rtx-pmbootstrap.sh kamil@kamil-MS-7B86.local [hedef_klasor]
#   hedef_klasor: RTX makinede calisma alani (varsayilan: ~/pmbootstrap-gm5)
#   Disk alani gerekiyor (~15 GB). Harici SSD'yi kullanmak icin ornek:
#   bash rtx-derleme-kur.sh kamil@192.168.1.XX /media/kamil/SSD1TB/pmbootstrap-gm5
set -e
RTX="${1:-kamil@kamil-MS-7B86.local}"
[ -n "$RTX" ] || { echo "Kullanim: bash $0 kullanici@RTX_IP [hedef_klasor]"; exit 1; }
DEST_WORK="${2:-}"
CFG="$HOME/.config/pmbootstrap_gm5.cfg"
PMB_SRC="$HOME/pmbootstrap"
APORTS_SRC="/mnt/ssd/pmbootstrap/cache_git/pmaports"

[ -f "$CFG" ] && [ -d "$PMB_SRC" ] && [ -d "$APORTS_SRC" ] || { echo "Dell'de pmbootstrap dosyalari bulunamadi"; exit 1; }

echo "== 1) SSH anahtari (bir kez sifre sorar, sonra sormaz)"
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519 -q
ssh-copy-id -i ~/.ssh/id_ed25519.pub "$RTX" >/dev/null 2>&1 || ssh-copy-id "$RTX"

RHOME=$(ssh "$RTX" 'echo $HOME')
[ -n "$DEST_WORK" ] || DEST_WORK="$RHOME/pmbootstrap-gm5"
echo "   RTX ev klasoru: $RHOME   calisma alani: $DEST_WORK"

echo "== 2) RTX makinede gereken paketler (sudo sifresi sorabilir)"
ssh -t "$RTX" 'command -v apt-get >/dev/null && sudo apt-get install -y -q git python3 openssl rsync tmux >/dev/null || true; python3 --version; git --version'

echo "== 3) pmbootstrap ve pmaports kopyalaniyor (yamalarimiz dahil)"
ssh "$RTX" "mkdir -p '$DEST_WORK/cache_git' ~/.config"
rsync -a --delete "$PMB_SRC/" "$RTX:$RHOME/pmbootstrap/"
rsync -a --delete "$APORTS_SRC/" "$RTX:$DEST_WORK/cache_git/pmaports/"

echo "== 4) Ayar dosyasi RTX yollarina gore duzenleniyor"
sed -e "s|^work *=.*|work = $DEST_WORK|" \
    -e "s|^aports *=.*|aports = $DEST_WORK/cache_git/pmaports|" \
    "$CFG" | ssh "$RTX" "cat > ~/.config/pmbootstrap_gm5.cfg"
ssh "$RTX" "grep -E '^(work|aports|device|jobs) *=' ~/.config/pmbootstrap_gm5.cfg"
# tum cekirdekleri kullan
NPROC=$(ssh "$RTX" nproc)
ssh "$RTX" "grep -q '^jobs' ~/.config/pmbootstrap_gm5.cfg && sed -i 's|^jobs *=.*|jobs = $NPROC|' ~/.config/pmbootstrap_gm5.cfg || sed -i '/^\[pmbootstrap\]/a jobs = $NPROC' ~/.config/pmbootstrap_gm5.cfg"

echo "== 5) Kisayol: RTX'te 'pmb5' komutu"
ssh "$RTX" "grep -q 'alias pmb5=' ~/.bashrc || echo \"alias pmb5='~/pmbootstrap/pmbootstrap.py -c ~/.config/pmbootstrap_gm5.cfg'\" >> ~/.bashrc"

echo "== 6) Derleme + telefona kurulum, RTX'te tmux icinde (pencere kapansa da surer)"
PMBR="~/pmbootstrap/pmbootstrap.py -c ~/.config/pmbootstrap_gm5.cfg"
ssh -t "$RTX" "tmux new-session -A -s gm5 \"$PMBR -y build linux-generalmobile-shamrock --force && $PMBR sideload --host 192.168.1.34 --user kamil linux-generalmobile-shamrock; echo; echo '== Bitti. Cikmak icin Enter'; read\""
echo
echo "Pencereyi kapattiysan geri baglanmak icin:  ssh -t $RTX tmux attach -t gm5"
