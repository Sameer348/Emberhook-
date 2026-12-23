"""Synthesises every sound and music loop. Usage: make_audio.py [sfx|music0..music3]"""
import math, random, struct, sys, wave
from pathlib import Path
OUT = Path(__file__).resolve().parent.parent / 'assets/audio'; OUT.mkdir(parents=True, exist_ok=True)
SR = 22050; TAU = 2*math.pi

def save(name, s, peak=.85):
    m = max(1e-6, max(abs(v) for v in s)); k = peak/m*32767
    with wave.open(str(OUT/f'{name}.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(struct.pack(f'<{len(s)}h', *(int(v*k) for v in s)))

def tone(dur, f0, f1=None, kind='sin', decay=5, noise=0, att=.004, seed=1, cut=1.0):
    R = random.Random(seed); f1 = f1 or f0; n = int(dur*SR); ph = 0; lp = 0; out = []
    for i in range(n):
        t = i/n; ph += f0*(f1/f0)**t/SR; x = ph % 1
        v = {'sin': math.sin(TAU*x), 'sq': .6 if x < .5 else -.6, 'tri': 4*abs(x-.5)-1, 'saw': 1.4*x-.7}[kind]
        lp += cut*((v*(1-noise) + R.uniform(-1, 1)*noise) - lp); out.append(lp*math.exp(-decay*t)*min(1, i/SR/att)*min(1, (n-i)/60))
    return out

def add(*parts):
    n = max(int(o*SR)+len(p) for o, p, _ in parts); s = [0.0]*n
    for o, p, g in parts:
        k = int(o*SR)
        for i, v in enumerate(p): s[k+i] += v*g
    return s

def sfx():
    T = tone
    S = dict(
        jump=T(.16, 260, 520, 'tri', 4), land=T(.12, 140, 70, 'sin', 6, .4, cut=.3), slash=T(.16, 1800, 500, 'saw', 6, .85, cut=.45),
        hit=add((0, T(.14, 220, 70, 'sq', 6, .5, cut=.5), 1), (0, T(.05, 1500, 900, 'tri', 5), .5)),
        kill=add((0, T(.35, 300, 40, 'saw', 5, .6, cut=.35), 1), (.03, T(.2, 900, 1500, 'tri', 5), .3)),
        hook=add((0, T(.2, 700, 1500, 'saw', 3, .4, cut=.4), .7), (0, T(.06, 2400, 1200, 'sq', 5), .3)), latch=add((0, T(.12, 1300, 1250, 'tri', 7), .8), (0, T(.18, 1960, 1950, 'sin', 7), .5)),
        dash=T(.24, 500, 140, 'saw', 4, .8, cut=.25), hurt=add((0, T(.28, 330, 90, 'sq', 4, .3, cut=.4), 1), (0, T(.1, 90, 50, 'sin', 3), .8)),
        die=add(*[(i*.16, T(.4, f, f*.94, 'tri', 4), .7) for i, f in enumerate((440, 370, 311, 220))]),
        rest=add(*[(i*.08, T(.7, f, f, 'sin', 5), .5) for i, f in enumerate((294, 440, 587, 740))]), heal=add(*[(i*.05, T(.3, f, f, 'sin', 5), .5) for i, f in enumerate((587, 880))]),
        item=add(*[(i*.09, T(.6, f, f, 'tri', 5), .5) for i, f in enumerate((392, 523, 659, 784, 1047))]), charged=T(.3, 400, 900, 'tri', 2),
        burst=add((0, T(.6, 160, 35, 'saw', 5, .7, cut=.25), 1), (0, T(.3, 700, 200, 'tri', 5), .4)), rubble=T(.35, 180, 60, 'saw', 5, .9, cut=.2, seed=4),
        spit=T(.18, 300, 700, 'sq', 5, .2, cut=.4), clink=T(.12, 2300, 2200, 'tri', 7), lunge=T(.22, 300, 120, 'saw', 4, .7, cut=.3), tell=add((0, T(.1, 880, 880, 'tri', 3), .5), (.09, T(.16, 1175, 1175, 'tri', 4), .5)),
        cast=T(.35, 220, 800, 'tri', 3, .3), slam=add((0, T(.5, 110, 30, 'sin', 4), 1), (0, T(.4, 200, 60, 'saw', 6, .9, cut=.2), .7)), blink=T(.22, 1200, 300, 'sin', 4, .3),
        roar=add((0, T(.9, 95, 60, 'saw', 2.5, .45, cut=.2, att=.08), 1), (0, T(.9, 142, 85, 'sq', 3, .3, cut=.12, att=.08), .6)),
        bossdown=add((0, T(1.2, 130, 25, 'saw', 3, .7, cut=.2), 1), *[(.35+i*.12, T(.9, f, f, 'tri', 4), .4) for i, f in enumerate((392, 494, 587, 784))]),
        travel=add((0, T(.6, 200, 1200, 'sin', 2, .25), .7)), ui=T(.06, 900, 1100, 'tri', 5))
    for k, v in S.items(): save(k, v, .5 if k in ('ui', 'land', 'jump') else .8)

def hz(n): return 440*2**((n-69)/12)

# tempo, bars, chords (midi), arpeggio pattern, melody (step, note, length in 8ths)
M = [dict(bpm=84, ch=[(50,57,62,65),(46,53,58,62),(53,60,65,69),(48,55,60,64)]*2, arp=(0,2,3,2,1,2,3,2), mel=[(0,74,3),(3,72,1),(4,69,4),(8,70,3),(11,69,1),(12,65,4),(16,67,3),(19,69,1),(20,72,4),(24,67,6),(32,74,3),(35,77,1),(36,76,4),(40,74,2),(42,72,2),(44,70,4),(48,69,4),(52,72,4),(56,64,3),(59,65,1),(60,62,4)], drum=0),
     dict(bpm=76, ch=[(45,52,57,60),(41,48,57,60),(43,50,55,59),(40,47,55,59)]*2, arp=(0,3,1,3,2,3,1,3), mel=[(0,76,6),(8,72,4),(12,74,4),(16,71,6),(24,67,6),(32,76,4),(36,79,4),(40,77,6),(48,74,4),(52,71,4),(56,71,7)], drum=0),
     dict(bpm=100, ch=[(43,50,55,58),(39,46,55,58),(46,53,58,62),(42,50,57,60)]*2, arp=(0,1,2,3,2,1,2,3), mel=[(0,79,2),(2,77,2),(4,74,4),(8,75,3),(11,74,1),(12,70,4),(16,74,2),(18,77,2),(20,82,4),(24,81,6),(32,79,3),(35,82,1),(36,79,4),(40,75,4),(44,74,4),(48,70,4),(52,74,4),(56,78,7)], drum=1),
     dict(bpm=138, ch=[(40,47,52,55),(40,47,52,55),(36,43,52,55),(38,45,54,57)]*3, arp=(0,0,2,0,3,0,2,1), mel=[(0,76,2),(3,79,1),(4,78,2),(6,76,2),(8,71,4),(16,72,2),(18,76,2),(20,79,4),(24,78,4),(28,74,4),(32,83,2),(35,81,1),(36,79,2),(38,78,2),(40,76,6),(48,79,3),(51,78,1),(52,76,4),(56,74,4),(60,78,4),(64,76,4),(68,71,4),(72,79,4),(76,78,4),(80,84,4),(84,79,4),(88,81,4),(92,78,4)], drum=2)]

def music(k):
    m = M[k]; e = 30/m['bpm']; step = int(e*SR); total = step*8*len(m['ch']); s = [0.0]*total
    def put(at, dur, f, g, voice):
        n = int(dur*SR); w = f/SR
        for i in range(n):
            x = i*w; t = i/SR
            if voice == 'pad': v = (math.sin(TAU*x)+.5*math.sin(TAU*x*1.004)+.25*math.sin(TAU*x*2.003))*min(1, t/.35)*min(1, (n-i)/SR/.4)
            elif voice == 'pluck': v = (math.sin(TAU*x)+.4*math.sin(TAU*2*x)*math.exp(-9*t)+.2*math.sin(TAU*3*x)*math.exp(-14*t))*math.exp(-5*t)
            elif voice == 'bass': y = x % 1; v = (.8*math.sin(TAU*x)+.3*(4*abs(y-.5)-1))*min(1, t/.01)*math.exp(-1.6*t)*min(1, (n-i)/400)
            else: v = (math.sin(TAU*x+.25*min(1, t*2)*math.sin(TAU*5.2*t))+.3*math.sin(TAU*2*x))*min(1, t/.03)*min(1, (n-i)/SR/.12)*(.6+.4*math.exp(-3*t))
            s[(at+i) % total] += v*g     # wraps, so tails carry over the loop point
    for b, ch in enumerate(m['ch']):
        o = b*8*step
        if m['drum'] < 2:
            for n in ch[1:]: put(o, 8*e+.3, hz(n), .05, 'pad')
        for i, a in enumerate(m['arp']): put(o+i*step, .7 if m['drum'] < 2 else .3, hz(ch[a]+12), .11, 'pluck')
        for i in ((0,), (0, 3, 6), range(8))[m['drum']]: put(o+i*step, e*(7.5, 2.6, .95)[m['drum']], hz(ch[0]-(12 if ch[0] > 42 else 0)), .2, 'bass')
    for at, n, l in m['mel']: put(at*step, l*e, hz(n), .1, 'lead')
    if m['drum']:
        R = random.Random(3); kick = tone(.22, 130, 42, 'sin', 5); sn = tone(.16, 210, 160, 'tri', 5, .75, seed=2, cut=.6); hat = tone(.05, 6000, 6000, 'sin', 4, .95, seed=5)
        for i in range(8*len(m['ch'])):
            for d, on, g in ((kick, i % 8 in ((0, 4) if m['drum'] == 1 else (0, 3, 4)), .32), (sn, i % 8 in (2, 6) and m['drum'] == 2 or i % 8 == 4 and m['drum'] == 1, .2), (hat, True, .04)):
                if on:
                    for j, v in enumerate(d): s[(i*step+j) % total] += v*g
    d = int(e*3*SR); echo = s[:]
    for i in range(total): echo[i] += .28*s[i-d] + .1*s[i-2*d]
    save(f'music{k}', echo, .7)

for j in sys.argv[1:] or ['sfx', 'music0', 'music1', 'music2', 'music3']: sfx() if j == 'sfx' else music(int(j[-1]))
