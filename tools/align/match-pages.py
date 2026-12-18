"""Listens to the opening of every lesson until it recognises the page being read; first the lessons whose page is uncertain.
   python tools/align/match-pages.py   -> <media>/data/match/NNN.json   (resumable)
The book's text is the same edition (shamela 2348), so the page number is the PDF page."""
import json, math, os, re, subprocess, sys, time
from collections import Counter
import numpy as np
sys.stdout.reconfigure(encoding='utf-8')
M = os.environ.get('RIYAD_MEDIA', 'C:/Users/Admin/Music/رياض الصالحين'); FF = 'D:/_Setups/ffmpeg/bin/ffmpeg.exe'
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../data')
out = f'{M}/data/match'; os.makedirs(out, exist_ok=True)

def norm(s):
    s = re.sub('[\u064b-\u065f\u0670\u0640]', '', s)
    s = re.sub('[أإآٱ]', 'ا', s).replace('ى', 'ي').replace('ة', 'ه').replace('ؤ', 'و').replace('ئ', 'ي')
    return re.sub(r'\s+', ' ', re.sub('[^ء-ي ]', ' ', s)).strip()

def grams(s): return {s[i:i + 5] for i in range(len(s) - 4)}

def pages():
    """Page -> text. A ⦗24⦘ inside an entry is where the print goes on to page 24."""
    text = {}
    for line in open(f'{M}/data/shamela_2348.jsonl', encoding='utf-8'):
        e = json.loads(line)
        if not e['page'].isdigit() or e['page'] == '0': continue
        body = '\n'.join(x for x in e['text'].split('\n') if not re.match(r'\s*\([٠-٩]+\)\s', x))   # without the footnotes
        parts = re.split(r'⦗([٠-٩0-9]+)⦘', body); at = int(e['page'])
        text[at] = text.get(at, '') + ' ' + parts[0]
        for n, t in zip(parts[1::2], parts[2::2]):
            at = int(n); text[at] = text.get(at, '') + ' ' + t
    return text

class Book:
    def __init__(self, text):
        self.g = {p: grams(norm(t)) for p, t in text.items()}
        df = Counter(x for a in self.g.values() for x in a)
        self.top = math.log(len(self.g)); self.w = {x: self.top - math.log(c) for x, c in df.items()}

    def hits(self, lines, lo, hi):
        """Lines that clearly come from one page: (time, page, quality, text)."""
        res, seen = [], set()
        for t, text in lines:
            k = norm(text); a = grams(k)
            if len(a) < 10 or k in seen: continue   # short, or Whisper repeating itself
            seen.add(k)
            s = sorted(((sum(self.w[x] for x in a & self.g[p]), p) for p in range(lo, hi + 1) if p in self.g), reverse=True)
            q = s[0][0] / (self.top * len(a)); far = next((x for x, p in s if abs(p - s[0][1]) > 1), 0)
            if q > .38 and s[0][0] - far > 8: res.append((t, s[0][1], round(q, 2), text))
        return res

def sure(h): return any(sum(abs(a[1] - b[1]) <= 1 for b in h) >= 2 for a in h)

if __name__ == '__main__':
    from faster_whisper import WhisperModel
    book = Book(pages())
    model = WhisperModel('large-v3-turbo', device='cpu', compute_type='int8', cpu_threads=4)
    files = {int(f[:3]): f'{M}/Audio/{f}' for f in os.listdir(f'{M}/Audio') if f[:3].isdigit()}
    if len(files) < 370: files = {int(re.match(r'\d+', f)[0]): f'{M}/out/lessons/{f}' for f in os.listdir(f'{M}/out/lessons') if re.match(r'\d+\.\w+$', f)}
    start = {int(k): v for k, v in json.load(open(f'{D}/start_pages.json')).items()}
    todo = sorted(int(k) for k in json.load(open(f'{D}/start_pages_review.json', encoding='utf-8')))
    start |= {int(k): v for k, v in json.load(open(f'{D}/verified_pages.json')).items()}
    todo += [n for n in sorted(start) if n not in todo]     # the others too: for the mark where the Sheikh begins
    print(len(files), 'audio files,', len(todo), 'lessons to listen to', flush=True)

    def hear(n, at, length):
        seek = ['-ss', str(at)] if at >= 0 else ['-sseof', str(at)]
        raw = subprocess.run([FF, '-v', 'error', *seek, '-i', files[n], '-t', str(length), '-ar', '16000', '-ac', '1', '-f', 's16le', '-'], capture_output=True, check=True).stdout
        s, _ = model.transcribe(np.frombuffer(raw, np.int16).astype(np.float32) / 32768, language='ar', vad_filter=True, beam_size=1,
                                temperature=0, condition_on_previous_text=False, max_new_tokens=160)
        return [(round(at + x.start), x.text.strip()) for x in s]

    for n in todo:
        f = f'{out}/{n:03d}.json'
        if os.path.exists(f): continue
        t = time.time(); lo, hi = start[n] - 8, start[n] + 8
        r = {'n': n, 'was': start[n], 'start': [], 'before': []}
        for a in (0, 120, 240, 360):
            r['start'] += hear(n, a, 120); r['hits'] = book.hits(r['start'], lo, hi)
            if sure(r['hits']): break
        if not sure(r['hits']) and n > 1:
            r['before'] = hear(n - 1, -150, 150); r['hits_before'] = book.hits(r['before'], lo, hi)
        json.dump(r, open(f + '.part', 'w', encoding='utf-8'), ensure_ascii=False); os.replace(f + '.part', f)
        print(n, 'was', start[n], 'sure' if sure(r['hits']) else 'unsure', [h[:3] for h in r['hits']][:6], 'before', [h[:3] for h in r.get('hits_before', [])][-4:], round(time.time() - t), 's', flush=True)
