"""Draws every sprite, tile and background of Emberhook. Original art, no outside assets."""
import math, random, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / 'assets/img'
OUT.mkdir(parents=True, exist_ok=True)

def rgb(h, a=255):
    h = h.lstrip('#'); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (a,)

def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)

def outline(im, col):
    """One pixel dark outline round a sprite."""
    a = im.getchannel('A'); w, h = im.size; src = a.load(); out = im.copy(); px = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y] == 0 and any(0 <= x+i < w and 0 <= y+j < h and src[x+i, y+j] > 200 for i, j in ((1,0),(-1,0),(0,1),(0,-1))):
                px[x, y] = col
    return out

def limb(d, x, y, a1, l1, a2, l2, w, c1, c2):
    """Two-part limb; angles in degrees, 0 is straight down, positive is forward."""
    kx, ky = x + math.sin(math.radians(a1))*l1, y + math.cos(math.radians(a1))*l1
    ex, ey = kx + math.sin(math.radians(a2))*l2, ky + math.cos(math.radians(a2))*l2
    d.line([(x, y), (kx, ky)], fill=c1, width=w); d.line([(kx, ky), (ex, ey)], fill=c2, width=w)
    return ex, ey

INK = rgb('150d1c')

# ---------------------------------------------------------------- hero, 48x40, feet at y=36
def hero(p):
    im = Image.new('RGBA', (48, 40)); d = ImageDraw.Draw(im)
    coat, coat2, lite = rgb('2f3e5c'), rgb('1f2a42'), rgb('56719b')
    skin, hair, glow = rgb('f0c39a'), rgb('e8e4da'), rgb('ffb347')
    cx, hip = 24 + p.get('dx', 0), 26 + p.get('dy', 0); lean = p.get('lean', 0)
    sx, sy = cx + lean, hip - 9
    bl, fl = p['back'], p['front']
    # far arm and leg
    limb(d, sx, sy+2, *p['barm'][:1], 4, p['barm'][1], 4, 2, coat2, rgb('c79a75'))
    ex, ey = limb(d, cx-1, hip, bl[0], 5, bl[1], 5, 3, coat2, coat2); d.rectangle([ex-1, ey-1, ex+2, ey], fill=rgb('3b2430'))
    ex, ey = limb(d, cx+1, hip, fl[0], 5, fl[1], 5, 3, coat, coat); d.rectangle([ex-1, ey-1, ex+2, ey], fill=rgb('5a3440'))
    # coat with flared tail
    t = p.get('tail', 0)
    d.polygon([(sx-4, sy), (sx+4, sy), (cx+4, hip+1), (cx-3-t, hip+4), (cx-6-t, hip+3)], fill=coat)
    d.line([(sx+3, sy+1), (cx+3, hip)], fill=lite); d.line([(sx-4, sy+1), (cx-5-t, hip+2)], fill=coat2)
    d.line([(cx-4, hip-2), (cx+4, hip-2)], fill=rgb('8a4b2f')); d.point((cx+2, hip-2), fill=glow)
    # head: pale hair, warm visor
    hx, hy = sx + lean*.4 + p.get('hx', 0), sy - 5
    d.ellipse([hx-5, hy-5, hx+4, hy+4], fill=hair); d.rectangle([hx, hy-1, hx+4, hy+3], fill=skin)
    d.polygon([(hx-6, hy-3), (hx+3, hy-7), (hx+5, hy-2), (hx-1, hy-1), (hx-5, hy+3)], fill=hair)
    d.line([(hx-4, hy-4), (hx+2, hy-6)], fill=rgb('ffffff')); d.line([(hx-5, hy+1), (hx-4, hy+3)], fill=rgb('b9b2ad'))
    d.line([(hx+1, hy), (hx+5, hy)], fill=glow); d.point((hx+4, hy), fill=rgb('fff3c4'))
    # near arm with hook gauntlet
    ax, ay = limb(d, sx+1, sy+2, p['arm'][0], 4, p['arm'][1], 5, 2, lite, lite)
    d.rectangle([ax-1, ay-1, ax+1, ay+1], fill=rgb('c65a2e')); d.point((ax, ay), fill=rgb('ffe08a'))
    if 'blade' in p:
        a = math.radians(p['blade']); L = 14
        d.line([(ax, ay), (ax+math.sin(a)*L, ay+math.cos(a)*L)], fill=rgb('ff9a3c'), width=2)
        d.line([(ax+math.sin(a)*3, ay+math.cos(a)*3), (ax+math.sin(a)*L, ay+math.cos(a)*L)], fill=rgb('fff1c0'))
    return outline(im, INK)

def pose(**k):
    b = dict(back=(-8, 0), front=(10, 0), arm=(12, 40), barm=(-14, 10)); b.update(k); return b

H = []
for dy, t in ((0,0),(0,1),(1,1),(1,0)):                                   # 0-3 idle
    H.append(pose(dy=dy, tail=t, back=(-14+dy*-6, 4+dy*8), front=(14+dy*8, -4-dy*6)))
for i in range(8):                                                        # 4-11 run
    a = i/8*2*math.pi; s, c = math.sin(a), math.cos(a)
    H.append(pose(dy=-abs(s)*1.6, lean=3, tail=4+s, front=(s*46, s*46-max(0, c)*62), back=(-s*46, -s*46-max(0, -c)*62), arm=(-s*46, -s*46+60), barm=(s*46, s*46+50)))
