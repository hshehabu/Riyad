// Copy start pages into out/manifest.json: verified pages (data/verified_pages.json) win over
// automatic ones (data/start_pages.json).      node tools/merge-pages.js
const fs = require('fs');
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
const read = (p, d) => { try { return JSON.parse(fs.readFileSync(path.join(ROOT, p), 'utf8')); } catch { return d; } };
const auto = read('data/start_pages.json', {}), verified = read('data/verified_pages.json', {});
const MEDIA = process.env.RIYAD_MEDIA || 'C:/Users/Admin/Music/رياض الصالحين';   // Audio/, kitab/, out/
const manifestPath = path.join(MEDIA, 'out', 'manifest.json');
const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
let v = 0, a = 0, missing = [];
for (const l of manifest) {
  if (verified[l.lesson]) { l.page = verified[l.lesson]; l.page_verified = true; v++; }
  else if (auto[l.lesson]) { l.page = auto[l.lesson]; l.page_verified = false; a++; }
  else { l.page = null; missing.push(l.lesson); }
}
fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 1));
console.log(`${manifest.length} lessons: ${v} verified, ${a} automatic, ${missing.length} missing ${missing.join(',')}`);
