// Build the lesson catalogue bundled in the app and used by the website:
//   app/assets/data/lessons.json
//
//   node tools/build-app-data.js
//
// Sources: data/lesson_hadith.json (durations), data/start_pages.json + data/verified_pages.json (pages),
// data/lesson_starts.json (where each lesson begins and its babs, heard; wins over the older files),
// data/lesson_babs.json + data/bab_pages.txt (chapter numbers/names), data/kutub.txt (the books
// grouping the chapters), and the encoded files in
// <media>/out/lessons (real byte sizes, when present).
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const MEDIA = process.env.RIYAD_MEDIA || 'C:/Users/Admin/Music/رياض الصالحين';
const read = (p, d) => { try { return JSON.parse(fs.readFileSync(path.join(ROOT, p), 'utf8')); } catch { return d; } };

const lessons = read('data/lesson_hadith.json', []);
const auto = read('data/start_pages.json', {});
const verified = read('data/verified_pages.json', {});
const starts = read('data/lesson_starts.json', {});
const babsOf = read('data/lesson_babs.json', {});
const babNames = {}, babPage = [];
for (const line of fs.readFileSync(path.join(ROOT, 'data/bab_pages.txt'), 'utf8').split('\n')) {
  const m = line.match(/^(\d+)\s+(\d+)\s+(.+)$/);
  if (m) { babNames[+m[1]] = m[3].trim(); babPage.push([+m[1], +m[2]]); }
}
// Caption has no bab number: use the last bab that starts on or before the lesson's page (PDF index).
const babAtPage = (page) => { let b = null; for (const [n, p] of babPage) if (p <= page) b = n; return b; };

const OPUS_BYTES_PER_SEC = 2100; // measured ~16.8 kbps incl. container, used only until real files exist
let prevFirstBab = 0;
const out = lessons.map((l) => {
  const file = `${String(l.lesson).padStart(3, '0')}.mp4`;
  let bytes = null;
  try { bytes = fs.statSync(path.join(MEDIA, 'out', 'lessons', file)).size; } catch {}
  const heard = starts[l.lesson]?.sure ? starts[l.lesson] : null;
  const page = heard?.page ?? verified[l.lesson] ?? auto[l.lesson] ?? null;
  let babs = babsOf[l.lesson] || [];
  if (!babs.length && page) { const b = babAtPage(page); if (b) babs = [b]; }
  // A caption sometimes also names an earlier bab the Sheikh refers back to (e.g. lesson 201:
  // [130,138,140] on page 268, which is bab 138). The book only moves forward, so drop those.
  const forward = babs.filter((b) => b >= prevFirstBab);
  if (forward.length) babs = forward;
  if (heard?.babs?.length) babs = heard.babs;
  else if (heard?.bab) babs = [heard.bab, ...babs.filter((b) => b > heard.bab)]; // where the next one begins is not known
  if (babs.length) prevFirstBab = babs[0];
  return {
    n: l.lesson,
    file,
    dur: l.dur,
    bytes: bytes ?? Math.round(l.dur * OPUS_BYTES_PER_SEC),
    page,
    pageVerified: Boolean(heard || verified[l.lesson]),
    babs,
    bab: babs.length ? babNames[babs[0]] : null, // short Arabic chapter name for the first bab
    ...(babs.length > 1 && { more: babs.slice(1).map((b) => babNames[b]) }), // the others it goes into
    ...(heard?.line && { line: heard.line }), // the printed line where the Sheikh begins
  };
});

// A lesson's pages (from..to) run up to the page where the next lesson starts. A start page that
// was not verified can be one page off, so one more page is kept on that side.
const TEXT_END = 533; // after it come only the indexes
const spare = (l) => (l.pageVerified ? 0 : 1);
out.forEach((l, i) => {
  const next = out[i + 1];
  l.from = Math.max(1, l.page - spare(l));
  l.to = next ? Math.min(TEXT_END, next.page + spare(next)) : TEXT_END;
});

// The kutub (books) of Riyad us-Saliheen; each runs from its first bab to the next one's.
const kutub = [];
for (const line of fs.readFileSync(path.join(ROOT, 'data/kutub.txt'), 'utf8').split('\n')) {
  const m = line.match(/^(\d+)\s+(\d+)\s+(.+)$/);
  if (m) kutub.push({ n: +m[1], firstBab: +m[2], title: m[3].trim(), page: babPage.find(([b]) => b === +m[2])?.[1] ?? null });
}

const dest = path.join(ROOT, 'app', 'assets', 'data', 'lessons.json');
fs.mkdirSync(path.dirname(dest), { recursive: true });
fs.writeFileSync(dest, JSON.stringify({ version: 2, generated: new Date().toISOString().slice(0, 10), kutub, lessons: out }));
const real = out.filter((l) => fs.existsSync(path.join(MEDIA, 'out', 'lessons', l.file))).length;
console.log(`${dest}: ${out.length} lessons (${real} with real file sizes, ${out.filter((l) => l.pageVerified).length} verified pages)`);