H += [pose(front=(58,-22), back=(-10,-34), arm=(150,140), barm=(-50,-20), dy=-1, tail=2),   # 12 rise
      pose(front=(34,-6), back=(-26,-46), arm=(96,120), barm=(-90,-60), dy=-1, tail=5),     # 13 fall
      pose(front=(72,60), back=(-66,-84), arm=(-70,-60), barm=(-60,-90), lean=8, dy=2, tail=7),  # 14 dash
      pose(front=(16,-20), back=(-6,-36), arm=(178,178), barm=(20,60), dy=-2, tail=1),       # 15 hang
      pose(front=(30,-10), back=(-40,-60), arm=(140,140), barm=(-20,0), lean=3, tail=6),     # 16 zip
      pose(front=(-20,10), back=(-50,-20), arm=(-60,-90), barm=(60,90), lean=-5, tail=-2)]   # 17 hurt
H += [pose(front=(30,0), back=(-26,-6), arm=(-130,-150), blade=-160, lean=1, barm=(30,60)),  # 18-20 slash A
      pose(front=(44,0), back=(-34,-14), arm=(90,90), blade=95, lean=5, dy=1, barm=(-50,-30), tail=4),
      pose(front=(46,2), back=(-36,-16), arm=(40,20), blade=30, lean=5, dy=1, barm=(-50,-30), tail=5),
      pose(front=(30,0), back=(-26,-6), arm=(20,-20), blade=-30, lean=2, barm=(30,60)),      # 21-23 slash B
      pose(front=(44,0), back=(-34,-14), arm=(85,95), blade=80, lean=5, dy=1, barm=(-50,-30), tail=4),
      pose(front=(46,2), back=(-36,-16), arm=(150,160), blade=165, lean=4, dy=1, barm=(-50,-30), tail=5),
      pose(front=(24,-10), back=(-20,-30), arm=(170,178), blade=180, dy=-1, tail=2),         # 24 up
      pose(front=(40,-40), back=(-30,-70), arm=(10,0), blade=0, dy=-2, tail=4)]              # 25 down

# ---------------------------------------------------------------- foes
def crawler(f):
    im = Image.new('RGBA', (32, 24)); d = ImageDraw.Draw(im); s = math.sin(f/4*2*math.pi)
    for i, x in enumerate((9, 14, 19, 23)):
        o = 2*math.sin(f/4*2*math.pi + i*1.7); d.line([(x, 16), (x+o, 21)], fill=rgb('6b4636'), width=2)
    d.pieslice([5, 6+s*.5, 27, 26+s*.5], 180, 360, fill=rgb('8c5a3c')); d.arc([5, 6+s*.5, 27, 26], 190, 300, fill=rgb('d79a62'))
    for x in (10, 15, 20): d.line([(x, 8), (x-1, 15)], fill=rgb('5e3a2c'))
    d.polygon([(13,7),(16,2),(18,7)], fill=rgb('e0b077')); d.polygon([(8,9),(9,5),(12,8)], fill=rgb('c08a58'))
    d.rectangle([23, 12, 28, 17], fill=rgb('5e3a2c')); d.rectangle([26, 13, 27, 14], fill=rgb('ff5a3c'))
    return outline(im, INK)

def flyer(f):
    im = Image.new('RGBA', (32, 24)); d = ImageDraw.Draw(im); w = (-7, -2, 6, 1)[f]
    for s in (-1, 1): d.polygon([(16+s*3, 11), (16+s*13, 10+w), (16+s*10, 14+w*.4), (16+s*4, 15)], fill=rgb('4c3f78')); d.line([(16+s*3, 11), (16+s*13, 10+w)], fill=rgb('9a86d6'))
    d.ellipse([11, 7, 21, 18], fill=rgb('6a57a5')); d.arc([11, 7, 21, 18], 190, 300, fill=rgb('b7a6ee'))
    d.ellipse([15, 10, 20, 15], fill=rgb('1c1230')); d.rectangle([17, 11, 18, 13], fill=rgb('6ff2ff'))
    d.line([(13, 18), (12, 21)], fill=rgb('4c3f78')); d.line([(18, 18), (19, 21)], fill=rgb('4c3f78'))
    return outline(im, INK)

def spitter(f):
    im = Image.new('RGBA', (32, 28)); d = ImageDraw.Draw(im); s = (0, 1, 2, -2)[f]
    d.polygon([(8, 27), (11, 18), (21, 18), (24, 27)], fill=rgb('2c5a4a')); d.line([(11, 18), (9, 26)], fill=rgb('4f9a78'))
    d.line([(16, 19), (15, 14)], fill=rgb('3b7a60'), width=4)
    d.ellipse([7-s*.5, 4+s*.5, 23+s*.5, 17], fill=rgb('4f9a78')); d.arc([7, 4, 23, 17], 180, 290, fill=rgb('a6ecb8'))
    d.ellipse([19, 7, 27+max(0,-s), 15], fill=rgb('3b7a60')); d.ellipse([22, 9, 27+max(0,-s), 13], fill=rgb('f3ff8a') if f >= 2 else rgb('163229'))
    d.rectangle([15, 8, 16, 9], fill=rgb('f3ff8a'))
    for x, y in ((10,9),(13,13)): d.point((x,y), fill=rgb('d5ffd0'))
    return outline(im, INK)

