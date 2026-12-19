"""Where every lesson begins in the book: the passage, its printed line and the babs the lesson goes through.
   python tools/align/find-starts.py   -> data/lesson_starts.json   (from the results of match-pages.py)
A lesson that cannot be placed with confidence gets "sure": false and the reason.
data/start_fixes.json holds what was corrected by eye: the page with the printed line ("row"), or the passage."""
import json, math, os, re, sys
from collections import Counter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lines as L
sys.stdout.reconfigure(encoding='utf-8')
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../data')
norm = L.norm
# said everywhere, in the book and between its passages: proves nothing
STOCK = [norm(x) for x in ('الله سبحانه وتعالى', 'صلى الله عليه وسلم', 'رضي الله عنهما', 'رضي الله عنهم', 'رضي الله عنها', 'رضي الله عنه',
         'قال رسول الله', 'سمعت رسول الله', 'أن رسول الله', 'متفق عليه', 'رواه مسلم', 'رواه البخاري', 'رواه الترمذي', 'رواه أبو داود', 'حديث حسن صحيح',
         'بسم الله الرحمن الرحيم', 'والصلاة والسلام على رسول الله', 'الصلاة والسلام على رسول الله', 'عليه الصلاة والسلام', 'وعلى آله وصحبه', 'بسم الله والحمد لله', 'بسم الله الحمد لله', 'قال الله تعالى', 'رسول الله')]
def bare(s):
    s = norm(s)
    for x in STOCK: s = s.replace(x, ' ')
    return re.sub(r'\s+', ' ', s).strip()
def grams(s): return [s[i:i + 5] for i in range(len(s) - 4)]
num = lambda s: int(s.translate(str.maketrans('٠١٢٣٤٥٦٧٨٩', '0123456789')))

P = L.paragraphs()
flat = []      # the whole book in order: page, title?, bab, text
bab = 0
for page in sorted(P):
    for new, title, text in P[page]:
        if not norm(text): continue
        m = re.match(r'\[?([٠-٩]+) ?- ?باب', text)
        if m and (title or num(m[1]) >= bab): bab = max(num(m[1]), bab + 1) if title else num(m[1])     # 277 is misprinted as 227
        flat.append({'page': page, 'new': new, 'title': bool(title), 'bab': bab, 'text': text, 'g': set(grams(bare(text)))})
df = Counter(x for p in flat for x in p['g']); top = math.log(len(flat))
w = lambda x: top - math.log(df[x]) if x in df else top

def full_line(page, ls):
    """Whether the first line of a page runs to the margin, so it is not the start of a paragraph.
    Looks at the middle of the lines: the rule of the header leaves specks above the first."""
    pix = L._doc[page - 1].get_pixmap(dpi=150, colorspace=L.pymupdf.csGRAY)
    a = L.np.frombuffer(pix.samples, L.np.uint8).reshape(pix.height, pix.stride)[:, :int(pix.width * .97)] < 140
    def right(t, b):
        xs = L.np.flatnonzero(a[int((t + (b - t) * .35) * pix.height):int((t + (b - t) * .75) * pix.height)].sum(0) > 1)
        return xs[-1] / pix.width if len(xs) else 0
    all_ = [right(t, b) for t, b, *_ in ls]
    return max(all_[1:6]) - all_[0] < .015

def evidence(r):
    """Heard lines that clearly belong to one passage: (time, passage, weight, heard)."""
    lo, hi = r['was'] - 8, r['was'] + 8; near = [i for i, p in enumerate(flat) if lo <= p['page'] <= hi]; res = []; seen = set()
    for t, text in r['start']:
        k = bare(text); g = set(grams(k))
        if len(g) < 7 or k in seen: continue
        seen.add(k); all_ = sum(map(w, g))
        s = sorted(((sum(w(x) for x in g & flat[i]['g']), -i) for i in near), reverse=True)
        best, i = s[0][0], -s[0][1]; far = next((x for x, j in s if abs(-j - i) > 2), 0)
        if best / all_ > .4 and best - far > 14: res.append((t, i, round(best), text))
    return res

def begin(ev, prev):
    """The first passage that is read on from: a title alone is only a reminder."""
    for k, (t, i, s, text) in enumerate(ev):
        if flat[i]['title']: continue
        near = [e for e in ev if e is not ev[k] and not flat[e[1]]['title'] and 0 <= e[1] - i <= 3]
        if s + sum(e[2] for e in near) >= 90 and (near or s > 130) and i >= prev - 1: return k
    # only a new title was read so far (the Sheikh explains it first): the lesson opens the bab
    if any('تابع' in e[3] for e in ev): return None
    for k, (t, i, s, text) in enumerate(ev):
        if flat[i]['title'] and i > prev and s + sum(e[2] for e in ev if e is not ev[k] and abs(e[1] - i) <= 1) >= 90: return k
    return None

