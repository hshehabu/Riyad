// Dev-only audio host: serves <media>/out/lessons over the LAN so the app can stream
// before Cloudflare R2 is set up.
//
//   node tools/serve-audio.js            (port 8766)
//   flutter run --dart-define=AUDIO_BASE_URL=http://<this PC's IP>:8766/
const http = require('http');
const fs = require('fs');
const os = require('os');
const path = require('path');

const MEDIA = process.env.RIYAD_MEDIA || 'C:/Users/Admin/Music/رياض الصالحين';
const DIR = path.join(MEDIA, 'out', 'lessons');
const PORT = +process.env.PORT || 8766;

http.createServer((req, res) => {
  const name = decodeURIComponent(new URL(req.url, 'http://x').pathname).replace(/^\/+/, '');
  if (!/^\d{3}\.mp4$/.test(name)) { res.writeHead(404); return res.end(); } // lesson files only
  const file = path.join(DIR, name);
  fs.stat(file, (err, st) => {
    if (err) { res.writeHead(404); return res.end(); }
    const headers = { 'Content-Type': 'audio/mp4', 'Accept-Ranges': 'bytes' };
    const range = /bytes=(\d*)-(\d*)/.exec(req.headers.range || '');
    if (range) { // players seek with Range requests
      const start = range[1] ? +range[1] : st.size - +range[2];
      const end = range[1] && range[2] ? +range[2] : st.size - 1;
      res.writeHead(206, { ...headers, 'Content-Range': `bytes ${start}-${end}/${st.size}`, 'Content-Length': end - start + 1 });
      fs.createReadStream(file, { start, end }).pipe(res);
    } else {
      res.writeHead(200, { ...headers, 'Content-Length': st.size });
      fs.createReadStream(file).pipe(res);
    }
  });
}).listen(PORT, '0.0.0.0', () => {
  const ips = Object.values(os.networkInterfaces()).flat().filter((i) => i.family === 'IPv4' && !i.internal).map((i) => i.address);
  console.log(`Serving ${DIR}`);
  for (const ip of ips) console.log(`  --dart-define=AUDIO_BASE_URL=http://${ip}:${PORT}/`);
});