def knight(f):  # 0-3 walk, 4 wind-up, 5 lunge
    im = Image.new('RGBA', (56, 36)); d = ImageDraw.Draw(im); s = math.sin(f/4*2*math.pi) if f < 4 else 0
    cx = 26 + (3 if f == 5 else (-3 if f == 4 else 0)); steel, lite, dark = rgb('5c5f73'), rgb('a3a9c4'), rgb('393a4c')
    limb(d, cx-2, 24, -s*28 - (20 if f == 5 else 0), 5, -s*20, 5, 3, dark, dark); limb(d, cx+2, 24, s*28 + (26 if f == 5 else 0), 5, s*20, 5, 3, steel, steel)
    d.polygon([(cx-7, 12), (cx+6, 12), (cx+5, 25), (cx-6, 25)], fill=steel); d.line([(cx+4, 13), (cx+3, 24)], fill=lite)
    d.polygon([(cx-7, 12), (cx-11, 27), (cx-5, 24)], fill=rgb('7c2437')); d.ellipse([cx-9, 10, cx-2, 17], fill=dark); d.arc([cx-9, 10, cx-2, 17], 180, 300, fill=lite)
    d.polygon([(cx-3, 12), (cx-4, 5), (cx, 2), (cx+5, 4), (cx+5, 12)], fill=lite); d.line([(cx+1, 8), (cx+6, 8)], fill=rgb('ff5a3c')); d.line([(cx-3, 4), (cx-8, 1)], fill=rgb('c03a48'), width=2)
    y = 17 if f != 4 else 14; x0 = cx + (4 if f != 4 else -9)
    d.line([(x0-4, y), (x0+(19 if f != 4 else 16), y)], fill=rgb('8a6a4a'), width=2); tip = x0+(19 if f != 4 else 16)
    d.polygon([(tip, y-2), (tip+7, y), (tip, y+3)], fill=rgb('ffe9b0') if f >= 4 else lite)
    return outline(im, INK)

# ---------------------------------------------------------------- bosses, 96x80, feet at y=74
def warden(f):  # 0-3 idle/walk, 4 tell, 5 charge, 6 air, 7 swipe, 8 stun
    im = Image.new('RGBA', (96, 80)); d = ImageDraw.Draw(im); s = math.sin(f/4*2*math.pi) if f < 4 else 0
    rust, lite, dark, hot = rgb('9a4e2c'), rgb('e09a5a'), rgb('5a2c22'), rgb('ffd36b')
    dy = {4: 4, 6: -4, 8: 6}.get(f, abs(s)); lean = {4: -5, 5: 9, 7: 6, 8: 4}.get(f, 0); cx = 46
    for x, k in ((cx-9, -s), (cx+9, s)):
        a = k*16 + (20 if f == 6 else 0); ex, ey = limb(d, x, 52+dy*.6, a, 9, -a, 11-dy*.6, 8, dark, rust); d.rectangle([ex-6, 69, ex+7, 74], fill=dark); d.line([(ex-5, 69), (ex+6, 69)], fill=lite)
    arm = {4: (-150, -140), 5: (70, 60), 6: (128, 112), 7: (80, 88), 8: (10, 0)}.get(f, (-14-s*10, 10)); barm = {6: (-128, -112), 8: (-10, 0)}.get(f, (-20+s*10, 6))
    bx, by = limb(d, cx-15+lean, 28+dy, barm[0], 14, barm[1], 13, 7, dark, dark); d.ellipse([bx-6, by-6, bx+6, by+6], fill=dark)
    d.polygon([(cx-19+lean, 22+dy), (cx+19+lean, 22+dy), (cx+13, 54+dy*.6), (cx-13, 54+dy*.6)], fill=rust)
    d.polygon([(cx+8+lean, 23+dy), (cx+18+lean, 23+dy), (cx+13, 52+dy*.6)], fill=mix(rust, lite, .4)); d.line([(cx-18+lean, 23+dy), (cx+18+lean, 23+dy)], fill=lite, width=2)
    d.ellipse([cx-8+lean*.6, 31+dy, cx+8+lean*.6, 47+dy], fill=dark); c = rgb('63d6ff') if f == 8 else hot; d.ellipse([cx-5+lean*.6, 34+dy, cx+5+lean*.6, 44+dy], fill=c); d.ellipse([cx-2+lean*.6, 36+dy, cx+2+lean*.6, 40+dy], fill=rgb('fffbe0'))
    for x in (-14, -5, 5, 14): d.point((cx+x+lean, 27+dy), fill=hot)
    d.rectangle([cx-7+lean*1.4, 9+dy, cx+9+lean*1.4, 22+dy], fill=dark); d.polygon([(cx-9+lean*1.4, 10+dy), (cx+1+lean*1.4, 3+dy), (cx+11+lean*1.4, 10+dy)], fill=lite)
    d.rectangle([cx+1+lean*1.4, 14+dy, cx+9+lean*1.4, 16+dy], fill=rgb('63d6ff') if f == 8 else rgb('ff5a3c'))
    for x in (-24, 12): d.ellipse([cx+x+lean, 17+dy, cx+x+12+lean, 30+dy], fill=rust); d.arc([cx+x+lean, 17+dy, cx+x+12+lean, 30+dy], 180, 320, fill=lite)
    n = 8 if f in (5, 7) else 13; ax, ay = limb(d, cx+17+lean, 28+dy, arm[0], n, arm[1], n, 7, rust, lite); d.ellipse([ax-8, ay-8, ax+8, ay+8], fill=rust); d.arc([ax-8, ay-8, ax+8, ay+8], 180, 320, fill=lite); d.rectangle([ax-3, ay-3, ax+3, ay+3], fill=hot if f in (4,5,7) else dark)
    return outline(im, INK)

