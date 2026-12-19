"""Where a passage stands on the scanned page: finds the printed lines of a page and lays the
text of the book (same edition) over them."""
import json, os, re
import numpy as np
import pymupdf
HERE = os.path.dirname(os.path.abspath(__file__))
PDF = os.path.join(HERE, '../../app/assets/kitab/riyad.pdf')
M = os.environ.get('RIYAD_MEDIA', 'C:/Users/Admin/Music/رياض الصالحين')

def norm(s):
    s = re.sub('[\u064b-\u065f\u0670\u0640]', '', s)
    s = re.sub('[أإآٱ]', 'ا', s).replace('ى', 'ي').replace('ة', 'ه').replace('ؤ', 'و').replace('ئ', 'ي')
    return re.sub(r'\s+', ' ', re.sub('[^ء-ي ]', ' ', s)).strip()

def paragraphs():
    """Page -> [(starts a new line, title, text)], without the footnotes."""
    out = {}
    for line in open(f'{M}/data/shamela_2348.jsonl', encoding='utf-8'):
        e = json.loads(line)
        if not e['page'].isdigit() or e['page'] == '0': continue
        at = int(e['page'])
        for i, para in enumerate(x for x in e['text'].split('\n') if not re.match(r'\s*\([٠-٩]+\)\s', x)):
            parts = re.split(r'⦗([٠-٩0-9]+)⦘', para)
            title = bool(re.match(r'\[?[٠-٩]+ ?- ?باب|\[?كتاب', parts[0])) or (i == 1 and not re.match(r'[٠-٩]|(قال|وعن|عن)', re.sub('[\u064b-\u0652]', '', parts[0])) and out.get(at, [(0, False, '')])[-1][1])
            out.setdefault(at, []).append((True, title, parts[0]))
            for n, t in zip(parts[1::2], parts[2::2]):
                at = int(n); out.setdefault(at, []).append((False, False, t))
    return out

_doc = None
def lines(page):
    """The printed lines of a page: (top, bottom, left, right) as shares of the page, header and footnotes left out."""
    global _doc
    _doc = _doc or pymupdf.open(PDF)
    pix = _doc[page - 1].get_pixmap(dpi=150, colorspace=pymupdf.csGRAY)
    a = np.frombuffer(pix.samples, np.uint8).reshape(pix.height, pix.stride)[:, :pix.width] < 140
    H, W = a.shape
    a[:, :int(W * .03)] = 0; a[:, int(W * .97):] = 0
    ink = a.sum(1).astype(float)
    # a long thin rule: under the header, and above the footnotes
    run = np.array([max((len(x) for x in bytes(r.astype(np.uint8)).split(b'\0')), default=0) for r in a])
    rules = [y for y in range(H) if run[y] > W * .17]
    top = max([y for y in rules if y < H * .2], default=int(H * .05)); foot = min([y for y in rules if y > H * .3], default=int(H * .95))
    body = np.convolve(ink[top + 6:foot - 4], np.ones(5) / 5, 'same'); base = top + 6
    # lines repeat at an even distance
    s = body - body.mean(); ac = np.correlate(s, s, 'full')[len(s) - 1:]
    lo, hi = int(H * .018), int(H * .05); pitch = lo + int(np.argmax(ac[lo:hi]))
    k = np.hanning(max(5, int(pitch * .9) | 1)); sm = np.convolve(body, k / k.sum(), 'same')
    peaks = [y for y in range(1, len(sm) - 1) if sm[y] >= sm[y - 1] and sm[y] > sm[y + 1] and sm[y] > sm.max() * .12]
    keep = []
    for y in peaks:
        if keep and y - keep[-1] < pitch * .6:
            if sm[y] > sm[keep[-1]]: keep[-1] = y
        else: keep.append(y)
    res = []
    for y in keep:
        t, b = max(top, base + y - pitch // 2), min(foot, base + y + pitch // 2); xs = np.flatnonzero(a[t:b].sum(0))
        if len(xs) and xs[-1] - xs[0] > W * .04: res.append((t / H, b / H, xs[0] / W, xs[-1] / W))
    return res

def width(text):
    """Printed width in letters; the prayer is one small sign."""
    s = re.sub(r'-?\s*صلى الله عليه وسلم\s*-?', 'صلعم', re.sub('[\u064b-\u065f\u0670]', '', text))
    return len(s) + .01

def layout(paras, ls):
    """First printed line of every paragraph, and how well it fits. New paragraphs are
    indented in print, their last lines are seldom full, and the amount of text must agree."""
    n, m = len(paras), len(ls)
    if not n or m < n: return None, None
    right = np.array([r for *_, r in ls]); left = np.array([l for *_, l, _ in ls])
    edge, near = np.percentile(right, 85), np.percentile(left, 15); full = edge - near
    size = right - left; w = np.array([width(t) for *_, t in paras])
    per = w.sum() / size.sum(); cum = np.r_[0, np.cumsum(size)]
    indent = edge - right > full * .012
    INF = 1e9; cost = np.full((n + 1, m + 1), INF); back = np.zeros((n + 1, m + 1), int); cost[0, 0] = 0
    ind = np.r_[0, np.cumsum(indent)]
    for i in range(1, n + 1):
        new = paras[i - 1][0]
        for j in range(i, m + 1):
            for k in range(i - 1, j):
                if cost[i - 1, k] >= INF: continue
                c = cost[i - 1, k] + (((cum[j] - cum[k]) * per - w[i - 1]) / (per * full)) ** 2
                if not paras[i - 1][1]:
                    c += 2 * (new and not indent[k]) + 1.5 * (ind[j] - ind[min(k + 1, j)])   # indented lines inside
                if i < n and left[j - 1] - near < full * .05: c += .8                        # its last line is full
                if c < cost[i, j]: cost[i, j], back[i, j] = c, k
    if cost[n, m] >= INF: return None, None
    starts, j = [], m
    for i in range(n, 0, -1): j = int(back[i, j]); starts.append(j)
    return starts[::-1], float(cost[n, m] / n)

def place(page, words, paras=None):
    """Where [words], heard on [page], stand: (index of the paragraph, its first line, the line itself, the lines, fit)."""
    paras = paras or paragraphs(); ps = [p for p in paras[page] if norm(p[2])]; ls = lines(page)
    starts, fit = layout(ps, ls)
    if starts is None: return None
    g = lambda s: [s[i:i + 5] for i in range(len(s) - 4)]
    want = set(g(norm(words))); best = (0, 0, 0)
    for i, (_, title, t) in enumerate(ps):
        have = g(norm(t)); hit = [k for k, x in enumerate(have) if x in want]
        if len({have[k] for k in hit}) > best[0]: best = (len({have[k] for k in hit}), i, float(np.median(hit)) / max(1, len(have)))
    n, i, share = best
    if not n: return None
    end = starts[i + 1] if i + 1 < len(starts) else len(ls)
    return i, starts[i], min(end - 1, starts[i] + int(share * (end - starts[i]))), ls, fit, ps
