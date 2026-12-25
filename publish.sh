#!/bin/bash
# Оновлює сторінку гри й лаунчер за постійним посиланням. Запуск: publish.sh [номер_версії] [розмір_архіву] [sha256_архіву]
# Без параметрів — оновлює лише сторінку й лаунчер для тієї самої версії гри.
# Викликається сам наприкінці Game/tools/release.sh. Помилка тут не псує випуск гри.
cd "$(dirname "$0")" || exit 1
STAMP=${1:-$(cat version.txt)}
EXE=../Launcher/bin/Release/net48/RozlomLauncher.exe
[ -f "$EXE" ] || { echo "немає лаунчера"; exit 1; }
if grep -qaE "Users|Desktop" "$EXE"; then echo "у лаунчері є шлях із цього комп'ютера — не публікую"; exit 1; fi
mkdir -p ../Лаунчер_для_друга && cp "$EXE" ../Лаунчер_для_друга/Rozlom_Launcher.exe
node build.js "$STAMP" ../Лаунчер_для_друга/Rozlom_Launcher.exe $2 $3 || exit 1
# спершу лаунчер (випуск на GitHub), потім сторінка, яка на нього посилається
NUM=$(grep -oE "Build = [0-9]+" ../Launcher/Program.cs | tr -dc 0-9)
TAG="v${STAMP:0:4}.${STAMP:4:2}.${STAMP:6:2}-${STAMP:8:4}"
NOTES=$(node -e '
const n=JSON.parse(require("fs").readFileSync("news.json","utf8"));
console.log("Лаунчер гри «Розлом» (Windows 10 або 11). Запусти його: він сам завантажить гру (близько "+n.gb+" ГБ) і далі ставитиме оновлення.\n\nСторінка гри: https://qevronyx.github.io/rozlom/\n\n**Що нового**\n"+n.list.map(s=>"- "+s).join("\n"))')
if gh release view "$TAG" >/dev/null 2>&1; then
  gh release upload "$TAG" ../Лаунчер_для_друга/Rozlom_Launcher.exe --clobber && gh release edit "$TAG" --notes "$NOTES" --latest >/dev/null
else
  gh release create "$TAG" ../Лаунчер_для_друга/Rozlom_Launcher.exe --title "Розлом, версія ${STAMP:6:2}.${STAMP:4:2}.${STAMP:0:4} ${STAMP:8:2}:${STAMP:10:2}" --notes "$NOTES" --latest
fi || { echo "випуск на GitHub не вдався"; exit 1; }
git add -A
if git diff --cached --quiet; then echo "сторінка без змін"; else
  git commit -q -m "Версія ${STAMP:6:2}.${STAMP:4:2}.${STAMP:0:4} ${STAMP:8:2}:${STAMP:10:2}, лаунчер $NUM

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>" && git push -q origin main || { echo "сторінку не вивантажено"; exit 1; }
fi
WANT=$(sha256sum ../Лаунчер_для_друга/Rozlom_Launcher.exe | cut -c1-64)
for i in $(seq 1 20); do
  curl -s -m 20 "https://qevronyx.github.io/rozlom/latest.txt?$RANDOM$RANDOM" | tr -d '\r' > /tmp/rozlom_latest.txt
  if grep -q "^version=$STAMP$" /tmp/rozlom_latest.txt && grep -q "^launchersha=$WANT$" /tmp/rozlom_latest.txt; then break; fi
  sleep 10
done
GOT=$(curl -sL -m 60 "https://github.com/qevronyx/rozlom/releases/latest/download/Rozlom_Launcher.exe" | sha256sum | cut -c1-64)
if grep -q "^launchersha=$WANT$" /tmp/rozlom_latest.txt && [ "$GOT" = "$WANT" ]; then echo "сторінка й лаунчер $NUM в інтернеті: версія $STAMP"; else echo "УВАГА: в інтернеті ще не те (лаунчер ${GOT:0:12}, треба ${WANT:0:12})"; exit 2; fi
