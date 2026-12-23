"""Captions the rendered shots and draws the feature graphic. Usage: make_store_art.py SHOTS_DIR [phone|ipad|play|feature|web]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import make_art as A
ROOT = Path(__file__).resolve().parent.parent; SRC = Path(sys.argv[1]); OUT = ROOT/'store'
SHOTS = [('hook', 'Swing across a ruined world'), ('warden', 'Bosses that hit back'), ('fight', 'Fast, sharp swordplay'), ('dash', 'Learn to dash, open new paths'), ('kindler', 'Face the Kindler'), ('hub', 'Rest by the fire'), ('maw', 'Cut bullets out of the air'), ('map', 'One connected world')]
def font(n): return ImageFont.truetype(str(ROOT/'assets/fonts/Oswald-SemiBold.ttf'), n)

def framed(kind):
    d = OUT/{'phone': 'ios-iphone-6.9', 'ipad': 'ios-ipad-13', 'play': 'play-phone'}[kind]; d.mkdir(parents=True, exist_ok=True)
    for i, (n, cap) in enumerate(SHOTS):
        s = Image.open(SRC/kind/f'{n}.png').convert('RGB'); w, h = s.size
        im = Image.new('RGB', (w, h)); g = ImageDraw.Draw(im); a, b = (A.rgb(x) for x in (A.SKY[(0, 0, 0, 1, 2, 0, 1, 1)[i]][:2]))
        for y in range(h): g.line([(0, y), (w, y)], fill=A.mix(a, b, y/h)[:3])
        k = .83; sw, sh = int(w*k), int(h*k); x, y = (w-sw)//2, h-sh-int(h*.02); e = max(4, h//200)
        g.rectangle([x-e, y-e, x+sw+e-1, y+sh+e-1], fill=(255, 184, 92)); im.paste(s.resize((sw, sh), Image.LANCZOS), (x, y))
        f = font(int(h*.085)); g.text((w/2, (y-e)/2), cap, font=f, anchor='mm', fill=(255, 240, 216)); im.save(d/f'{i+1}-{n}.png', optimize=True)

def feature():
    im = Image.new('RGBA', (512, 250)); I = lambda n: Image.open(ROOT/f'assets/img/{n}.png').convert('RGBA')
    for n, y in (('sky0', -14), ('far0', -10), ('near0', 22)): t = I(n); im.paste(t, (0, y), t)
    im = im.resize((1024, 500), 0); d = ImageDraw.Draw(im)
    def glow(x, y, r, c, o):
        g = I('glow').resize((r*2, r*2)); t = Image.new('RGBA', g.size, c+(0,)); t.putalpha(g.getchannel('A').point(lambda v: int(v*o))); im.alpha_composite(t, (max(0, x-r), max(0, y-r)), (max(0, r-x), max(0, r-y)))
    glow(880, 110, 150, (255, 184, 92), .8); glow(660, 330, 200, (255, 150, 70), .5)
    d.line([(694, 296), (880, 118)], fill=(74, 42, 28), width=10); d.line([(694, 296), (880, 118)], fill=(255, 192, 90), width=4)
    pts = [(648, 318), (612, 326), (580, 316), (548, 332), (516, 326)]
    for w, c in ((20, A.INK), (12, A.rgb('ff7a2f'))): d.line(pts, fill=c, width=w, joint='curve')
    ring = I('items').crop((96, 0, 120, 24)).resize((96, 96), 0); im.alpha_composite(ring, (832, 66))
    h = I('hero').crop((48*16, 0, 48*17, 40)).resize((288, 240), 0); im.alpha_composite(h, (528, 214))
    l = I('logo'); l = l.resize((int(l.width*1.75), int(l.height*1.75)), 0); im.alpha_composite(l, (36, 120))
    d.text((56, 250), 'PIXEL METROIDVANIA', font=font(36), fill=(255, 240, 216)); d.text((56, 302), 'Offline. No ads. No data.', font=font(25), fill=(255, 210, 150))
    im.convert('RGB').save(OUT/'feature-graphic-1024x500.png', optimize=True)

def web():
    d = ROOT/'docs/img'; d.mkdir(parents=True, exist_ok=True)
    for n, _ in SHOTS: Image.open(SRC/'phone'/f'{n}.png').convert('RGB').resize((1434, 660), Image.LANCZOS).save(d/f'{n}.jpg', quality=84, optimize=True)
    for n in ('sky0', 'far0', 'near0', 'logo'): Image.open(ROOT/f'assets/img/{n}.png').save(d/f'{n}.png', optimize=True)
    Image.open(OUT/'icon-512.png').resize((192, 192), 0).save(d/'icon.png'); Image.open(OUT/'feature-graphic-1024x500.png').save(d/'share.png')
for j in sys.argv[2:]: {'feature': feature, 'web': web}.get(j, lambda: framed(j))()
