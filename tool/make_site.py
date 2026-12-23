"""Builds docs/ (GitHub Pages) from lib/legal.dart, so the site and app show the same policy."""
import html, re, shutil
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent; D = ROOT/'docs'; D.mkdir(exist_ok=True)
SITE = 'https://sameer348.github.io/Emberhook-/'; REPO = 'https://github.com/Sameer348/Emberhook-'
src = (ROOT/'lib/legal.dart').read_text()
def text(n): return re.search(rf"const {n} = '''\n(.*?)'''", src, re.S).group(1)
def page(title, desc, body, url=''):
    return f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{desc}">
<link rel="canonical" href="{SITE}{url}">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:image" content="{SITE}img/share.png">
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#120a18">
<link rel="icon" href="img/icon.png">
<link rel="stylesheet" href="style.css">
</head>
<body>
{body}
<footer><p><a href="./">Emberhook</a> <a href="privacy.html">Privacy Policy</a> <a href="terms.html">Terms</a> <a href="{REPO}">GitHub repository</a> <a href="{REPO}/issues">Support</a></p></footer>
</body>
</html>
'''
def legal(name, title, file):
    out = []
    for l in text(name).strip().split('\n'):
        if not l: continue
        e = html.escape(l[2:] if l.startswith('# ') else l, quote=False)
        e = e.replace('github.com/Sameer348/Emberhook-/issues', f'<a href="{REPO}/issues">github.com/Sameer348/Emberhook-/issues</a>')
        out.append(f'<h2>{e}</h2>' if l.startswith('# ') else f'<p>{e}</p>')
    more = f'<h2>Source</h2>\n<p>Game repository: <a href="{REPO}">{REPO}</a></p>'
    (D/file).write_text(page(f'{title} | Emberhook', f'{title} for the Emberhook game.', f'<main class="text">\n<p><a href="./">Back to Emberhook</a></p>\n<h1>{title}</h1>\n' + '\n'.join(out) + f'\n{more}\n</main>', file))
legal('privacyText', 'Privacy Policy', 'privacy.html'); legal('termsText', 'Terms of Service', 'terms.html')
def shot(n, alt): return f'<img src="img/{n}.jpg" width="1434" height="660" loading="lazy" alt="{alt}">'
(D/'index.html').write_text(page('Emberhook: Pixel Metroidvania', 'Swing by hookshot through a ruined pixel world. An offline metroidvania for Android and iOS with no ads and no data collection.', f'''<header class="hero">
<div class="layer sky"></div><div class="layer far"></div><div class="layer near"></div>
<div class="lead">
<h1><img src="img/logo.png" width="290" height="65" alt="Emberhook"></h1>
<p>The fire was taken up the spire. You have a hook, a blade, and a long way to climb.</p>
<p class="soon">Coming to Google Play and the App Store</p>
</div>
</header>
<main>
<section class="row"><div><h2>Hook anything that glows</h2><p>Fire your hookshot at iron rings, chain swings over spikes, or pull yourself straight into an enemy. A marker always shows what you will catch.</p></div>{shot('hook', 'The hero swinging on a hook line towards an iron ring at sunset')}</section>
<section class="row flip"><div><h2>Three bosses, no cheap shots</h2><p>The Rust Warden, the Sluice Maw and the Kindler all show their move before they strike. Read it, dodge it, answer it.</p></div>{shot('kindler', 'The Kindler raising five pillars of fire')}</section>
<section class="row"><div><h2>One world, many ways back</h2><p>19 linked rooms in 3 areas. New abilities open curtains and cracked walls you passed hours ago. Light hearths to travel between them.</p></div>{shot('dash', 'The hero dashing through a violet curtain in the flooded works')}</section>
<section class="strip">{shot('warden', 'The Rust Warden leaping')}{shot('hub', 'The hero resting by a fire beside an old man with a lantern')}{shot('maw', 'The Sluice Maw firing a ring of bolts')}{shot('map', 'The world map')}</section>
<section class="plain"><h2>Yours, offline</h2><p>No ads. No purchases. No account. No data collected. Your progress stays on your device. Read the <a href="privacy.html">Privacy Policy</a>.</p></section>
</main>'''))
(D/'style.css').write_text('''@font-face{font-family:Oswald;src:url(fonts/Oswald-Medium.ttf);font-weight:500;font-display:swap}
@font-face{font-family:Oswald;src:url(fonts/Oswald-SemiBold.ttf);font-weight:600;font-display:swap}
*{box-sizing:border-box}
body{margin:0;background:#120a18;color:#fff0d8;font:500 1.15rem/1.6 Oswald,system-ui,sans-serif;letter-spacing:.01em}
a{color:#ffb85c;text-underline-offset:.2em}a:hover{color:#ffe3ae}a:focus-visible{outline:3px solid #fff0d8;outline-offset:3px}
h1,h2{font-weight:600;line-height:1.15;margin:0 0 .5em;text-wrap:balance}h2{font-size:clamp(1.7rem,4vw,2.6rem)}
img{display:block;max-width:100%;height:auto}
.hero{position:relative;min-height:min(86vh,760px);display:grid;place-items:center;text-align:center;overflow:hidden;background:#2b1a3a}
.layer{position:absolute;inset:0;background-repeat:repeat-x;background-position:0 100%;background-size:auto 100%;image-rendering:pixelated}
.sky{background-image:url(img/sky0.png);background-size:cover}.far{background-image:url(img/far0.png)}.near{background-image:url(img/near0.png);bottom:-12%}
.hero:after{content:"";position:absolute;inset:0;background:linear-gradient(#120a1855,#120a1822 50%,#120a18)}
.lead{position:relative;z-index:1;padding:2rem 1.25rem;max-width:42rem}.lead img{width:min(86vw,600px);image-rendering:pixelated;margin:auto}
.lead p{font-size:clamp(1.15rem,2.6vw,1.5rem);margin:.6rem auto;text-shadow:0 2px 8px #120a18}
.soon{display:inline-block;background:#ffb85c;color:#120a18;padding:.5rem 1.2rem;text-shadow:none!important}
main{max-width:1160px;margin:auto;padding:clamp(2rem,6vw,5rem) 1.25rem}
.row{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1.7fr);gap:clamp(1.25rem,4vw,3.5rem);align-items:center;margin-bottom:clamp(3rem,8vw,6rem)}
.flip{grid-template-columns:minmax(0,1.7fr) minmax(0,1fr)}.flip>div{order:2}.row p,.plain p{max-width:38rem;color:#e6d3c8;margin:0}.row img,.strip img{border:2px solid #5a3a4a}
.strip{display:grid;grid-template-columns:1fr 1fr;gap:1rem;margin-bottom:clamp(3rem,8vw,6rem)}
.text{max-width:44rem}.text h2{font-size:1.4rem;color:#ffb85c;margin:1.8em 0 .3em}.text p{margin:.3em 0;overflow-wrap:anywhere}
footer{border-top:2px solid #5a3a4a;padding:1.5rem 1.25rem;text-align:center}footer a{display:inline-block;padding:.5rem .7rem}
@media(max-width:760px){.row,.flip,.strip{grid-template-columns:minmax(0,1fr)}.flip>div{order:0}}
@media(prefers-reduced-motion:no-preference){.far{animation:d 160s linear infinite}.near{animation:d 90s linear infinite}@keyframes d{to{background-position:-1500px 100%}}}
''')
(D/'fonts').mkdir(exist_ok=True)
for f in ('Oswald-Medium.ttf', 'Oswald-SemiBold.ttf', 'OFL.txt'): shutil.copy(ROOT/'assets/fonts'/f, D/'fonts'/f)
(D/'.nojekyll').write_text('')
