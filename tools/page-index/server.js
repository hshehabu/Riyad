// Start-page index tool: plays each lesson beside the kitab and records the
// PDF page the lesson starts on.  No dependencies:  node tools/page-index/server.js
// Then open http://localhost:8765
//
// Saves to data/start_pages.json  as { "1": 5, "2": 7, ... }  (lesson -> PDF page, 1-based)

const http = require('http');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..', '..');
const MEDIA = process.env.RIYAD_MEDIA || 'C:/Users/Admin/Music/رياض الصالحين';   // Audio/, kitab/
const AUDIO = path.join(MEDIA, 'Audio');
const PDF = path.join(MEDIA, 'kitab', 'ar_Riyad_usSaliheen.pdf');
const AUTO = path.join(ROOT, 'data', 'start_pages.json');      // computed by tools/align/compute-pages.js
const DATA = path.join(ROOT, 'data', 'verified_pages.json');   // pages a person confirmed here (always win)
const PORT = +process.env.PORT || 8765;

const AR_DIGITS = '٠١٢٣٤٥٦٧٨٩';
const toLatin = (s) => s.replace(/[٠-٩]/g, (d) => AR_DIGITS.indexOf(d));

function listLessons() {
  return fs.readdirSync(AUDIO)
    .filter((f) => /\.mp3$/i.test(f))
    .map((f) => {
      const lesson = +f.match(/^(\d+)/)[1];
      // Lessons 243+ carry their hadith range in the filename: ..._رقم_الحديث_١١٣٩_١١٤٥.mp3
      const h = toLatin(f).match(/الحديث_(\d+)(?:_(\d+))?/);
      return { lesson, file: f, hadith: h ? [+h[1], h[2] ? +h[2] : +h[1]] : null };
    })
    .sort((a, b) => a.lesson - b.lesson);
}

function readPages() {
  try { return JSON.parse(fs.readFileSync(DATA, 'utf8')); } catch { return {}; }
}
function readAuto() {
  try { return JSON.parse(fs.readFileSync(AUTO, 'utf8')); } catch { return {}; }
}

function writePages(pages) {
  fs.mkdirSync(path.dirname(DATA), { recursive: true });
  const sorted = Object.fromEntries(Object.entries(pages).sort((a, b) => a[0] - b[0]));
  const tmp = DATA + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(sorted, null, 1));
  fs.renameSync(tmp, DATA); // atomic: a crash never leaves a half-written file
}

// Range support so the browser can seek inside the MP3 and stream the PDF.
function sendFile(req, res, file, type) {
  fs.stat(file, (err, st) => {
    if (err) { res.writeHead(404); return res.end('not found'); }
    const range = /bytes=(\d*)-(\d*)/.exec(req.headers.range || '');
    if (range) {
      let start = range[1] ? +range[1] : st.size - +range[2];
      let end = range[1] && range[2] ? +range[2] : st.size - 1;
      res.writeHead(206, {
        'Content-Type': type, 'Accept-Ranges': 'bytes',
        'Content-Range': `bytes ${start}-${end}/${st.size}`, 'Content-Length': end - start + 1,
      });
      fs.createReadStream(file, { start, end }).pipe(res);
    } else {
      res.writeHead(200, { 'Content-Type': type, 'Accept-Ranges': 'bytes', 'Content-Length': st.size });
      fs.createReadStream(file).pipe(res);
    }
  });
}

const json = (res, obj, code = 200) => {
  res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(obj));
};

const lessons = listLessons();

http.createServer((req, res) => {
  const u = new URL(req.url, 'http://x');
  const p = u.pathname;

  if (p === '/') return sendFile(req, res, path.join(__dirname, 'index.html'), 'text/html; charset=utf-8');
  if (p === '/book.pdf') return sendFile(req, res, PDF, 'application/pdf');
  if (p === '/api/lessons') return json(res, lessons);

  const audio = p.match(/^\/audio\/(\d+)$/);
  if (audio) {
    const l = lessons.find((x) => x.lesson === +audio[1]);
    return l ? sendFile(req, res, path.join(AUDIO, l.file), 'audio/mpeg') : json(res, { error: 'no lesson' }, 404);
  }

  if (p === '/api/pages' && req.method === 'GET') return json(res, readPages());
  if (p === '/api/auto' && req.method === 'GET') return json(res, readAuto());
  if (p === '/api/pages' && req.method === 'POST') {
    let body = '';
    req.on('data', (c) => (body += c));
    req.on('end', () => {
      try {
        const { lesson, page } = JSON.parse(body);
        const pages = readPages();
        if (page == null) delete pages[lesson]; else pages[lesson] = +page;
        writePages(pages);
        json(res, { ok: true, count: Object.keys(pages).length });
      } catch (e) { json(res, { error: String(e) }, 400); }
    });
    return;
  }

  res.writeHead(404); res.end();
}).listen(PORT, '127.0.0.1', () => {
  console.log(`Start-page tool: http://localhost:${PORT}   (${lessons.length} lessons, saving to ${DATA})`);
});
