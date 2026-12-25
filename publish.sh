#!/bin/bash
# Оновлює сторінку гри, лаунчер і архів гри на GitHub. Запуск: publish.sh [номер_версії] [розмір_архіву] [sha256_архіву] [архів.zip]
# Без параметрів — оновлює сторінку й лаунчер для тієї самої версії гри (архів вивантажується, лише якщо його ще немає у випуску).
# Викликається сам наприкінці Game/tools/release.sh. Помилка тут не псує випуск гри.
cd "$(dirname "$0")" || exit 1
STAMP=${1:-$(cat version.txt)}; REPO=qevronyx/rozlom
was(){ grep "^$1=" latest.txt | head -1 | cut -d= -f2- | tr -d '\r'; }
SIZE=$2; ZSHA=$3; if [ -z "$SIZE" ] && [ "$STAMP" = "$(was version)" ]; then SIZE=$(was size); ZSHA=$(was sha256); fi
EXE=../Launcher/bin/Release/net48/RozlomLauncher.exe
[ -f "$EXE" ] || { echo "немає лаунчера"; exit 1; }
if grep -qaE "Users|Desktop" "$EXE"; then echo "у лаунчері є шлях із цього комп'ютера — не публікую"; exit 1; fi
mkdir -p ../Лаунчер_для_друга && cp "$EXE" ../Лаунчер_для_друга/Rozlom_Launcher.exe
# спершу лаунчер і архів (випуск на GitHub), потім сторінка, яка на них посилається
NUM=$(grep -oE "Build = [0-9]+" ../Launcher/Program.cs | tr -dc 0-9)
TAG="v${STAMP:0:4}.${STAMP:4:2}.${STAMP:6:2}-${STAMP:8:4}"
NOTES=$(node -e '
const n=JSON.parse(require("fs").readFileSync("news.json","utf8"));
console.log("Лаунчер гри «Розлом» (Windows 10 або 11). Запусти його: він сам завантажить гру (близько "+n.gb+" ГБ) і далі ставитиме оновлення.\n\nЗавантажувати досить лише **Rozlom_Launcher.exe**. Файл Rozlom_gra.zip — це сама гра, лаунчер бере її сам.\n\nСторінка гри: https://qevronyx.github.io/rozlom/\n\n**Що нового**\n"+n.list.map(s=>"- "+s).join("\n"))')
if gh release view "$TAG" >/dev/null 2>&1; then
  # той самий лаунчер не вивантажуємо вдруге: поки файл замінюється, посилання на нього не працює
  HAS=$(gh release view "$TAG" --json assets --jq '.assets[] | select(.name=="Rozlom_Launcher.exe") | .digest')
  { [ "$HAS" = "sha256:$(sha256sum ../Лаунчер_для_друга/Rozlom_Launcher.exe | cut -c1-64)" ] || gh release upload "$TAG" ../Лаунчер_для_друга/Rozlom_Launcher.exe --clobber; } && gh release edit "$TAG" --notes "$NOTES" --latest >/dev/null
else
  gh release create "$TAG" ../Лаунчер_для_друга/Rozlom_Launcher.exe --title "Розлом, версія ${STAMP:6:2}.${STAMP:4:2}.${STAMP:0:4} ${STAMP:8:2}:${STAMP:10:2}" --notes "$NOTES" --latest
fi || { echo "випуск на GitHub не вдався"; exit 1; }
# Архів гри: перша адреса для лаунчера, бо Google Диск закриває файл на добу, коли його качає багато людей.
# Адреса належить до цієї версії, тож старі лаунчери посеред випуску не отримають архів з іншою контрольною сумою.
hub(){ gh release view "$TAG" --repo $REPO --json assets --jq '.assets[] | select(.name=="Rozlom_gra.zip" and .state=="uploaded") | "\(.size) \(.digest)"' 2>/dev/null; }
good(){ [ -n "$ZSHA" ] && [ "$(hub)" = "$SIZE sha256:$ZSHA" ]; }
if ! good; then
  ZIP=$4; for d in /g /h /i /j /k /e /f; do for md in "My Drive" "Мій диск" "Мой диск"; do [ -z "$ZIP" ] && [ -f "$d/$md/rozlom game/Rozlom_gra.zip" ] && ZIP="$d/$md/rozlom game/Rozlom_gra.zip"; done; done
  if [ -n "$ZSHA" ] && [ -f "$ZIP" ] && [ "$(sha256sum "$ZIP" | cut -c1-64)" = "$ZSHA" ]; then
    for i in 1 2 3; do timeout 1800 gh release upload "$TAG" "$ZIP" --repo $REPO --clobber 2>&1 | tail -2; good && break; sleep 10; done
  else echo "архів на диску не від цієї версії — на GitHub не вивантажую"; fi
fi
if good; then GHZIP="https://github.com/$REPO/releases/download/$TAG/Rozlom_gra.zip"; echo "архів гри на GitHub: $SIZE байт, контрольна сума збігається"; else GHZIP=none; echo "УВАГА: архіву гри на GitHub немає, лаунчер братиме її лише з Google Диска"; fi
export GHZIP
node build.js "$STAMP" ../Лаунчер_для_друга/Rozlom_Launcher.exe $SIZE $ZSHA || exit 1
git add -A
if git diff --cached --quiet; then echo "сторінка без змін"; else
  git commit -q -m "Версія ${STAMP:6:2}.${STAMP:4:2}.${STAMP:0:4} ${STAMP:8:2}:${STAMP:10:2}, лаунчер $NUM

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>" && git push -q origin main || { echo "сторінку не вивантажено"; exit 1; }
fi
WANT=$(sha256sum ../Лаунчер_для_друга/Rozlom_Launcher.exe | cut -c1-64)
for i in $(seq 1 20); do
  curl -s -m 20 "https://qevronyx.github.io/rozlom/latest.txt?$RANDOM$RANDOM" | tr -d '\r' > /tmp/rozlom_latest.txt
  if diff -q <(tr -d '\r' < latest.txt) /tmp/rozlom_latest.txt >/dev/null; then break; fi
  sleep 10
done
GOT=$(curl -sL -m 60 "https://github.com/qevronyx/rozlom/releases/latest/download/Rozlom_Launcher.exe" | sha256sum | cut -c1-64)
LEN=$SIZE; [ $GHZIP != none ] && LEN=$(curl -sIL -m 60 "$GHZIP" | grep -i "^content-length" | tail -1 | tr -dc 0-9)
if [ "$LEN" != "$SIZE" ]; then echo "УВАГА: архів на GitHub віддає $LEN байт, треба $SIZE"; exit 2; fi
if diff -q <(tr -d '\r' < latest.txt) /tmp/rozlom_latest.txt >/dev/null && [ "$GOT" = "$WANT" ]; then echo "сторінка й лаунчер $NUM в інтернеті: версія $STAMP"; else echo "УВАГА: в інтернеті ще не те (лаунчер ${GOT:0:12}, треба ${WANT:0:12})"; exit 2; fi