def maw(f):  # 0-3 float, 4 tell, 5 sweep
    im = Image.new('RGBA', (96, 80)); d = ImageDraw.Draw(im); s = math.sin(f/4*2*math.pi); body, lite, dark = rgb('1f6f78'), rgb('7ff0d8'), rgb('123c4a'); cx, cy = 48, 34 + (s if f < 4 else 0)
    for i in range(7):
        x = cx-21+i*7; pts = [(x, cy+10)]
        for k in range(1, 6): pts.append((x + math.sin(k*1.1+f*1.57+i)*(2+k*.7) - (k*4 if f == 5 else 0), cy+10+k*(3 if f == 5 else 5)))
        d.line(pts, fill=dark if i % 2 else body, width=3); d.point(pts[-1], fill=lite)
    d.ellipse([cx-26, cy-22, cx+26, cy+18], fill=body); d.chord([cx-26, cy-22, cx+26, cy+18], 200, 330, fill=mix(body, lite, .25)); d.arc([cx-24, cy-20, cx+24, cy+16], 195, 300, fill=lite, width=2)
    o = {4: 9, 5: 7}.get(f, 3); d.ellipse([cx-3, cy-2-o*.4, cx+25, cy+8+o], fill=rgb('0d1f2b')); d.ellipse([cx+4, cy+1, cx+19, cy+5+o], fill=rgb('ff7a5c') if o > 3 else rgb('5a2434'))
    for i in range(5): x = cx+1+i*5; d.polygon([(x, cy-1-o*.2), (x+4, cy-1-o*.2), (x+2, cy+4)], fill=rgb('f2f7e0')); d.polygon([(x, cy+7+o*.8), (x+4, cy+7+o*.8), (x+2, cy+3+o*.6)], fill=rgb('d6e3c4'))
    for x, y, r in ((-12,-8,4),(-3,-13,3),(8,-12,3)): d.ellipse([cx+x-r, cy+y-r, cx+x+r, cy+y+r], fill=rgb('f7ff9a')); d.rectangle([cx+x, cy+y-1, cx+x+1, cy+y+1], fill=INK)
    for x, y in ((-18,2),(-14,9),(-20,-6)): d.ellipse([cx+x, cy+y, cx+x+3, cy+y+3], fill=lite)
    return outline(im, INK)

def kindler(f):  # 0-3 idle, 4 tell, 5 slash, 6 cast, 7 tired
    im = Image.new('RGBA', (96, 80)); d = ImageDraw.Draw(im); s = math.sin(f/4*2*math.pi) if f < 4 else 0; cx = 48; lean = {4: -4, 5: 10, 7: 5}.get(f, 0); dy = {7: 6, 5: 3}.get(f, s*.6)
    robe, red, gold, hot = rgb('2a1830'), rgb('a3223f'), rgb('ffcf6e'), rgb('ff7a2f')
    for i in range(5): x = cx-10+i*5; d.polygon([(x-3, 60), (x+4, 60), (x-1-lean*1.2+math.sin(f*1.5+i)*2, 74)], fill=red if i % 2 else robe)
    d.polygon([(cx-6+lean, 35+dy), (cx+6+lean, 35+dy), (cx+11, 63), (cx-12, 63)], fill=robe); d.polygon([(cx+1+lean, 35+dy), (cx+5+lean, 35+dy), (cx+6, 63), (cx, 63)], fill=red); d.line([(cx+lean, 36+dy), (cx-1, 62)], fill=gold)
    d.polygon([(cx-6+lean, 36+dy), (cx-20-lean, 58+s*3), (cx-24-lean, 68-s*2), (cx-9, 60)], fill=red); d.line([(cx-6+lean, 36+dy), (cx-22-lean, 62)], fill=hot)
    for a in range(-60, 61, 30):  # crown of flame
        r = 13 + (a % 60 == 0)*4 + s; hx, hy = cx+lean*1.3, 28+dy; d.polygon([(hx-3, hy-3), (hx+3, hy-3), (hx+math.sin(math.radians(a))*r, hy-math.cos(math.radians(a))*r)], fill=gold if a % 60 == 0 else hot)
    hx, hy = cx+lean*1.3, 28+dy; d.ellipse([hx-6, hy-6, hx+6, hy+7], fill=rgb('f3e8d8')); d.polygon([(hx+1, hy), (hx+6, hy-2), (hx+5, hy+1)], fill=INK); d.rectangle([hx+3, hy-1, hx+4, hy], fill=hot); d.line([(hx-5, hy+1), (hx-3, hy+6)], fill=rgb('b9a79a'))
    aa, bl = {4: ((-120,-140), -110), 5: ((86,90), 92), 6: ((165,175), 180), 7: ((20,10), 12)}.get(f, ((30,60), 150)); ax, ay = limb(d, cx+5+lean, 38+dy, aa[0], 7, aa[1], 7, 3, robe, gold); r = math.radians(bl); L = 28 if f in (4,5,6) else 22
    d.line([(ax, ay), (ax+math.sin(r)*L, ay+math.cos(r)*L)], fill=hot, width=4); d.line([(ax, ay), (ax+math.sin(r)*L, ay+math.cos(r)*L)], fill=rgb('fff2c2'), width=1)
    return outline(im, INK)

