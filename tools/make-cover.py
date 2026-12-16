# The cover, app/assets/brand/cover.webp.   py tools/make-cover.py
# The scan starts with a black-on-white title page: its own lettering is printed in cream on green cloth.
import os
import pypdfium2 as P
from PIL import Image, ImageDraw, ImageOps
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 480, 672
CREAM, CLOTH = (244, 232, 205), (24, 78, 60)
page = P.PdfDocument(ROOT + '/app/assets/kitab/riyad.pdf')[0]
im = page.render(scale=1400 / page.get_width()).to_pil().convert('RGB')
im = im.crop((int(.12 * im.width), int(.10 * im.height), int(.88 * im.width), int(.97 * im.height)))
out = Image.new('RGB', (W, H), CLOTH)
d = ImageDraw.Draw(out)
soft = tuple((a * 3 + b) // 4 for a, b in zip(CLOTH, CREAM))
line = tuple((a + b) // 2 for a, b in zip(CLOTH, CREAM))
d.rectangle((W - 26, 0, W, H), fill=tuple(int(c * .82) for c in CLOTH))  # spine on the right
d.rectangle((22, 22, W - 48, H - 22), outline=line, width=3)
d.rectangle((31, 31, W - 57, H - 31), outline=soft, width=1)
ink = ImageOps.invert(ImageOps.autocontrast(im.convert('L'), cutoff=1))
ink.thumbnail((W - 130, H - 120), Image.LANCZOS)
ink = ink.point(lambda v: 0 if v < 40 else min(255, int((v - 40) * 1.5)))
x, y = 22 + (W - 70 - ink.width) // 2, (H - ink.height) // 2
out.paste(Image.new('RGB', ink.size, CREAM), (x, y), ink)
out.save(ROOT + '/app/assets/brand/cover.webp', quality=82, method=6)
