#!/bin/bash
# Dell'de calistir: telefondan ekran goruntusu alir, depoyu GitHub'a yukler.
#   bash yukle.sh
# Depo adresi farkliysa:  REPO=https://github.com/KULLANICI/DEPO.git bash yukle.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO=${REPO:-https://github.com/asterix4848/gm5plus-linux.git}
PHONE=${PHONE:-192.168.1.34}
WORK=${WORK:-$HOME/gm5plus-linux-git}
SHOTS="$HERE/docs/ekran"
mkdir -p "$SHOTS"

# 1) Telefon ekran goruntusu
if ping -c1 -W2 "$PHONE" >/dev/null 2>&1; then
    scp -q "$HERE/scripts/ekran-goruntusu.py" "kamil@$PHONE:/tmp/" || true
    for ad in panel; do
        read -r -p "== Telefonda ekrana bir kez dokun (isik acilsin), sonra Enter: " _
        sleep 4
        ssh -t "kamil@$PHONE" "sudo python3 /tmp/ekran-goruntusu.py /tmp/$ad.png" &&
            scp -q "kamil@$PHONE:/tmp/$ad.png" "$SHOTS/telefon-$ad.png" &&
            echo "   alindi: docs/ekran/telefon-$ad.png"
    done
else
    echo "== Telefon ($PHONE) yanit vermiyor, ekran goruntusu atlandi"
fi

# 2) Arka kamera ornek fotografi (istersen)
FOTO="$HOME/İndirilenler/gm5-ikinci-foto.jpg"
if [ -f "$FOTO" ]; then
    read -r -p "== Arka kamera fotografi ($FOTO) depoya eklensin mi? [e/H] " c
    [ "$c" = e ] || [ "$c" = E ] && cp "$FOTO" "$SHOTS/arka-kamera-ornek.jpg"
fi
if ls "$SHOTS"/telefon-*.png >/dev/null 2>&1 && ! grep -q "telefon-panel.png" "$HERE/README.md"; then
    sed -i 's#^Telefondan alınan görüntüler \[`docs/ekran/`\](docs/ekran/) klasöründe.#&\n\n<img src="docs/ekran/telefon-panel.png" width="300" alt="Telefonda panel">#' "$HERE/README.md"
fi
if [ -f "$SHOTS/arka-kamera-ornek.jpg" ] && ! grep -q "arka-kamera-ornek" "$HERE/README.md"; then
    sed -i 's#^Telefondan alınan görüntüler \[`docs/ekran/`\](docs/ekran/) klasöründe.#&\n\n<img src="docs/ekran/arka-kamera-ornek.jpg" width="300" alt="Arka kamera ornek">#' "$HERE/README.md"
fi

# 3) GitHub
if [ ! -d "$WORK/.git" ]; then
    if ! git clone -q "$REPO" "$WORK" 2>/dev/null; then
        echo "== $REPO bulunamadi."
        if command -v gh >/dev/null; then
            NAME=$(basename "$REPO" .git)
            gh repo create "$NAME" --public --description "GM 5 Plus (shamrock) mainline Linux / postmarketOS" 
            mkdir -p "$WORK" && git -C "$WORK" init -q -b main && git -C "$WORK" remote add origin "$REPO"
        else
            echo "   GitHub'da bu adla bos bir depo ac (ya da REPO=... ver) ve tekrar calistir."
            exit 1
        fi
    fi
fi
rsync -a --delete --exclude .git --exclude yukle.sh "$HERE/" "$WORK/"
cp "$HERE/yukle.sh" "$WORK/"
# guvenlik: firmware / vendor dosyalari girmesin
find "$WORK" -not -path "$WORK/.git/*" -type f \( -name '*.so' -o -name '*.mbn' -o -name '*.b0*' -o -name '*.mdt' -o -name '*.env' \) -print -delete
cd "$WORK"
git add -A
if git diff --cached --quiet; then
    echo "== Degisiklik yok"; exit 0
fi
git -c user.name="${GIT_NAME:-$(git config user.name || echo kamil)}" \
    -c user.email="${GIT_EMAIL:-$(git config user.email || echo kamil@localhost)}" \
    commit -q -m "Sarj/pil yamasi v3, ekran paneli, kameralar, on kamera S5K3L2 surucusu, ekran goruntuleri"
git log --oneline -1
git push -u origin HEAD
echo
echo "Yuklendi: ${REPO%.git}"