def elder(f):
    im = Image.new('RGBA', (32, 40)); d = ImageDraw.Draw(im); s = f % 2
    d.polygon([(10, 38), (12, 17+s), (21, 17+s), (24, 38)], fill=rgb('6b5a3a')); d.polygon([(17, 18+s), (21, 18+s), (22, 38), (18, 38)], fill=rgb('8f7a4c')); d.line([(12, 27), (22, 27)], fill=rgb('d08b3e'))
    d.ellipse([11, 8+s, 22, 19+s], fill=rgb('4b3e2b')); d.rectangle([16, 12+s, 21, 17+s], fill=rgb('e2b48a')); d.polygon([(15, 16+s), (22, 16+s), (19, 25+s)], fill=rgb('e9e6de')); d.point((19, 13+s), fill=INK)
    d.line([(26, 12), (26, 38)], fill=rgb('8a5a3a'), width=2); d.line([(26, 12), (29, 15)], fill=rgb('8a5a3a')); d.rectangle([27, 16, 31, 21], fill=rgb('ffc861')); d.rectangle([28, 17, 30, 19], fill=rgb('fff6cf'))
    return outline(im, INK)

def items():
    im = Image.new('RGBA', (24*6, 24)); d = ImageDraw.Draw(im)
    d.polygon([(12,3),(17,11),(13,21),(8,13)], fill=rgb('7fd8ff')); d.polygon([(12,3),(17,11),(12,12)], fill=rgb('dff7ff')); d.polygon([(8,13),(12,12),(13,21)], fill=rgb('3f8fd0'))
    x = 24; d.ellipse([x+4,5,x+12,13], fill=rgb('ff5a5f')); d.ellipse([x+11,5,x+19,13], fill=rgb('ff5a5f')); d.polygon([(x+4,10),(x+19,10),(x+12,20)], fill=rgb('ff5a5f')); d.rectangle([x+7,7,x+9,9], fill=rgb('ffd3cc')); d.line([(x+12,20),(x+18,12)], fill=rgb('b32a45'))
    x = 48; [d.polygon([(x+2+i*6,5),(x+8+i*6,12),(x+2+i*6,19),(x+5+i*6,12)], fill=rgb(c)) for i, c in enumerate(('7a4dff','b18cff','f0e6ff'))]
    x = 72; d.polygon([(x+12,2),(x+18,11),(x+17,18),(x+12,21),(x+7,18),(x+6,11)], fill=rgb('ff7a2f')); d.polygon([(x+12,9),(x+15,14),(x+14,19),(x+10,19),(x+9,14)], fill=rgb('ffe08a'))
    x = 96; d.ellipse([x+4,4,x+19,19], outline=rgb('7a4a24'), width=4); d.arc([x+4,4,x+19,19], 180, 320, fill=rgb('ffd98a'), width=2); d.rectangle([x+10,1,x+13,5], fill=rgb('7a4a24'))
    x = 120; d.polygon([(x+3,20),(x+5,15),(x+19,15),(x+21,20)], fill=rgb('5b5566')); d.line([(x+5,15),(x+19,15)], fill=rgb('a7a0b8')); d.line([(x+7,14),(x+16,10)], fill=rgb('6b4226'), width=3); d.line([(x+17,14),(x+8,10)], fill=rgb('8a5a34'), width=3)
    return outline(im, INK)

# ---------------------------------------------------------------- tiles. 8 per row, 16px, one 128x96 block per area
PAL = [dict(b='4a3340', m='6d4a4c', l='b9805c', h='ecbd7e', d='2a1c2c', g='d98b4a'),
       dict(b='21404a', m='2f5f66', l='4f9a8f', h='a3e6c4', d='10222f', g='6fcf97'),
       dict(b='3a1c30', m='5c2a3c', l='a8433f', h='ff9a5a', d='1d0f20', g='ff7a3c')]

