"""Draws the world map: sixteen floating islands, the drifting islets and the sky. Usage: python3 tool/assets/gen_islands.py [name ...]"""
import io, math, os, random, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
IMG = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'images')

class Art:
    """Collects shapes and their gradients. Light comes from the upper left."""
    def __init__(s, seed=1): s.defs, s.body, s.n, s.r = [], [], 0, random.Random(seed)
    def add(s, x): s.body.append(x)
    def grad(s, stops, kind='v'):
        s.n += 1; st = ''.join(f'<stop offset="{i/(len(stops)-1):.2f}" stop-color="{c[0] if isinstance(c, tuple) else c}"' + (f' stop-opacity="{c[1]}"' if isinstance(c, tuple) else '') + '/>' for i, c in enumerate(stops))
        head = {'v': 'linearGradient id="g%d" x1="0" y1="0" x2="0" y2="1"', 'h': 'linearGradient id="g%d" x1="0" y1="0" x2="1" y2="0"', 'r': 'radialGradient id="g%d" cx=".36" cy=".28" r=".8"', 'c': 'radialGradient id="g%d"'}[kind] % s.n
        s.defs.append(f'<{head}>{st}</{head.split()[0]}>'); return f'url(#g{s.n})'
    def path(s, d, fill, stroke=None, w=0, extra=''): s.add(f'<path d="{d}" fill="{fill}"' + (f' stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"' if stroke else '') + f' {extra}/>')
    def line(s, d, c, w, o=1): s.path(d, 'none', c, w, f'opacity="{o}"')
    def circ(s, x, y, r, fill, extra=''): s.add(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{fill}" {extra}/>')
    def ell(s, x, y, rx, ry, fill, extra=''): s.add(f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{fill}" {extra}/>')
    def glow(s, x, y, r, c, o=.7): s.circ(x, y, r, s.grad([(c, o), (c, 0)], 'c'))
    def svg(s, w, h): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}"><defs>{"".join(s.defs)}<filter id="blur" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="9"/></filter></defs>{"".join(s.body)}</svg>'

    # Plants
    def leaves(s, x, y, r, c=('#b6ec3f', '#4fb52a', '#1f7a2a')):
        dark = s.grad([c[1], c[2]], 'r'); mid = s.grad([c[0], c[1], c[2]], 'r')
        for a in range(0, 360, 45): s.circ(x + math.cos(math.radians(a)) * r * .62, y + math.sin(math.radians(a)) * r * .5 + r * .1, r * .48, dark)
        for dx, dy, k in [(-.42, .02, .5), (.4, .06, .48), (0, .2, .5), (-.2, -.34, .5), (.24, -.3, .46)]: s.circ(x + dx * r, y + dy * r, r * k, mid)
        for dx, dy in [(-.5, -.16), (-.24, -.55), (.2, -.48), (.36, -.06), (-.05, .05)]: s.ell(x + dx * r, y + dy * r, r * .13, r * .07, '#efffa0', f'opacity=".6" transform="rotate(-30 {x+dx*r:.0f} {y+dy*r:.0f})"')
    def tree(s, x, y, h, c=('#b6ec3f', '#4fb52a', '#1f7a2a')):
        t = s.grad(['#c98042', '#7a3f1a'], 'h'); s.path(f'M{x-h*.07} {y}Q{x-h*.03} {y-h*.3} {x-h*.05} {y-h*.5}H{x+h*.05}Q{x+h*.04} {y-h*.3} {x+h*.09} {y}Z', t); s.line(f'M{x} {y-h*.35}L{x+h*.16} {y-h*.55}M{x} {y-h*.3}L{x-h*.16} {y-h*.5}', '#8a4a20', h * .035); s.leaves(x, y - h * .68, h * .36, c)
    def flower(s, x, y, r, c):
        f = s.grad(['#fff', c, c], 'c')
        for a in range(5): s.circ(x + math.sin(a * 1.2566) * r * .62, y - math.cos(a * 1.2566) * r * .62, r * .48, c, 'stroke="#00000022" stroke-width="1.5"')
        s.circ(x, y, r * .34, '#ffd21f', 'stroke="#c87a00" stroke-width="1.500"')
    def pine(s, x, y, h, snow=True, c=('#3fae8a', '#12604f')):
        s.add(f'<rect x="{x-h*.05}" y="{y-h*.16}" width="{h*.1}" height="{h*.16}" fill="#7a4522"/>'); f = s.grad(list(c), 'h')
        for i, (w, a, b) in enumerate([(.34, .12, .55), (.27, .36, .76), (.19, .6, 1)]):
            s.path(f'M{x} {y-h*b}L{x+h*w} {y-h*a}Q{x} {y-h*(a-.07)} {x-h*w} {y-h*a}Z', f)
            if snow: s.path(f'M{x} {y-h*b}L{x+h*w*.52} {y-h*(b-(b-a)*.52)}Q{x+h*w*.2} {y-h*(b-(b-a)*.38)} {x} {y-h*(b-(b-a)*.56)}Q{x-h*w*.3} {y-h*(b-(b-a)*.4)} {x-h*w*.52} {y-h*(b-(b-a)*.52)}Z', '#fff')
    # Things
    def crystal(s, x, y, w, h, a, c):
        s.add(f'<g transform="rotate({a} {x} {y})">'); s.path(f'M{x-w} {y}L{x-w} {y-h*.72}L{x-w*.1} {y-h}L{x-w*.1} {y}Z', c[0]); s.path(f'M{x-w*.1} {y}V{y-h}L{x+w} {y-h*.68}V{y}Z', c[2]); s.path(f'M{x-w*.55} {y}V{y-h*.7}L{x-w*.1} {y-h}L{x+w*.4} {y-h*.66}V{y}Z', c[1]); s.line(f'M{x-w*.55} {y-h*.1}V{y-h*.68}L{x-w*.1} {y-h*.94}', '#fff', 3, .75); s.add('</g>')
    def lolli(s, x, y, r, c, foot):
        s.line(f'M{x} {y}V{foot}', '#fff', r * .2); s.circ(x, y, r, s.grad([c[0], c[1]], 'r'), f'stroke="{c[1]}" stroke-width="3"')
        pts = [(x + math.cos(t * .35) * r * .034 * t, y + math.sin(t * .35) * r * .034 * t) for t in range(0, 27)]
        s.line('M' + 'L'.join(f'{a:.1f} {b:.1f}' for a, b in pts), '#fff', r * .17, .92); s.ell(x - r * .4, y - r * .5, r * .24, r * .13, '#fff', f'opacity=".8" transform="rotate(-35 {x-r*.4} {y-r*.5})"')
    def cane(s, x, y, h, flip=1):
        d = f'M{x} {y}V{y-h*.7}Q{x} {y-h} {x+flip*h*.22} {y-h}T{x+flip*h*.44} {y-h*.72}'; s.line(d, '#c8203a', h * .2); s.line(d, '#fff', h * .15); s.add(f'<path d="{d}" fill="none" stroke="#f0324a" stroke-width="{h*.15}" stroke-dasharray="{h*.1} {h*.12}"/>')
    def puff(s, x, y, k=1, o=1, tint='#d3e4fb'):
        f = s.grad(['#fff', '#fff', tint]); s.add(f'<g opacity="{o}" fill="{f}">' + ''.join(f'<circle cx="{x+a*k:.0f}" cy="{y+b*k:.0f}" r="{r*k:.0f}"/>' for a, b, r in [(-78, 6, 34), (-38, -20, 46), (16, -34, 56), (66, -8, 42), (100, 12, 26), (0, 12, 44)]) + '</g>')
    def rock(s, x, y, w, h, c=('#c4c8dc', '#8286a4', '#5a5d7c')):
        s.path(f'M{x-w} {y}Q{x-w} {y-h*.6} {x-w*.4} {y-h}H{x+w*.3}Q{x+w} {y-h*.6} {x+w} {y}Z', s.grad([c[0], c[1], c[2]], 'r'))
    def mushroom(s, x, y, h, c):
        s.path(f'M{x-h*.13} {y}Q{x-h*.05} {y-h*.3} {x-h*.12} {y-h*.55}H{x+h*.12}Q{x+h*.05} {y-h*.3} {x+h*.15} {y}Z', s.grad(['#fff8e4', '#dcb98a'], 'h')); s.path(f'M{x-h*.48} {y-h*.5}Q{x-h*.44} {y-h} {x} {y-h}T{x+h*.48} {y-h*.5}Q{x} {y-h*.38} {x-h*.48} {y-h*.5}Z', s.grad([c[0], c[1], c[2]], 'r'))
        for a, b, r in [(-.22, .66, .08), (.04, .82, .09), (.26, .64, .07), (.02, .58, .055)]: s.ell(x + a * h, y - b * h, r * h, r * h * .8, '#fff', 'opacity=".95"')
    def star(s, x, y, r, c='#fff6b0'): s.path('M' + 'L'.join(f'{x+(r if i%2==0 else r*.35)*math.sin(i*math.pi/4):.1f} {y-(r if i%2==0 else r*.35)*math.cos(i*math.pi/4):.1f}' for i in range(8)) + 'Z', c)
    def fall(s, x, y, w, h, o=1):
        s.path(f'M{x-w} {y}H{x+w}Q{x+w*1.1} {y+h*.6} {x+w*1.25} {y+h}H{x-w*1.25}Q{x-w*1.1} {y+h*.6} {x-w} {y}Z', s.grad([('#d8fbff', .98), ('#4fc4f8', .95), ('#a8ecff', .55), ('#ffffff', 0)]), None, 0, f'opacity="{o}"')
        for k in (-.5, .05, .55): s.line(f'M{x+w*k} {y+5}V{y+h*.72}', '#fff', w * .16, .6)
    def spire(s, x, y, w, h, c, body=('#fff0d4', '#dcae84')):
        s.add(f'<rect x="{x-w/2}" y="{y-h}" width="{w}" height="{h}" fill="{s.grad(list(body), "h")}"/>'); s.path(f'M{x-w*.72} {y-h}L{x} {y-h-w*1.7}L{x+w*.72} {y-h}Z', s.grad([c[0], c[1]], 'h')); s.path(f'M{x-w*.13} {y-h*.5}V{y-h*.68}Q{x} {y-h*.86} {x+w*.13} {y-h*.68}V{y-h*.5}Z', '#6a4a7a'); s.line(f'M{x} {y-h-w*1.7}V{y-h-w*2.15}', '#8a5a3a', 3); s.path(f'M{x} {y-h-w*2.15}L{x+w*.55} {y-h-w*1.95}L{x} {y-h-w*1.75}Z', c[0])

    def island(s, grass=('#b8ee3c', '#5cc02a', '#2f8f2a'), cx=320, cy=404, rx=276, bottom=626, soil=('#b57a4e', '#7a4a38', '#4a2f42')):
        """Rock hanging under a grassy top."""
        r = s.r; k = rx / 276; n = 11; xs = [cx - rx * .95 + i * rx * 1.9 / n for i in range(n + 1)]
        tones = [s.grad([soil[0], soil[1], soil[2]]), s.grad([soil[1], soil[1], soil[2]]), s.grad([soil[1], soil[2], soil[2]])]
        deep = lambda x: (bottom - cy) * (1 - abs((x - cx) / rx) ** 1.7)
        s.path('M' + 'L'.join(f'{x:.0f} {cy + 10 + deep(x) * .82:.0f}' for x in xs) + f'L{cx+rx*.97} {cy}H{cx-rx*.97}Z', soil[2])
        for i in range(n):
            a, b = xs[i], xs[i + 1]; m = (a + b) / 2 + r.uniform(-7, 7) * k; d = cy + 26 * k + deep(m) * r.uniform(.8, 1.02)
            s.path(f'M{a-7*k:.0f} {cy}L{a+2*k:.0f} {(cy+d)/2:.0f}L{m:.0f} {d:.0f}L{b-3*k:.0f} {(cy+d)/2+8:.0f}L{b+7*k:.0f} {cy}Z', tones[i % 3 if i < n * .6 else 1 + i % 2])
            s.path(f'M{a+6*k:.0f} {cy+18*k:.0f}L{m-3*k:.0f} {(cy+d)/2:.0f}L{m:.0f} {d-14*k:.0f}L{a+6*k:.0f} {(cy+d)/2-6:.0f}Z', '#ffd9a8', None, 0, 'opacity=".17"')
        edge = f'M{cx-rx} {cy}' ; x = cx - rx
        while x < cx + rx - 4:
            w = min(r.uniform(24, 40) * k, cx + rx - x); side = math.sqrt(max(0, 1 - ((x + w / 2 - cx) / rx) ** 2)); base = cy + 52 * k * side
            edge += f'Q{x+w*.5:.0f} {base + r.uniform(20, 44) * k:.0f} {x+w:.0f} {cy + 50 * k * math.sqrt(max(0, 1 - ((x + w - cx) / rx) ** 2)):.0f}'; x += w
        s.path(edge + f'Q{cx} {cy-20} {cx-rx} {cy}Z', s.grad([grass[1], grass[2]])); s.ell(cx, cy, rx, 56 * k, s.grad([grass[0], grass[1]])); s.ell(cx - rx * .2, cy - 12 * k, rx * .6, 26 * k, grass[0], 'opacity=".6" filter="url(#blur)"')

def garden(s):
    s.island(); s.tree(150, 408, 300); s.tree(496, 404, 236); s.leaves(420, 366, 44); s.leaves(252, 372, 40); s.leaves(560, 392, 40); s.rock(92, 420, 34, 34)
    for x, y, r, c in [(210, 404, 20, '#ff6fae'), (262, 416, 17, '#fff'), (310, 392, 20, '#b06bff'), (352, 416, 18, '#ff8a2e'), (400, 404, 20, '#fff'), (448, 424, 19, '#ff6fae'), (300, 354, 13, '#ffd84a'), (350, 362, 14, '#ff6fae'), (180, 434, 15, '#ffb02e'), (536, 432, 18, '#ff5a78'), (380, 342, 12, '#fff')]: s.line(f'M{x} {y}v{r*1.4}', '#2f8f2a', 4); s.flower(x, y, r, c)
def candy(s):
    s.island(); s.ell(320, 398, 226, 40, s.grad(['#ffd6ea', '#ff9ac8']))
    s.leaves(110, 396, 34, ('#ffc4e4', '#ff7ab8', '#d8408a')); s.leaves(540, 396, 36, ('#ffc4e4', '#ff7ab8', '#d8408a')); s.lolli(170, 186, 62, ('#ff7ac4', '#e01f80'), 396); s.lolli(486, 206, 56, ('#b88aff', '#6a2fd8'), 396)
    s.path('M224 400V250H416V400Z', s.grad(['#d88a4a', '#9a5020'], 'h')); s.path('M284 400V322Q284 282 320 282T356 322V400Z', '#5a2a12'); s.line('M284 398V322Q284 282 320 282T356 322V398', '#fff', 6)
    s.path('M186 268Q180 238 214 220L306 142Q320 132 334 142L426 220Q460 238 454 268Q440 288 424 268Q408 290 392 262L320 200L248 262Q232 290 216 268Q200 288 186 268Z', s.grad(['#fff', '#ffc0dc', '#ff8fc0']))
    for x, y, c in [(262, 214, '#ff4f93'), (300, 176, '#3fc8e8'), (346, 180, '#ffc21a'), (386, 222, '#8a4bf0'), (246, 330, '#ff4f93'), (394, 330, '#3fc8e8'), (246, 372, '#ffc21a'), (394, 372, '#ff4f93')]: s.circ(x, y, 9, c, 'stroke="#fff" stroke-width="3"')
    s.cane(122, 404, 120); s.cane(530, 408, 112, -1); s.lolli(212, 326, 34, ('#6fe4f0', '#1a9ac0'), 410); s.lolli(438, 334, 34, ('#ffc46a', '#f07a10'), 412)
def ocean(s):
    s.island(); s.rock(86, 408, 44, 74); s.rock(556, 408, 42, 66); s.leaves(70, 402, 34); s.leaves(576, 404, 34)
    s.path('M112 392Q96 70 320 66T528 392Q320 440 112 392Z', s.grad(['#6fdcff', '#1f8fe0', '#0b4fa8'])); s.path('M118 384Q220 350 320 372T522 384Q500 418 320 420T118 384Z', s.grad(['#ffe6a8', '#e8b060']))
    for x, c, k in [(186, '#ff8a3a', 1), (448, '#c45af0', 1), (250, '#ff5a8a', .6)]: s.line(f'M{x} 396v{-60*k}M{x} {396-24*k}l{-32*k} {-34*k}v{-26*k}M{x} {396-30*k}l{32*k} {-32*k}v{-34*k}M{x} {396-58*k}l{-13*k} {-34*k}M{x} {396-58*k}l{15*k} {-28*k}', c, 15 * k)
    s.path('M392 176Q432 140 472 176L502 154V204L472 184Q432 220 392 176Z', s.grad(['#ffa05a', '#f0405a']), '#b8203a', 3); s.circ(414, 172, 7, '#fff'); s.circ(413, 172, 3.6, '#1a1430')
    s.path('M198 236Q226 212 254 236L274 220V254L254 240Q226 262 198 236Z', s.grad(['#ffe25a', '#ffa01f']), '#c87a00', 3); s.circ(214, 233, 4, '#1a1430')
    for x, y, r in [(286, 140, 13), (330, 200, 9), (180, 180, 10), (360, 118, 8), (460, 250, 11), (300, 270, 7)]: s.circ(x, y, r, '#ffffff33', 'stroke="#d8f8ff" stroke-width="3"')
    s.line('M112 392Q96 70 320 66T528 392', '#d8f8ff', 9, .9); s.line('M146 262Q160 146 246 106', '#fff', 14, .7)
def cave(s):
    s.island(); s.leaves(70, 396, 40); s.leaves(566, 398, 42); s.path('M96 402L118 270L170 190L214 116L300 62L352 58L430 118L478 196L528 286L546 402Z', s.grad(['#a88ae0', '#6a4bb0', '#3f2a7a'], 'h'))
    for d, o in [('M118 270L214 116L240 210L176 300Z', .22), ('M300 62L352 58L330 150L240 210L214 116Z', .3), ('M170 190L214 116L300 62L240 130Z', .2)]: s.path(d, '#fff', None, 0, f'opacity="{o}"')
    for d in ['M430 118L478 196L420 240L330 150Z', 'M478 196L528 286L546 402L470 330L420 240Z']: s.path(d, '#1a0a4a', None, 0, 'opacity=".28"')
    s.path('M206 402Q196 220 320 194T436 402Z', s.grad(['#150a40', '#2a1a78', '#3a5ad8'])); s.ell(320, 398, 92, 17, s.grad(['#7af0ff', '#2a8ae0'])); s.line('M206 396Q196 220 320 194T436 396', '#8a6ae0', 7, .8); B, P, V = ('#d0fbff', '#5fd0f8', '#1f84d8'), ('#ffd0ff', '#f07af0', '#b030c8'), ('#e6d0ff', '#a878f8', '#6a34d0')
    for a in [(150, 410, 21, 146, -12, B), (112, 414, 17, 90, -28, V), (196, 414, 17, 88, 16, V), (482, 410, 22, 150, 10, P), (526, 414, 17, 92, 26, P), (438, 414, 17, 84, -14, V), (150, 206, 9, 40, -30, B), (486, 214, 9, 42, 26, B)]: s.crystal(*a)
def rainbow(s):
    s.island()
    for i, c in enumerate(['#ff5a5a', '#ff9a3a', '#ffe04a', '#5fd45a', '#4aa8ff', '#a870f0']): s.line(f'M{106+i*20} 384A{214-i*20} {262-i*20} 0 0 1 {534-i*20} 384', c, 21)
    s.path('M80 400Q170 266 290 340T560 398Q320 450 80 400Z', s.grad(['#c8f25a', '#4fb52a'])); s.path('M250 410Q400 280 566 402Q420 440 250 410Z', s.grad(['#a8e84a', '#3a9f2a'])); s.tree(214, 400, 130, ('#ffe86a', '#ffb01f', '#d87a00')); s.tree(436, 388, 140, ('#ffc46a', '#ff8a2e', '#c8500a')); s.puff(110, 384, .72); s.puff(540, 380, .72)
    for x, c in [(300, '#ff6fae'), (340, '#fff'), (376, '#b06bff'), (276, '#ffd84a')]: s.flower(x, 412, 13, c)
def clouds(s):
    s.island(('#ffffff', '#dfe9ff', '#a8bcf0'), soil=('#c8d4ff', '#98a6e8', '#6a74c8')); c = ('#ff9a4a', '#e0602a'); body = ('#fbf4ff', '#b8a8ea')
    s.spire(190, 390, 58, 150, ('#8a9aff', '#5a5fd8'), body); s.spire(450, 390, 58, 150, ('#8a9aff', '#5a5fd8'), body); s.spire(320, 390, 84, 186, c, body); s.spire(256, 390, 48, 116, ('#ffb8d8', '#e8609a'), body); s.spire(386, 390, 48, 116, ('#ffb8d8', '#e8609a'), body); s.path('M296 392V336Q320 300 344 336V392Z', '#6a4a9a')
    for a in [(120, 396, .9), (520, 398, .9), (232, 414, .7), (416, 416, .72), (320, 424, .6)]: s.puff(*a, 1, '#c4d0fa')
def forest(s):
    s.island(('#7ae08a', '#1f9a6a', '#0f5f4a')); c = ('#5fd8a0', '#1a8a6a', '#0c4a48'); s.tree(124, 402, 286, c); s.tree(518, 402, 280, c); s.tree(240, 380, 230, ('#4ab890', '#14705a', '#083a3a')); s.tree(410, 380, 236, ('#4ab890', '#14705a', '#083a3a')); s.glow(320, 330, 150, '#c8ffb0', .55)
    s.mushroom(320, 412, 180, ('#ff9aa8', '#f0304a', '#a80f34')); s.mushroom(206, 420, 96, ('#d8b0ff', '#8a4af0', '#4f1fa8')); s.mushroom(440, 420, 104, ('#ffd08a', '#ff8a1f', '#c04a00')); s.mushroom(520, 428, 58, ('#a0ecff', '#2fa8e8', '#1460b0'))
    for _ in range(16): x, y = s.r.uniform(110, 530), s.r.uniform(130, 380); s.glow(x, y, 15, '#f4ff8a', .9); s.circ(x, y, 3.4, '#ffffd0')
def frozen(s):
    s.island(('#ffffff', '#d4ecff', '#8ac0ee'), soil=('#a8c4e8', '#6a88c0', '#43568f'))
    for x, w, h in [(200, 150, 250), (440, 150, 230), (320, 170, 320)]: s.path(f'M{x-w} 392L{x} {392-h}L{x+w} 392Z', s.grad(['#a8c8f0', '#5a80c0'], 'h')); s.path(f'M{x} {392-h}L{x+w*.4} {392-h*.6}L{x+w*.14} {392-h*.68}L{x-w*.04} {392-h*.54}L{x-w*.2} {392-h*.68}L{x-w*.4} {392-h*.6}Z', '#fff')
    s.ell(320, 408, 180, 32, s.grad(['#d8f8ff', '#5fc0f0'])); s.ell(320, 406, 180, 30, 'none', 'stroke="#fff" stroke-width="6"'); s.line('M230 402l70 14M330 396l84 8M300 420l50 -6', '#fff', 5, .8); [s.pine(*a) for a in [(110, 408, 160), (176, 400, 110), (536, 408, 166), (470, 398, 108)]]
def starry(s):
    s.island(('#9a8af0', '#5a48c0', '#35288a'), soil=('#7a6ac0', '#4a3a90', '#2a1f60')); s.glow(320, 222, 218, '#6a5af0', .6); s.path('M214 400V282H426V400Z', s.grad(['#f4efff', '#a898e0'], 'h')); s.path('M206 288Q206 168 320 168T434 288Z', s.grad(['#b8a4ff', '#6a4ad8', '#4a2fa8'], 'r')); s.path('M306 176H352L342 288H312Z', '#1a1250')
    s.add('<g transform="rotate(34 330 220)">'); s.add(f'<rect x="306" y="86" width="50" height="142" rx="9" fill="{s.grad(["#ffe88a", "#f0a01f"], "h")}" stroke="#a85a00" stroke-width="4"/><rect x="299" y="76" width="64" height="24" rx="9" fill="#ffd24a" stroke="#a85a00" stroke-width="4"/>'); s.add('</g>'); s.path('M292 400V340Q320 306 348 340V400Z', '#4a2fa8'); s.add('<rect x="206" y="280" width="228" height="16" rx="8" fill="#ffc93c"/>')
    for x in (244, 396): s.circ(x, 344, 17, '#ffe88a', 'stroke="#6a4ad8" stroke-width="6"')
    c = ('#a8a0ff', '#5a50c8', '#2f2888'); s.tree(130, 406, 170, c); s.tree(516, 406, 180, c); [s.star(*a) for a in [(140, 130, 20), (220, 84, 13), (500, 110, 17), (560, 190, 12), (90, 210, 12), (440, 60, 11)]]
def lava(s):
    s.island(('#8a5a5a', '#5a3038', '#38182a'), soil=('#8a4a48', '#5a2838', '#30142a')); s.glow(320, 112, 110, '#ff7a1f', .9); s.path('M92 402Q210 330 262 126Q320 150 382 126Q430 330 548 402Q320 440 92 402Z', s.grad(['#a85a5a', '#6a2a3a', '#341428'], 'h')); f = s.grad(['#fff07a', '#ff9a1f', '#f0381a'])
    s.path('M262 126Q320 154 382 126L394 176Q382 214 370 176Q356 190 354 250Q342 330 330 252Q322 206 308 214Q298 286 284 214Q276 178 250 186Z', f); s.ell(322, 128, 61, 15, '#ffe86a'); s.path('M290 122Q276 70 312 26Q310 64 336 72Q338 48 360 36Q352 76 370 92Q374 112 352 124Z', f)
    for x, y, r in [(250, 74, 9), (404, 66, 11), (226, 116, 7), (430, 118, 7), (330, 14, 7)]: s.circ(x, y, r, '#ffb01f')
    s.path('M170 414Q250 384 320 404T480 410Q400 438 320 432T170 414Z', f); s.rock(130, 418, 34, 46, ('#8a6a78', '#4a2f44', '#281628')); s.rock(518, 420, 40, 54, ('#8a6a78', '#4a2f44', '#281628'))
def desert(s):
    s.island(('#ffe89a', '#f0b850', '#c47f2e'), soil=('#d89a58', '#a0623a', '#6a3a34')); s.glow(470, 120, 96, '#fff3a0', .95); s.circ(470, 120, 42, '#ffd84a')
    for x, h, w in [(436, 190, 140), (262, 290, 190)]:
        s.path(f'M{x-w} 402L{x} {402-h}L{x+w*.24} 402Z', s.grad(['#ffe49a', '#f0b04a'])); s.path(f'M{x} {402-h}L{x+w} 402H{x+w*.24}Z', s.grad(['#d88a38', '#a85f26']))
        for k in (.25, .42, .59, .76): s.line(f'M{x-w*k} {402-h*(1-k)}L{x+w*.24*k} {402-h*(1-k)}L{x+w*k} {402-h*(1-k)}', '#8a4a1a', 3, .35)
    s.path('M246 404V362Q262 344 280 362V404Z', '#6a3414'); g = s.grad(['#7ad86a', '#2a8a3a'], 'h')
    for x, k in [(114, 1), (532, 1.1)]: s.line(f'M{x} 416V{416-124*k}M{x} {416-50*k}h{-28*k}v{-34*k}M{x} {416-34*k}h{28*k}v{-46*k}', '#1f6a2e', 30 * k); s.line(f'M{x} 416V{416-124*k}M{x} {416-50*k}h{-28*k}v{-34*k}M{x} {416-34*k}h{28*k}v{-46*k}', '#4fbf4a', 22 * k); s.flower(x, 416 - 134 * k, 13, '#ff6fae')
def jungle(s):
    s.island(); st = ['#c8cca8', '#7f8a6a', '#4f5a48']
    for i, (w, y) in enumerate([(210, 400), (166, 336), (122, 272), (78, 208)]): s.add(f'<rect x="{320-w}" y="{y-66}" width="{w*2}" height="70" rx="8" fill="{s.grad(st, "h")}"/><rect x="{320-w-8}" y="{y-72}" width="{w*2+16}" height="18" rx="7" fill="{s.grad(["#8ad84a", "#4a9a2e"])}"/>')
    s.path('M286 142V112Q320 84 354 112V142Z', st[1]); s.fall(320, 146, 32, 268); s.ell(320, 412, 100, 18, s.grad(['#c8f8ff', '#3fb0ea'])); [s.leaves(*a) for a in [(118, 380, 58), (524, 380, 60), (176, 322, 34), (470, 318, 36), (232, 246, 24), (412, 246, 24)]]
    for x, f in [(80, 1), (560, -1)]:
        for a in (-70, -35, 0, 32): s.add(f'<path d="M{x} 420Q{x+f*20} 350 {x+f*8} 316Q{x-f*24} 356 {x} 420Z" fill="{s.grad(["#a8ec4a", "#1f8a3a"])}" transform="rotate({a*f} {x} 420)"/>')
    s.flower(196, 414, 18, '#ff5a8a'); s.flower(456, 416, 18, '#ffb02e')
def bay(s):
    s.island(('#ffe6b0', '#dcb070', '#9a7450')); s.glow(450, 120, 130, '#fff6c0', .8); s.circ(450, 120, 48, s.grad(['#fffbe0', '#ffe08a'], 'r')); s.circ(468, 108, 9, '#f0c870', 'opacity=".6"'); s.circ(438, 136, 6, '#f0c870', 'opacity=".6"')
    s.ell(350, 398, 212, 40, s.grad(['#4a8af0', '#1a3f9a'])); s.line('M300 392h60M330 408h90M410 388h60M260 414h50', '#c8e4ff', 5, .7); s.rock(196, 408, 78, 54); s.path('M160 372L172 160H222L234 372Z', '#fff'); [s.path(f'M{172-(y-160)*.057:.0f} {y}H{222+(y-160)*.057:.0f}L{222+(y-118)*.057:.0f} {y+42}H{172-(y-118)*.057:.0f}Z', '#f0384a') for y in (182, 264)]
    s.add(f'<rect x="174" y="118" width="46" height="42" rx="5" fill="#ffe86a" stroke="#4a3a6a" stroke-width="5"/>'); s.path('M164 120L197 84L230 120Z', '#f0384a'); s.glow(197, 138, 74, '#fff6a0', .85); s.path('M352 376H456Q446 408 426 408H380Q360 404 352 376Z', s.grad(['#ff9a5a', '#c84a2a'])); s.path('M402 370V262L340 364Z', '#fff'); s.path('M410 370V278L460 364Z', '#ffd8e0'); s.line('M406 376V254', '#7a4522', 6)
    s.line('M548 418Q562 330 536 262', '#8a5a34', 18); [s.path(f'M536 262Q{536+math.cos(a)*50:.0f} {262+math.sin(a)*50-34:.0f} {536+math.cos(a)*92:.0f} {262+math.sin(a)*70:.0f}Q{536+math.cos(a)*48:.0f} {262+math.sin(a)*44-8:.0f} 536 262Z', '#2fa85a') for a in (-2.9, -2.3, -1.2, -.4, .3, 2.7)]
def aurora(s):
    s.island(('#ffffff', '#cfeefa', '#7fc4d8'), soil=('#8ab4d0', '#4f7aa0', '#2f4a78'))
    s.add(f'<mask id="fade"><rect width="640" height="640" fill="{s.grad(["#000", "#fff", "#fff", "#fff", "#000"], "h")}"/></mask><g mask="url(#fade)">')
    for i, c in enumerate(['#5affc0', '#4ad8ff', '#c07aff']): s.add(f'<path d="M{60+i*30} {190-i*34}Q200 {60-i*14} 330 {150-i*30}T{590-i*20} {110-i*26}V{270-i*30}Q460 {200-i*20} 330 {290-i*30}T{60+i*30} {330-i*34}Z" fill="{s.grad([(c, .85), (c, .05)])}"/>')
    s.add('</g>')
    for x, w, h in [(180, 130, 210), (466, 130, 200), (320, 190, 318)]: s.path(f'M{x-w} 396L{x-w*.4} {396-h*.55}L{x} {396-h}L{x+w*.45} {396-h*.5}L{x+w} 396Z', s.grad(['#7ab0d8', '#33588f'], 'h')); s.path(f'M{x} {396-h}L{x+w*.36} {396-h*.6}L{x+w*.12} {396-h*.66}L{x} {396-h*.5}L{x-w*.16} {396-h*.64}L{x-w*.32} {396-h*.64}Z', '#fff')
    [s.pine(*a) for a in [(98, 412, 150), (164, 418, 110), (544, 412, 156), (474, 418, 112)]]; [s.star(*a) for a in [(110, 90, 12), (540, 60, 14), (420, 40, 10)]]
def dream(s):
    s.island(('#ffe4f6', '#f0b0e4', '#b878d0'), soil=('#e0a8e0', '#a878c8', '#6a4a9a'))
    def balloon(x, y, r, c):
        s.line(f'M{x-r*.5} {y+r*.8}L{x-r*.2} {y+r*1.55}M{x+r*.5} {y+r*.8}L{x+r*.2} {y+r*1.55}', '#8a5a3a', 3); s.path(f'M{x} {y+r*1.25}Q{x-r*1.1} {y+r*.5} {x-r} {y}A{r} {r} 0 0 1 {x+r} {y}Q{x+r*1.1} {y+r*.5} {x} {y+r*1.25}Z', s.grad([c[0], c[1]], 'r')); s.path(f'M{x} {y+r*1.25}Q{x-r*.5} {y+r*.4} {x-r*.42} {y}Q{x-r*.36} {y-r*.8} {x} {y-r}Q{x+r*.36} {y-r*.8} {x+r*.42} {y}Q{x+r*.5} {y+r*.4} {x} {y+r*1.25}Z', '#fff', None, 0, 'opacity=".55"'); s.add(f'<rect x="{x-r*.26}" y="{y+r*1.5}" width="{r*.52}" height="{r*.4}" rx="5" fill="#b8703a" stroke="#7a4522" stroke-width="3"/>')
    s.path('M412 78A78 78 0 1 0 474 214A66 66 0 1 1 412 78Z', s.grad(['#fff8c0', '#ffd04a']), '#e8a020', 3); balloon(210, 140, 74, ('#ffb0d4', '#f0508a')); balloon(530, 262, 40, ('#b8d0ff', '#5a7af0')); [s.puff(*a, 1, '#e8c8f8') for a in [(150, 384, 1), (490, 388, 1), (320, 372, 1.15), (236, 416, .7), (410, 418, .7)]]; [s.star(*a) for a in [(330, 70, 16), (90, 230, 13), (350, 230, 14), (560, 120, 13), (110, 90, 11)]]
def cosmic(s):
    s.island(('#c8a8ff', '#8a5ae8', '#4f2aa8'), soil=('#8a6ad0', '#4f3a98', '#281a60')); s.glow(320, 212, 208, '#8a4af0', .5); s.circ(490, 130, 56, s.grad(['#ffd8a0', '#f08a4a', '#a8406a'], 'r')); s.line('M404 156Q420 190 500 150T572 96', '#ffe8b0', 11); [s.ell(x, y, a, b, '#5f34b8', 'opacity=".7"') for x, y, a, b in [(150, 408, 40, 12), (480, 418, 46, 13), (400, 388, 20, 6)]]
    for f in (-1, 1): s.path(f'M{300+f*44} 306L{300+f*98} 384V404L{300+f*36} 372Z', s.grad(['#ff6a7a', '#c01f4a']))
    s.path('M268 392Q300 470 332 392Z', '#ffb01f'); s.path('M282 392Q300 436 318 392Z', '#fff3a0'); s.path('M250 380Q222 190 300 70Q378 190 350 380Z', s.grad(['#ffffff', '#e8ecff', '#a0a8d8'], 'h')); s.path('M264 158Q276 104 300 70Q324 104 336 158Q300 172 264 158Z', s.grad(['#ff8a9a', '#d8284f'], 'h')); s.circ(300, 224, 32, '#ffc93c'); s.circ(300, 224, 23, s.grad(['#a0ecff', '#2a7ae0'], 'r')); s.add('<rect x="258" y="372" width="84" height="20" rx="8" fill="#6a5a98"/>')
    B, P = ('#d0fbff', '#5fd0f8', '#1f84d8'), ('#ffd0ff', '#f07af0', '#b030c8'); s.crystal(126, 408, 15, 86, -12, P); s.crystal(156, 412, 11, 56, 12, B); s.crystal(540, 410, 15, 80, 12, B); [s.star(*a) for a in [(130, 130, 17), (190, 70, 12), (390, 60, 12), (100, 250, 12), (560, 250, 14)]]

WORLDS = dict(bubble_garden=garden, candy_valley=candy, ocean_splash=ocean, crystal_cave=cave, rainbow_hills=rainbow, cloud_kingdom=clouds, magic_forest=forest, frozen_lake=frozen, starry_sky=starry, lava_lagoon=lava, golden_desert=desert, emerald_jungle=jungle, moonlight_bay=bay, aurora_peak=aurora, dreamland=dream, cosmic_adventure=cosmic)

def islet(s, castle=False):
    s.island(cx=200, cy=170, rx=176, bottom=300)
    if castle: c = ('#ff7a8a', '#d02a50'); s.spire(140, 160, 30, 52, c); s.spire(256, 160, 30, 52, c); s.spire(198, 162, 40, 70, c); s.add('<rect x="136" y="122" width="124" height="42" fill="#f0cfa4"/>'); s.path('M184 164V142Q198 126 212 142V164Z', '#7a4522')
    else: s.leaves(150, 136, 40); s.leaves(214, 128, 46); s.leaves(92, 156, 26)
    s.leaves(64, 170, 24); s.leaves(330, 168, 24); s.ell(276, 182, 44, 9, '#5fd0f8'); s.fall(290, 190, 24, 200)

def sky(s):
    s.add(f'<rect width="1080" height="1920" fill="{s.grad(["#1583f5", "#3fa4fa", "#7cc6fd", "#a8dcff"])}"/>')
    for x, y, k, o in [(60, 330, 1.5, .55), (980, 300, 2.0, .7), (150, 700, 1.6, .5), (930, 780, 1.8, .6), (80, 1080, 2.1, .7), (1010, 1180, 1.9, .65), (520, 1340, 1.3, .3), (120, 1480, 2.2, .8), (960, 1560, 2.5, .85), (330, 1830, 2.6, .95), (800, 1870, 2.9, 1), (30, 1860, 2.4, 1)]: s.add('<g filter="url(#blur)">'); s.puff(x, y, k * 1.05, o * .7, '#b8dcff'); s.add('</g>'); s.puff(x, y, k, o * .75, '#a8d2fb')

def job(j):
    name, f, w, h, ow, path, q = j; s = Art(len(name) * 7); f(s)
    png = subprocess.run(['rsvg-convert', '-w', str(ow), '-h', str(round(ow * h / w))], input=s.svg(w, h).encode(), capture_output=True, check=True).stdout
    im = Image.open(io.BytesIO(png)); os.makedirs(os.path.dirname(path), exist_ok=True); (im.convert('RGB') if name == 'sky' else im).save(path, quality=q, method=6)

if __name__ == '__main__':
    jobs = [(n, f, 640, 640, 720, f'{IMG}/worlds/island_{n}.webp', 88) for n, f in WORLDS.items()]
    jobs += [('islet', islet, 400, 400, 420, f'{IMG}/worlds/islet.webp', 86), ('castle', lambda s: islet(s, True), 400, 400, 420, f'{IMG}/worlds/islet_castle.webp', 86), ('sky', sky, 1080, 1920, 1080, f'{IMG}/backgrounds/background_world_map.webp', 86)]
    if len(sys.argv) > 1: jobs = [j for j in jobs if j[0] in sys.argv[1:]]
    with ThreadPoolExecutor(6) as ex: list(ex.map(job, jobs))
    print(len(jobs), 'pictures', sum(os.path.getsize(j[5]) for j in jobs) // 1024, 'KB')