if __name__ == '__main__':
    fixes = json.load(open(f'{D}/start_fixes.json', encoding='utf-8'))
    out, prev = {}, 0
    for n in range(1, 371):
        f = f'{L.M}/data/match/{n:03d}.json'
        if not os.path.exists(f): prev = 0 if not out else prev; continue
        r = json.load(open(f, encoding='utf-8')); ev = evidence(r); fix = fixes.get(str(n), {})
        if 'passage' in fix:
            ev = [(0, next(i for i, p in enumerate(flat) if p['text'].lstrip('[').startswith(fix['passage'])), 999, 'corrected by eye')]; k = 0
        else: k = begin(ev, prev)
        if k is None:
            out[n] = {'sure': False, 'was': r['was'], 'heard': [(e[0], flat[e[1]]['page'], e[2], e[3][:60]) for e in ev][:6]}
        else:
            t, i, s, text = ev[k]
            later = sum(e[2] for e in ev[k:] if 0 <= e[1] - i <= 4)
            o = {'sure': True, 'at': i, 'page': flat[i]['page'], 'was': r['was'], 't': t, 'weight': later, 'heard': text[:60], 'text': flat[i]['text'][:60]}
            # only the title was recognised: it may be a reminder of the lesson before, which needs a listen
            if flat[i]['title'] and not fix: o['title_only'] = True
            if abs(o['page'] - o['was']) > 1: o['moved'] = True
            # the first passage under a title: the title is the place to look for
            j = i
            while j and flat[j - 1]['title']: j -= 1
            o['first'] = j          # for the babs the title always goes with its first passage
            if j < i: i = j
            elif not any('تابع' in e[3] for e in ev[:k]):
                # a new title, talked about for a while before its first hadith: the verses under it belong to this lesson
                new = [e for e in ev[:k] if flat[e[1]]['title'] and prev < e[1] < i <= e[1] + 5 and t - e[0] > 60]
                if new:
                    i = new[0][1]
                    while flat[i - 1]['title']: i -= 1
                    o['first'] = i
            page = flat[i]['page']; here = [p for p in flat if p['page'] == page]; row = here.index(flat[i])
            ls = L.lines(page); starts, fit = L.layout([(p['new'], p['title'], p['text']) for p in here], ls)
            if starts:
                a = starts[row]; end = starts[row + 1] if row + 1 < len(starts) else len(ls)
                if row == 0 and i == ev[k][1] and re.match('[٠-٩]+ - ', flat[i]['text']) and full_line(page, ls):
                    page -= 1; ls = L.lines(page); a = len(ls) - 1; o['back'] = True      # it already began at the foot of the page before
                elif i == ev[k][1]:
                    have = grams(bare(flat[i]['text'])); want = set(grams(bare(text))); hit = [x for x, y in enumerate(have) if y in want]
                    if hit:
                        deep = int(hit[len(hit) // 2] / len(have) * (end - a))
                        if deep >= 6: a += deep; o['inside'] = deep
                if 'row' in fix: page = fix['page']; ls = L.lines(page); a = fix['row'] - 1
                o['line'] = [round(ls[a][0], 4), round(ls[a][1], 4)]; o['row'] = a + 1
            if 'line' in fix: page = fix['page']; o['line'] = fix['line']
            o['page'] = page
            o['fit'] = fit and round(fit, 2); out[n] = o; prev = ev[k][1]
    # babs from here to where the next lesson begins
    for n, o in out.items():
        nx = out.get(n + 1) if n < 370 else {'sure': True, 'first': len(flat)}
        if o['sure']: o['bab'] = flat[o['first']]['bab']
        if o['sure'] and nx and nx['sure']: o['babs'] = sorted({p['bab'] for p in flat[o['first']:max(nx['first'], o['first'] + 1)]} - {0})
    json.dump(out, open(f'{D}/lesson_starts.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    for n, o in out.items():
        if o['sure']: print(n, o['was'], '->', o['page'], 'MOVED' if o.get('moved') else '', 'w', o['weight'], 't', o['t'], 'row', o.get('row', '-'), 'fit', o['fit'], 'in', o.get('inside', ''), 'babs', o.get('babs', ''), '|', o['text'][:38], '|', o['heard'][:38])
        else: print(n, o['was'], 'UNSURE', o['heard'])
    print('only the title was recognised:', [n for n, o in out.items() if o.get('title_only')])
    ok = [o for o in out.values() if o['sure']]; print(len(out), 'lessons,', len(ok), 'sure,', sum('line' in o for o in ok), 'with a line,', sum('moved' in o for o in ok), 'moved')