def tiles(area):
    P = {k: rgb(v) for k, v in PAL[area].items()}; R = random.Random(40+area); im = Image.new('RGBA', (256, 96)); px = im.load()
    def cell(n): return (n % 16)*16, (n // 16)*16
    # 0-15: solid by open sides (1 up, 2 right, 4 down, 8 left); 16-31 same, other wear
    for v in range(2):
        for m in range(16):
            ox, oy = cell(v*16+m); d = ImageDraw.Draw(im); d.rectangle([ox, oy, ox+15, oy+15], fill=P['b'] if m else P['d'])
            c1, c2 = (P['b'], P['d']) if m else (mix(P['d'], P['b'], .35), P['d'])
            rows = ((0,7,0),(8,15,5+v*3)) if area != 1 else ((0,15,0),)
            for y1, y2, off in rows:  # masonry, or riveted plates in the works
                for x in range(-16+off, 16, 11 if area != 1 else 16):
                    a, b = max(0, x), min(15, x+(9 if area != 1 else 14))
                    if a <= b:
                        d.rectangle([ox+a, oy+y1, ox+b, oy+y2-1], fill=c1 if R.random() < .7 else mix(c1, c2, .3)); d.line([(ox+a, oy+y2), (ox+b, oy+y2)], fill=c2)
                        if m: d.line([(ox+a, oy+y1), (ox+b, oy+y1)], fill=mix(c1, P['m'], .6))
            if area == 1:
                for x, y in ((2,2),(12,2),(2,12),(12,12)): px[ox+x, oy+y] = P['m'] if m else c1
            for _ in range(5): px[ox+R.randrange(16), oy+R.randrange(16)] = mix(c1, P['m'], .5) if m else c1
            if m & 4: d.rectangle([ox, oy+13, ox+15, oy+15], fill=P['d']); [d.point((ox+x, oy+12), fill=P['d']) for x in range(0, 16, 2)]
            if m & 8: d.rectangle([ox, oy, ox+1, oy+15], fill=P['m']); d.line([(ox, oy), (ox, oy+15)], fill=mix(P['m'], P['l'], .5))
            if m & 2: d.rectangle([ox+14, oy, ox+15, oy+15], fill=P['m']); d.line([(ox+15, oy), (ox+15, oy+15)], fill=mix(P['m'], P['l'], .3))
            if m & 1:
                d.rectangle([ox, oy, ox+15, oy+4], fill=P['m']); d.rectangle([ox, oy, ox+15, oy+1], fill=P['l']); d.line([(ox, oy), (ox+15, oy)], fill=P['h'])
                for x in range(16):
                    if R.random() < .45: d.line([(ox+x, oy+5), (ox+x, oy+5+R.randrange(3))], fill=P['m'])
    d = ImageDraw.Draw(im)
    ox, oy = cell(32); d.rectangle([ox, oy, ox+15, oy+3], fill=P['l']); d.line([(ox, oy), (ox+15, oy)], fill=P['h']); d.line([(ox, oy+4), (ox+15, oy+4)], fill=P['d']); d.rectangle([ox+2, oy+4, ox+3, oy+7], fill=P['m']); d.rectangle([ox+12, oy+4, ox+13, oy+7], fill=P['m'])
    ox, oy = cell(33); [d.polygon([(ox+x, oy+15), (ox+x+2, oy+5+(i%2)*2), (ox+x+4, oy+15)], fill=rgb('b9bccb')) or d.line([(ox+x+2, oy+5+(i%2)*2), (ox+x+3, oy+14)], fill=rgb('6a6c80')) for i, x in enumerate((0,4,8,11))]
    for f in range(4):  # 34-37 liquid surface
        ox, oy = cell(34+f); a, b = (rgb('5fe06a', 235), rgb('1f7a55', 225)) if area < 2 else (rgb('ffd15a', 255), rgb('e0442a', 245))
        for x in range(16):
            top = 5 + round(1.4*math.sin((x/16+f/4)*2*math.pi)); d.line([(ox+x, oy+top), (ox+x, oy+15)], fill=b); d.line([(ox+x, oy+top), (ox+x, oy+top+1)], fill=a)
        px[ox+(3+f*3)%16, oy+10] = a; px[ox+(11+f*2)%16, oy+13] = a
    for f in range(4):  # 38-41 curtain
        ox, oy = cell(38+f)
        for y in range(16):
            o = round(2*math.sin((y/16+f/4)*2*math.pi)); d.line([(ox+3+o, oy+y), (ox+12+o, oy+y)], fill=rgb('8a4dff', 110)); px[ox+3+o, oy+y] = rgb('d9b8ff'); px[ox+12+o, oy+y] = rgb('d9b8ff'); px[ox+7-o, oy+y] = rgb('ffffff', 220)
    ox, oy = cell(42); d.rectangle([ox, oy, ox+15, oy+15], fill=P['m']); [d.line(l, fill=P['d'], width=w) for l, w in (([(ox+2,oy),(ox+7,oy+6),(ox+4,oy+11),(ox+9,oy+15)],2),([(ox+7,oy+6),(ox+14,oy+4)],1),([(ox+6,oy+9),(ox+15,oy+12)],1))]; d.line([(ox+3,oy),(ox+8,oy+6)], fill=rgb('ff8a3c')); d.rectangle([ox,oy,ox+15,oy], fill=P['l'])
    ox, oy = cell(43); d.rectangle([ox+2, oy, ox+13, oy+15], fill=rgb('6b2434')); [d.line([(ox+x, oy), (ox+x, oy+15)], fill=c) for x, c in ((2,rgb('ff7a5c')),(7,rgb('ff7a5c')),(13,rgb('3a1220')))]; d.rectangle([ox+4, oy+6, ox+11, oy+9], fill=rgb('ffb067'))
    # 48-55 floor growth, 56-63 hanging things
    for i in range(8):
        ox, oy = cell(48+i)
        for _ in range(3+i % 4):
            x = R.randrange(1, 15); h = R.randrange(3, 10); s = R.choice((-1, 0, 1)); d.line([(ox+x, oy+15), (ox+min(15, max(0, x+s*2)), oy+15-h)], fill=P['g'] if R.random() < .5 else P['l'])
        if i == 2: d.rectangle([ox+4, oy+10, ox+11, oy+15], fill=P['m']); d.line([(ox+4, oy+10), (ox+11, oy+10)], fill=P['h'])
        if i == 5: d.ellipse([ox+5, oy+9, ox+12, oy+15], fill=rgb('d8cdb8')); d.rectangle([ox+8, oy+11, ox+9, oy+12], fill=INK)
        ox, oy = cell(56+i)
        for _ in range(2+i % 3):
            x = R.randrange(1, 15); h = R.randrange(5, 16); [d.point((ox+x+(y//3) % 2, oy+y), fill=P['m'] if y % 4 else P['g']) for y in range(h)]
        if i in (1, 6): [d.ellipse([ox+6, oy+y, ox+9, oy+y+4], outline=P['l']) for y in range(0, 15, 4)]
    return im

# ---------------------------------------------------------------- parallax backgrounds 512x270
SKY = [('2b1a3a', '8a3f4d', 'f0a05a'), ('07161f', '10404a', '2f8a80'), ('12081c', '4a1530', 'd0482f')]

def sky(a):
    im = Image.new('RGBA', (512, 270)); px = im.load(); c = [rgb(x) for x in SKY[a]]; R = random.Random(a)
    B = ((0,8,2,10),(12,4,14,6),(3,11,1,9),(15,7,13,5))
    for y in range(270):
        for x in range(512):
            t = min(1, max(0, y/270 + (B[y % 4][x % 4]/16-.5)*.07)); t = round(t*15)/15; px[x, y] = mix(c[0], c[1], t/.62) if t < .62 else mix(c[1], c[2], (t-.62)/.38)
    d = ImageDraw.Draw(im)
    if a != 1:
        for _ in range(60): px[R.randrange(512), R.randrange(110)] = mix(c[0], rgb('fff0d0'), R.random())
        x, y, r = (350, 118, 36) if a == 0 else (170, 90, 26); s = rgb('ffd690') if a == 0 else rgb('ff6a3c')
        for k in range(4, 0, -1): g = Image.new('RGBA', im.size); ImageDraw.Draw(g).ellipse([x-r-k*9, y-r-k*9, x+r+k*9, y+r+k*9], fill=s[:3]+(20,)); im.alpha_composite(g)
        d.ellipse([x-r, y-r, x+r, y+r], fill=s)
        for k in range(5): d.rectangle([x-r, y+8+k*6, x+r, y+8+k*6+k//2], fill=mix(c[1], c[2], .35))
    else:
        for _ in range(9):
            x = R.randrange(512); g = Image.new('RGBA', im.size); ImageDraw.Draw(g).polygon([(x, 0), (x+18, 0), (x-60, 270), (x-110, 270)], fill=rgb('7ff0d8')[:3]+(13,)); im.alpha_composite(g)
    return im

def far(a, depth):
    """Seamless silhouettes: ruined towers, pipe works or spires."""
    im = Image.new('RGBA', (512, 270)); R = random.Random(a*10+depth); c = [rgb(x) for x in SKY[a]]; col = mix(mix(c[1], c[2], .3), rgb('0c0814'), (.35, .68)[depth]); lite = mix(col, c[2], .35); win = mix(c[2], rgb('fff0b0'), .5)
    tile = Image.new('RGBA', (1024, 270)); d = ImageDraw.Draw(tile); x = 0; base = 270
    while x < 512:
        w = R.randrange(26, 64); h = R.randrange(70, 190) - depth*30
        for o in (0, 512, -512):
            X, y = x+o, base-h
            if a == 1:
                d.rectangle([X, y, X+w*.7, base], fill=col); d.line([(X, y), (X, base)], fill=lite); d.ellipse([X, y-w*.2, X+w*.7, y+w*.2], fill=col)
                d.rectangle([X-10, y+30, X+w+20, y+38], fill=col); d.line([(X-10, y+30), (X+w+20, y+30)], fill=lite)
                for k in range(3): d.rectangle([X+w*.2, y+52+k*22, X+w*.35, y+58+k*22], fill=win if (k+w) % 3 == 0 else lite)
            elif a == 0:
                d.polygon([(X, base), (X, y+w*.3), (X+w*.25, y), (X+w*.4, y+w*.22), (X+w*.7, y+w*.08), (X+w, y+w*.5), (X+w, base)], fill=col); d.line([(X, y+w*.3), (X, base)], fill=lite)
                for k in range(5):
                    for j in range(2):
                        if (k*7+j*3+w) % 4 == 0: d.rectangle([X+6+j*14, y+30+k*18, X+10+j*14, y+37+k*18], fill=win if (k+j+w) % 5 == 0 else lite)
                if w > 52: d.line([(X+w*.5, y), (X+w*.5+22, y-26)], fill=col, width=3); d.line([(X+w*.5+22, y-26), (X+w*.5+22, y-6)], fill=col)
            else:
                d.polygon([(X, base), (X+w*.2, y+40), (X+w*.4, y-24), (X+w*.6, y+40), (X+w*.85, base)], fill=col); d.line([(X+w*.4, y-24), (X+w*.2, y+40)], fill=lite)
                d.rectangle([X+w*.33, y+46, X+w*.47, y+58], fill=win); d.arc([X-20, y+60, X+w*.4, y+130], 180, 360, fill=col, width=5)
        x += w + R.randrange(4, 26)
    if a == 0 and depth == 0:  # fallen giant, the landmark of the ruins
        d.ellipse([210, 96, 292, 180], fill=col); d.rectangle([224, 160, 280, 270], fill=col); d.arc([210, 96, 292, 180], 170, 290, fill=lite, width=2); d.ellipse([262, 126, 276, 138], fill=win); d.line([(224, 150), (180, 270)], fill=col, width=16)
    im.paste(tile.crop((0, 0, 512, 270)), (0, 0)); return im

def sheet(name, frames):
    w, h = frames[0].size; im = Image.new('RGBA', (w*len(frames), h)); [im.paste(f, (i*w, 0)) for i, f in enumerate(frames)]; im.save(OUT/f'{name}.png', optimize=True)

def glow():
    im = Image.new('RGBA', (128, 128)); px = im.load()
    for y in range(128):
        for x in range(128):
            r = math.hypot(x-63.5, y-63.5)/64; px[x, y] = (255, 255, 255, int(255*max(0, 1-r)**2))
    return im

def glyphs():
    im = Image.new('RGBA', (96, 24)); d = ImageDraw.Draw(im); w = rgb('fff4dc'); s = rgb('c9b8a8')
    d.polygon([(12,3),(20,12),(15,12),(15,20),(9,20),(9,12),(4,12)], fill=w)
    x = 24; d.line([(x+7,16),(x+19,4)], fill=w, width=3); d.line([(x+8,17),(x+20,5)], fill=s); d.line([(x+5,11),(x+12,18)], fill=w, width=2); d.line([(x+4,19),(x+7,16)], fill=w, width=3)
    x = 48; d.arc([x+6,8,x+18,20], -20, 200, fill=w, width=3); d.line([(x+17,3),(x+17,13)], fill=w, width=2); d.polygon([(x+4,14),(x+10,14),(x+5,8)], fill=w); d.rectangle([x+15,2,x+20,5], fill=w)
    x = 72; [d.line([(x+4+i*6,5),(x+10+i*6,12),(x+4+i*6,19)], fill=w, width=3) for i in range(2)]
    return im

FONT = {'E':'11111 10000 11110 10000 10000 10000 11111','M':'10001 11011 10101 10101 10001 10001 10001','B':'11110 10001 11110 10001 10001 10001 11110','R':'11110 10001 10001 11110 10100 10010 10001','H':'10001 10001 11111 10001 10001 10001 10001','O':'01110 10001 10001 10001 10001 10001 01110','K':'10001 10010 11100 10100 10010 10001 10001'}
def logo():
    c = 5; im = Image.new('RGBA', (9*6*c+20, 7*c+30)); d = ImageDraw.Draw(im); w = 'EMBERHOOK'
    for dx, dy, pal in ((0, 4, ('5a1c2a',)*2), (0, 0, ('fff0b8', 'ff6a2e'))):
        for i, ch in enumerate(w):
            for y, row in enumerate(FONT[ch].split()):
                for x, on in enumerate(row):
                    if on == '1': X, Y = 10+(i*6+x)*c+dx, 12+y*c+dy; d.rectangle([X, Y, X+c-1, Y+c-1], fill=mix(rgb(pal[0]), rgb(pal[1]), y/6))
    X = 10+8*6*c; d.line([(X, 12+7*c+3), (X-46, 12+7*c+3), (X-52, 12+7*c-1)], fill=rgb('ffb347'), width=2)  # hook tail
    return outline(im, INK)

JOBS = {
    'hero': lambda: sheet('hero', [hero(p) for p in H]),
    'foes': lambda: [sheet('crawler', [crawler(i) for i in range(4)]), sheet('flyer', [flyer(i) for i in range(4)]), sheet('spitter', [spitter(i) for i in range(4)]), sheet('knight', [knight(i) for i in range(6)])],
    'boss': lambda: [sheet('boss0', [warden(i) for i in range(9)]), sheet('boss1', [maw(i) for i in range(6)]), sheet('boss2', [kindler(i) for i in range(8)]), sheet('elder', [elder(i) for i in range(2)]), items().save(OUT/'items.png'), glow().save(OUT/'glow.png'), glyphs().save(OUT/'glyphs.png'), logo().save(OUT/'logo.png')],
    'tiles': lambda: [tiles(a).save(OUT/f'tiles{a}.png', optimize=True) for a in range(3)],
    'bg': lambda: [(sky(a).save(OUT/f'sky{a}.png', optimize=True), far(a, 0).save(OUT/f'far{a}.png', optimize=True), far(a, 1).save(OUT/f'near{a}.png', optimize=True)) for a in range(3)],
}
if __name__ == '__main__':
    for j in sys.argv[1:] or JOBS: JOBS[j]()
