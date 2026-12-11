// Compute each lesson's start page in kitab/ar_Riyad_usSaliheen.pdf.
//
// Inputs (all in data/):
//   lesson_hadith.json     lesson -> Telegram post id + caption hadith range   (tools/align/align-telegram.js)
//   bab_pages.txt          bab number -> page, from the PDF's own index (pp. 535-552)
//   page_first_hadith.txt  page -> first hadith that starts on it, read from the scans
//   <media>/result2.json   Telegram export (EXPORT=... to use another) (captions list the bab numbers each lesson covers)
//
// Why babs: caption HADITH numbers follow a different edition (drift 0 -> +8..10 vs this PDF),
// but caption BAB numbers match this PDF. So:
//   - lesson starting a new bab      -> start page = that bab's page (exact)
//   - lesson starting mid-bab        -> caption hadith corrected by the local drift, clamped to the bab's page range
//
// Output: data/start_pages.json  and  data/start_pages_review.json (lessons worth a quick check)

const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..', '..');
const D = path.join(ROOT, 'data');
const AR = '٠١٢٣٤٥٦٧٨٩';
const lat = (s) => s.replace(/[٠-٩]/g, (c) => AR.indexOf(c));
const strip = (s) => s.replace(/[ً-ْـ]/g, '');

const lessons = JSON.parse(fs.readFileSync(path.join(D, 'lesson_hadith.json'), 'utf8'));
const babs = {}; const babNames = [];
for (const l of fs.readFileSync(path.join(D, 'bab_pages.txt'), 'utf8').split('\n')) {
  const m = l.match(/^(\d+)\s+(\d+)\s+(.+)$/); if (!m) continue;
  babs[+m[1]] = +m[2]; babNames.push([+m[1], m[3].trim()]);
}
const pageFirst = fs.readFileSync(path.join(D, 'page_first_hadith.txt'), 'utf8').split('\n')
  .filter((l) => /^\d/.test(l)).map((l) => l.trim().split(/\s+/).map(Number));
const pageOf = (h) => { let p = pageFirst[0][0]; for (const [pg, f] of pageFirst) { if (f <= h) p = pg; else break; } return p; };
const firstOnOrAfter = (page) => { const r = pageFirst.find(([pg]) => pg >= page); return r ? r[1] : null; };

// Captions
const MEDIA = process.env.RIYAD_MEDIA || 'C:/Users/Admin/Music/رياض الصالحين';   // Telegram export lives with the media
const exp = JSON.parse(fs.readFileSync(path.join(MEDIA, process.env.EXPORT || 'result2.json'), 'utf8'));
const byId = new Map(exp.messages.map((m) => [m.id, m]));
const text = (m) => strip(lat(typeof m.text === 'string' ? m.text : (m.text || []).map((t) => (typeof t === 'string' ? t : t.text)).join('')));

for (const l of lessons) {
  const t = l.tg ? text(byId.get(l.tg)) : '';
  l.babs = [...t.matchAll(/(\d{1,3})\s*[-–ـ.]\s*باب/g)].map((m) => +m[1]).filter((b) => babs[b]);
  if (!l.babs.length) {             // early captions name the bab without a number
    const hit = babNames.filter(([, n]) => t.includes(n)).map(([b]) => b);
    l.babs = hit;
  }
}

// Fill missing caption hadith from neighbours.
for (let i = 1; i < lessons.length; i++)
  if (lessons[i].h1 == null && lessons[i - 1].h2) lessons[i].h1 = lessons[i - 1].h2 + 1;

