"""Draws the app icon at 64 px and writes every size both platforms need."""
import json, math
from pathlib import Path
from PIL import Image, ImageDraw
import make_art as A
ROOT = Path(__file__).resolve().parent.parent

def mark():
    """A gold hook cradling a flame, on 64x64, transparent."""
    im = Image.new('RGBA', (64, 64)); d = ImageDraw.Draw(im); r = A.rgb
    d.line([(42, 10), (42, 34)], fill=r('ffcf6e'), width=6); d.arc([16, 18, 45, 52], -5, 200, fill=r('ffcf6e'), width=6)
    d.polygon([(11, 38), (25, 38), (15, 24)], fill=r('ffcf6e')); d.line([(44, 10), (44, 34)], fill=r('c8762e'), width=2); d.arc([16, 18, 45, 52], 0, 110, fill=r('c8762e'), width=2)
    d.line([(40, 10), (40, 33)], fill=r('fff0c0')); d.line([(15, 27), (13, 36)], fill=r('fff0c0'))
    d.ellipse([36, 3, 48, 15], fill=r('ffcf6e')); d.ellipse([40, 7, 44, 11], fill=A.INK); d.arc([36, 3, 48, 15], 180, 300, fill=r('fff0c0'))
    for pts, c in (([(30,15),(37,28),(35,38),(30,41),(24,38),(22,30),(26,25)], 'ff5a2a'), ([(30,22),(34,31),(33,37),(30,39),(26,37),(25,31)], 'ff9a3c'), ([(30,29),(32,34),(31,38),(28,38),(27,34)], 'fff0b8')):
        d.polygon(pts, fill=r(c))
    return A.outline(im, A.INK)

def back():
    im = Image.new('RGBA', (64, 64)); d = ImageDraw.Draw(im); c = [A.rgb(x) for x in A.SKY[0]]
    for y in range(64): d.line([(0, y), (63, y)], fill=A.mix(c[0], c[1], min(1, y//4*4/40)) if y < 40 else A.mix(c[1], c[2], (y//4*4-40)/30))
    for k, t in ((29, .22), (24, .42), (19, .7)): d.ellipse([31-k, 30-k, 31+k, 30+k], fill=A.mix(c[1], A.rgb('ffb85c'), t))
    for x, h, w in ((0, 12, 9), (10, 7, 7), (18, 10, 8), (40, 8, 8), (49, 13, 7), (57, 9, 8)): d.polygon([(x, 64), (x, 64-h+2), (x+w//2, 64-h), (x+w, 64-h+3), (x+w, 64)], fill=A.rgb('2a1626'))
    return im

full = back(); full.alpha_composite(mark()); full = full.convert('RGB')
def at(img, n): return img.resize((max(1, -(-n//64))*64,)*2, 0).resize((n, n), Image.LANCZOS)
ios = ROOT/'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for i in json.loads((ios/'Contents.json').read_text())['images']:
    at(full, round(float(i['size'].split('x')[0])*int(i['scale'][0]))).save(ios/i['filename'])
res = ROOT/'android/app/src/main/res'
for name, k in (('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)):
    m = res/f'mipmap-{name}'; at(full, int(48*k)).save(m/'ic_launcher.png'); n = int(108*k)
    fg = Image.new('RGBA', (n, n)); s = int(n*.6); fg.alpha_composite(at(mark(), s), ((n-s)//2,)*2); fg.save(m/'ic_launcher_foreground.png'); at(back(), n).convert('RGB').save(m/'ic_launcher_background.png')
(res/'mipmap-anydpi-v26').mkdir(exist_ok=True)
(res/'mipmap-anydpi-v26/ic_launcher.xml').write_text('<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n    <background android:drawable="@mipmap/ic_launcher_background" />\n    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n</adaptive-icon>\n')
(ROOT/'store').mkdir(exist_ok=True); at(full, 512).save(ROOT/'store/icon-512.png'); at(full, 1024).save(ROOT/'store/icon-1024.png')
