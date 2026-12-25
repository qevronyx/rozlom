// Складає сторінку гри з шаблону й latest.txt для лаунчера. Запуск: node build.js [номер_версії] [лаунчер.exe] [розмір_архіву sha256_архіву]
// Змінна GHZIP — адреса архіву гри на GitHub (її передає publish.sh); none — архіву там немає; не задано — лишити, як було для цієї версії.
// Номер версії — як у грі: РРРРММДДГГХХ. Тексти, що міняються з випуском, лежать у news.json.
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const here = __dirname, P = f => path.join(here, f);
const URL_ = 'https://qevronyx.github.io/rozlom/';
const DL = 'https://github.com/qevronyx/rozlom/releases/latest/download/Rozlom_Launcher.exe';
const DRIVE = 'https://drive.usercontent.google.com/download?id=1ONsUGrltsXU0aC3WuIjoA4C_Q8Kjh7rb&amp;export=download&amp;confirm=t';
const old = fs.existsSync(P('version.txt')) ? fs.readFileSync(P('version.txt'), 'utf8').trim() : '';
const stamp = (process.argv[2] || old).trim();
if (!/^\d{12}$/.test(stamp)) { console.error('номер версії має бути з 12 цифр: ' + stamp); process.exit(1); }
const exe = process.argv[3] || path.join(here, '..', 'Лаунчер_для_друга', 'Rozlom_Launcher.exe');
const buf = fs.readFileSync(exe), sha = crypto.createHash('sha256').update(buf).digest('hex');
const news = JSON.parse(fs.readFileSync(P('news.json'), 'utf8'));
// latest.txt читає лаунчер: версія, розмір і контрольна сума архіву, звідки качати, найновіший лаунчер
const was = {}; if (fs.existsSync(P('latest.txt'))) for (const l of fs.readFileSync(P('latest.txt'), 'utf8').split('\n')) { const e = l.indexOf('='); if (e > 0) was[l.slice(0, e)] = l.slice(e + 1).trim(); }
const same = was.version === stamp, size = process.argv[4] || (same ? was.size : ''), zsha = process.argv[5] || (same ? was.sha256 : '');
let gb = news.gb; if (+size > 0) gb = (+size / 1e9).toFixed(1).replace('.0', '').replace('.', ',');
// звідки лаунчер бере гру: спершу GitHub (там немає денного обмеження), потім запасні адреси з news.json (Google Диск)
const wasHub = fs.existsSync(P('latest.txt')) ? (/^zip=(https:\/\/github\.com\/\S+)/m.exec(fs.readFileSync(P('latest.txt'), 'utf8')) || [])[1] : '';
const hub = process.env.GHZIP ? process.env.GHZIP.replace(/^none$/, '') : same ? wasHub : '', zips = [...(hub ? [hub] : []), ...news.zips];
const lnum = +(/const int Build = (\d+);/.exec(fs.readFileSync(path.join(here, '..', 'Launcher', 'Program.cs'), 'utf8')) || [0, 0])[1];
const mon = ['січня', 'лютого', 'березня', 'квітня', 'травня', 'червня', 'липня', 'серпня', 'вересня', 'жовтня', 'листопада', 'грудня'];
const y = stamp.slice(0, 4), m = +stamp.slice(4, 6), d = +stamp.slice(6, 8);
const map = {
  URL: URL_, SHORT: URL_.replace('https://', '').replace(/\/$/, ''), DL, DRIVE, SHA: sha, KB: Math.max(1, Math.round(buf.length / 1024)),
  DATE: `${d} ${mon[m - 1]} ${y} року`, VER: `${stamp.slice(6, 8)}.${stamp.slice(4, 6)}.${y} ${stamp.slice(8, 10)}:${stamp.slice(10, 12)}`,
  GB: gb, FREE: news.free, STORY: news.story, NEWS: news.list.map(s => `        <li>${s}</li>`).join('\n'),
};
let t = fs.readFileSync(P('template.html'), 'utf8');
t = t.replace(/\{\{([A-Z]+)\}\}/g, (a, k) => { if (!(k in map)) { console.error('невідоме поле ' + k); process.exit(1); } return map[k]; });
fs.writeFileSync(P('index.html'), t);
fs.writeFileSync(P('version.txt'), stamp);
fs.writeFileSync(P('latest.txt'), [`version=${stamp}`, `size=${size || 0}`, `sha256=${zsha || ''}`, ...zips.map(z => 'zip=' + z), `launcher=${lnum}`, `launcherurl=${DL}`, `launchersha=${sha}`, ''].join('\n'));
console.log(`сторінку складено: версія ${map.VER}, лаунчер ${map.KB} КБ, ${sha.slice(0, 12)}…, гра ${gb} ГБ, архів ${size || '?'} ${(zsha || '?').slice(0, 12)}, адрес для завантаження ${zips.length}`);