// 1) lessons that begin a new bab -> exact page; also measure drift there.
const drift = [];
for (let i = 0; i < lessons.length; i++) {
  const l = lessons[i], prev = lessons[i - 1];
  const b = l.babs[0];
  const prevMax = prev && prev.babs.length ? Math.max(...prev.babs) : 0;
  l.newBab = b != null && b > prevMax;
  if (l.newBab && l.h1) {
    // bab b's first hadith in the book lies between the first hadith on its page and the first on the next page
    const P = babs[b], nxt = pageFirst.find(([pg]) => pg > P);
    const hi = l.h1 - firstOnOrAfter(P), lo = Math.max(0, nxt ? l.h1 - nxt[1] : hi);
    drift.push([i, Math.round((lo + hi) / 2)]);
  }
}
// Pages a person confirmed in the tool are exact anchors for the drift (weighted x3) and always win.
let verified = {};
try { verified = JSON.parse(fs.readFileSync(path.join(D, 'verified_pages.json'), 'utf8')); } catch {}
if (process.env.EXCLUDE) for (const x of process.env.EXCLUDE.split(',')) delete verified[x];   // for leave-one-out tests
const OUT_DIR = process.env.OUT_DIR || D;
for (let i = 0; i < lessons.length; i++) {
  const l = lessons[i], v = verified[l.lesson];
  if (!v || !l.h1) continue;
  const k = pageFirst.findIndex(([pg]) => pg >= v);
  if (k < 0 || pageFirst[k][0] !== v) continue;           // page has no hadith start: no drift info
  const hi = l.h1 - pageFirst[k][1], lo = pageFirst[k + 1] ? l.h1 - pageFirst[k + 1][1] + 1 : hi;
  const d = Math.round((Math.max(0, lo) + hi) / 2);
  drift.push([i, d], [i, d], [i, d]);
}

if (process.env.DEBUG_DRIFT) {            // bab b's first hadith lies in [first on P_b, first on the page after P_b]
  const pfNext = (page) => { const r = pageFirst.find(([pg]) => pg > page); return r ? r[1] : null; };
  for (const l of lessons) if (l.newBab && l.h1) {
    const P = babs[l.babs[0]];
    console.log(`L${l.lesson} b${l.babs[0]} p${P} cap${l.h1} drift[${Math.max(0, l.h1 - pfNext(P))}..${l.h1 - firstOnOrAfter(P)}]`);
  }
  process.exit(0);
}
const localDrift = (i) => {               // median drift of the 7 nearest bab-start lessons
  const near = drift.slice().sort((a, b) => Math.abs(a[0] - i) - Math.abs(b[0] - i)).slice(0, 7).map((d) => d[1]).sort((a, b) => a - b);
  return near.length ? near[near.length >> 1] : 0;
};

const out = {}, review = {};
for (let i = 0; i < lessons.length; i++) {
  const l = lessons[i], b = l.babs[0];
  let page, why;
  if (l.lesson === 1) { page = 5; why = 'introduction'; }
  else if (l.newBab) { page = babs[b]; why = `starts bab ${b}`; }
  else if (l.h1) {
    const d = localDrift(i);
    page = pageOf(l.h1 - d);
    why = `mid-bab, hadith ${l.h1} - drift ${d}`;
    if (b != null) {
      const lo = babs[b], hi = babs[b + 1] ?? 533;
      if (page < lo) page = lo; if (page > hi) page = hi;
      why += `, bab ${b} spans p${lo}-${hi}`;
      if (hi - lo >= 2) review[l.lesson] = why;   // range wide enough that drift matters
    } else review[l.lesson] = why + ' (no bab in caption)';
  } else { page = out[lessons[i - 1].lesson]; review[l.lesson] = 'no data, copied previous'; }
  if (verified[l.lesson]) { page = verified[l.lesson]; delete review[l.lesson]; }
  out[l.lesson] = page;
}

// start pages must not go backwards
let prevPage = 0;
for (const l of lessons) {
  if (out[l.lesson] < prevPage && !verified[l.lesson]) { review[l.lesson] = (review[l.lesson] || '') + ` | page ${out[l.lesson]} < previous ${prevPage}, raised`; out[l.lesson] = prevPage; }
  prevPage = out[l.lesson];
}

fs.writeFileSync(path.join(OUT_DIR, 'start_pages.json'), JSON.stringify(out, null, 1));
// bab numbers each lesson covers (they match the PDF, unlike caption hadith numbers) - shown in the app
fs.writeFileSync(path.join(OUT_DIR, 'lesson_babs.json'),
  JSON.stringify(Object.fromEntries(lessons.map((l) => [l.lesson, [...new Set(l.babs)].sort((a, b) => a - b)])), null, 0));
fs.writeFileSync(path.join(OUT_DIR, 'start_pages_review.json'), JSON.stringify(review, null, 1));
const nb = lessons.filter((l) => l.newBab).length;
console.log(`lessons: ${lessons.length} | start a new bab (exact): ${nb} | mid-bab: ${lessons.length - nb} | flagged for review: ${Object.keys(review).length}`);
console.log('drift samples (lesson:drift):', drift.filter((_, k) => k % 25 === 0).map(([i, d]) => `${lessons[i].lesson}:${d}`).join(' '));
