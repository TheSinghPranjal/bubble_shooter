"""Draws the 28 original backgrounds and 16 world medallions as SVG, exports WebP.
Usage: python3 tool/assets/gen_scenes.py [name ...]   (no names = all)"""
import io, math, os, random, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
W, H = 1080, 1920
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'images')

class S:
    def __init__(s, seed): s.r = random.Random(seed); s.d = []; s.b = []; s.n = 0
    def add(s, x): s.b.append(x); return s
    def grad(s, stops, radial=False, attrs=''):
        s.n += 1; t = 'radialGradient' if radial else 'linearGradient'
        a = attrs or ('' if radial else 'x1="0" y1="0" x2="0" y2="1"')
        s.d.append(f'<{t} id="g{s.n}" {a}>' + ''.join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{p}"/>' for o, c, p in stops) + f'</{t}>')
        return f'url(#g{s.n})'
    def sky(s, *c): return s.add(f'<rect width="{W}" height="{H}" fill="{s.grad([(i/(len(c)-1), x, 1) for i, x in enumerate(c)])}"/>')
    def circ(s, x, y, r, f, o=1): return s.add(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{f}" opacity="{o}"/>')
    def ell(s, x, y, a, b, f, o=1, rot=0): return s.add(f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="{a:.1f}" ry="{b:.1f}" fill="{f}" opacity="{o}" transform="rotate({rot} {x:.1f} {y:.1f})"/>')
    def path(s, d, f, o=1, extra=''): return s.add(f'<path d="{d}" fill="{f}" opacity="{o}" {extra}/>')
    def line(s, d, c, w, o=1): return s.path(d, 'none', o, f'stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"')
    def glow(s, x, y, r, c, o=.8): return s.circ(x, y, r, s.grad([(0, c, o), (1, c, 0)], True))
    def poly(s, p, f, o=1): return s.path('M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in p) + 'Z', f, o)
    def hill(s, y, amp, top, bot, f=1.0, ph=None):
        ph = s.r.random()*6 if ph is None else ph
        pts = [(x, y + amp*math.sin(x/W*math.pi*2*f+ph) + amp*.4*math.sin(x/W*math.pi*4.6*f+ph*2)) for x in range(-20, W+40, 20)]
        s.poly([(-20, H)] + pts + [(W+20, H)], s.grad([(0, top, 1), (1, bot, 1)])); return pts
    def cloud(s, x, y, k, c='#fff', o=.9):
        for dx, dy, r in [(-90, 10, 50), (-40, -25, 66), (30, -35, 78), (95, 5, 54)]: s.circ(x+dx*k, y+dy*k, r*k, c, o)
        return s.add(f'<rect x="{x-140*k}" y="{y}" width="{290*k}" height="{60*k}" rx="{30*k}" fill="{c}" opacity="{o}"/>')
    def stars(s, n, y1=1300, c='#fff'):
        for _ in range(n): s.circ(s.r.uniform(0, W), s.r.uniform(0, y1), s.r.choice([1.5, 2, 3, 4.5]), c, s.r.uniform(.3, .95))
        return s
    def sparkle(s, x, y, k, c='#fff', o=.9): return s.path(f'M{x} {y-k}Q{x} {y} {x+k} {y}Q{x} {y} {x} {y+k}Q{x} {y} {x-k} {y}Q{x} {y} {x} {y-k}Z', c, o)
    def bubbles(s, n, y0=0, y1=1400, o=.5):
        for _ in range(n):
            x, y, r = s.r.uniform(0, W), s.r.uniform(y0, y1), s.r.uniform(12, 46)
            s.circ(x, y, r, s.grad([(0, '#fff', 0), (.75, '#fff', .08), (1, '#fff', .55)], True), o)
            s.ell(x-r*.35, y-r*.42, r*.24, r*.14, '#fff', o, -35)
        return s
    def tree(s, x, y, k, c, d, trunk='#7a4a2b'):
        s.path(f'M{x-12*k} {y}L{x-8*k} {y-110*k}L{x+8*k} {y-110*k}L{x+12*k} {y}Z', trunk)
        for dx, dy, r in [(-46, -130, 52), (44, -128, 54), (0, -180, 66)]: s.circ(x+dx*k, y+dy*k, r*k, d)
        for dx, dy, r in [(-50, -142, 40), (34, -142, 42), (-8, -196, 50)]: s.circ(x+dx*k, y+dy*k, r*k, c)
        return s
    def pine(s, x, y, k, c, snow=None):
        s.path(f'M{x-9*k} {y}h{18*k}v{-40*k}h{-18*k}Z', '#5b3a35')
        for i in range(3):
            w, t, b = (90-i*22)*k, y-(130+i*62)*k, y-(30+i*62)*k
            s.path(f'M{x} {t}L{x+w} {b}Q{x} {b+22*k} {x-w} {b}Z', c)
            if snow: s.path(f'M{x} {t}L{x+w*.5} {t+(b-t)*.5}Q{x+w*.2} {t+(b-t)*.36} {x} {t+(b-t)*.56}Q{x-w*.2} {t+(b-t)*.36} {x-w*.5} {t+(b-t)*.5}Z', snow)
        return s
    def flower(s, x, y, k, c, stem='#2f9e58'):
        s.line(f'M{x} {y}Q{x+10*k} {y-40*k} {x} {y-80*k}', stem, 7*k)
        for i in range(6): a = i*math.pi/3; s.circ(x+math.cos(a)*22*k, y-80*k+math.sin(a)*22*k, 17*k, c)
        return s.circ(x, y-80*k, 14*k, '#ffd54a')
    def crystal(s, x, y, h, w, a, c1, c2, c3):
        g = f'<g transform="translate({x} {y}) rotate({a})">'
        t = h*.24
        return s.add(g + f'<path d="M{-w} 0L{-w*.8} {-h+t}L0 {-h}L{-w*.1} 0Z" fill="{c1}"/><path d="M0 {-h}L{w*.8} {-h+t}L{w} 0L{-w*.1} 0Z" fill="{c2}"/><path d="M{-w*.8} {-h+t}L0 {-h}L{w*.8} {-h+t}L{w*.05} {-h+t*1.8}Z" fill="{c3}"/></g>')
    def mountain(s, x, y, w, h, c, cap=None, dark='#000'):
        s.poly([(x-w, y), (x, y-h), (x+w, y)], c); s.poly([(x, y-h), (x+w, y), (x+w*.2, y)], dark, .14)
        if cap: s.poly([(x, y-h), (x+w*.3, y-h*.7), (x+w*.14, y-h*.76), (x, y-h*.64), (x-w*.13, y-h*.75), (x-w*.3, y-h*.7)], cap)
        return s
    def svg(s, box=(0, 0, W, H), clip=''):
        return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box[0]} {box[1]} {box[2]} {box[3]}"><defs>{"".join(s.d)}</defs>{"".join(s.b)}</svg>'

def garden(s):
    s.sky('#5cc8ff', '#a9e8ff', '#fff3c9'); s.glow(850, 260, 420, '#fff6b0'); s.circ(850, 260, 90, '#ffe36b')
    s.cloud(230, 330, 1).cloud(720, 620, .8, o=.7); s.hill(1240, 40, '#9be08a', '#5fbf6a'); s.tree(140, 1290, 1.3, '#6fd36f', '#3fae5c').tree(930, 1300, 1.5, '#7bdc6a', '#46b559')
    s.hill(1430, 36, '#6fd06a', '#2f9e58', 1.3)
    for i in range(13): s.flower(s.r.uniform(20, 1060), s.r.uniform(1560, 1880), s.r.uniform(.9, 1.7), s.r.choice(['#ff6fa3', '#ff9a3c', '#b57bff', '#ffffff', '#ff5d5d']), '#1f7f45')
def candy(s):
    s.sky('#ff9ed1', '#ffc9e3', '#fff0d9'); s.cloud(240, 300, 1.1, '#fff0fa').cloud(830, 520, 1, '#ffe3f3'); s.hill(1220, 50, '#ffb3d6', '#f77fb6'); s.hill(1400, 40, '#b9f0de', '#64cfae', 1.4)
    for x, y, k, c in [(150, 1400, 1.4, '#ff5d8f'), (930, 1420, 1.7, '#8f6bff'), (760, 1500, 1, '#ff9a3c'), (330, 1520, 1, '#28b6c9')]:
        s.line(f'M{x} {y+160*k}V{y}', '#fff', 16*k); s.circ(x, y-60*k, 88*k, c); s.circ(x, y-60*k, 88*k, 'none')
        d = f'M{x} {y-60*k}'
        for i in range(1, 60): a = i*.3; d += f'L{x+math.cos(a)*i*1.42*k:.1f} {y-60*k+math.sin(a)*i*1.42*k:.1f}'
        s.line(d, '#fff', 13*k, .85)
    s.hill(1640, 30, '#fff3dc', '#ffc98a', 1.2)
    for _ in range(46): x, y = s.r.uniform(0, W), s.r.uniform(1700, 1900); s.add(f'<rect x="{x}" y="{y}" width="34" height="12" rx="6" fill="{s.r.choice(["#ff5d8f","#28b6c9","#8f6bff","#ffc93c"])}" transform="rotate({s.r.uniform(0,180)} {x} {y})"/>')
def ocean(s):
    s.sky('#38d3e8', '#1590cf', '#0b4a94')
    for i in range(6): x = 80+i*190; s.poly([(x, -20), (x+90, -20), (x+260, 1500), (x-60, 1500)], '#fff', .06)
    s.bubbles(26, 100, 1500, .8); s.hill(1440, 40, '#1b78b5', '#0c4c86')
    for x, y, k, c in [(170, 900, 1, '#ffb03c'), (840, 1120, 1.3, '#ff6f91'), (700, 520, .8, '#ffe05c')]:
        s.ell(x, y, 62*k, 40*k, c); s.poly([(x+50*k, y), (x+105*k, y-38*k), (x+105*k, y+38*k)], c); s.circ(x-30*k, y-8*k, 10*k, '#fff'); s.circ(x-32*k, y-8*k, 5*k, '#1b1b3a'); s.ell(x+5*k, y+6*k, 18*k, 9*k, '#fff', .4)
    for x, c in [(90, '#ff6f91'), (240, '#ff9a5c'), (880, '#c77bff'), (1010, '#ff6f91')]:
        for a in (-40, -15, 12, 38): s.add(f'<g transform="translate({x} 1650) rotate({a})"><rect x="-17" y="-230" width="34" height="230" rx="17" fill="{c}"/><circle cx="0" cy="-214" r="9" fill="#fff" opacity=".4"/></g>')
    s.hill(1660, 26, '#ffe2a6', '#e0ab62', 1.1); s.ell(520, 1800, 90, 26, '#c98f4b', .4)
def cave(s):
    s.sky('#3a2a7a', '#5b3fa8', '#2a1b5e'); s.glow(540, 900, 720, '#a78bff', .55)
    s.poly([(0, 0), (W, 0), (W, 160), (960, 360), (860, 170), (740, 300), (620, 120), (480, 250), (360, 130), (230, 380), (120, 180), (0, 420)], '#1d1248')
    for x, y, h, w, a in [(70, 1520, 420, 70, 14), (190, 1560, 300, 56, 26), (1010, 1540, 480, 78, -12), (880, 1570, 320, 56, -26), (330, 1640, 170, 38, 10), (760, 1640, 190, 40, -8)]:
        c = s.r.choice([('#7ce9ff', '#3aa6e8', '#d9fbff'), ('#ff9be8', '#c455d6', '#ffe0fa'), ('#a5a0ff', '#6a5af0', '#e4e2ff')]); s.glow(x, y-h*.5, h*.7, c[0], .35); s.crystal(x, y, h, w, a, *c)
    s.hill(1600, 40, '#2c1c66', '#150c38', 1.5)
    for _ in range(22): s.sparkle(s.r.uniform(40, 1040), s.r.uniform(300, 1700), s.r.uniform(8, 24), '#e9dcff')
def rainbow_hills(s):
    s.sky('#6fb7ff', '#bfe3ff', '#fff'); 
    for i, c in enumerate(['#ff6b6b', '#ff9f43', '#ffe066', '#5fd38d', '#4dabf7', '#9775fa']): s.add(f'<circle cx="540" cy="1320" r="{760-i*46}" fill="none" stroke="{c}" stroke-width="47" opacity=".8"/>')
    s.cloud(90, 1130, 1.6).cloud(1000, 1140, 1.7); s.hill(1290, 60, '#c0eb75', '#74b816', .9); s.hill(1460, 50, '#8ce99a', '#37b24d', 1.2); s.hill(1650, 40, '#63e6be', '#099268', 1.1)
    for x in (120, 300, 860, 990): s.tree(x, 1560+s.r.uniform(-30, 60), .8, '#ffd43b', '#fab005')
def clouds(s):
    s.sky('#7f9cff', '#b6c7ff', '#ffe3ef'); s.glow(540, 700, 600, '#fff', .6)
    def tower(x, y, w, h, c, roof): 
        s.add(f'<rect x="{x-w/2}" y="{y-h}" width="{w}" height="{h}" fill="{c}"/>'); s.poly([(x-w*.68, y-h), (x, y-h-w*1.3), (x+w*.68, y-h)], roof); s.add(f'<rect x="{x-w*.14}" y="{y-h+w*.35}" width="{w*.28}" height="{w*.5}" rx="{w*.14}" fill="#6f7fd8"/>'); s.add(f'<rect x="{x}" y="{y-h}" width="{w/2}" height="{h}" fill="#5a61b8" opacity=".12"/>')
    for a in [(420, 1300, 90, 330, '#fdf3ff', '#ff8fb8'), (660, 1300, 90, 330, '#fdf3ff', '#ff8fb8'), (540, 1300, 130, 440, '#fff', '#ffb84d'), (330, 1310, 70, 210, '#f3e9ff', '#8f8bff'), (750, 1310, 70, 210, '#f3e9ff', '#8f8bff')]: tower(*a)
    for x, y, k in [(160, 380, .9), (900, 250, 1), (540, 1340, 2.2), (120, 1440, 2), (960, 1450, 2.1)]: s.cloud(x, y, k, '#fff', 1)
    for i in range(12): s.cloud(i*100, 1660+(i%3)*50, 1.7, ['#fff', '#eef1ff', '#e2e8ff'][i % 3], 1)
    s.add(f'<rect y="1740" width="{W}" height="200" fill="#e8ecff"/>')
def forest(s):
    s.sky('#134e4a', '#1f8a70', '#a8e6a1'); s.glow(540, 760, 620, '#e7ffb8', .6)
    for x in range(-20, 1100, 120): s.add(f'<rect x="{x+s.r.uniform(-20,20)}" y="0" width="{s.r.uniform(36,60)}" height="1500" fill="#0f5a50" opacity=".5"/>')
    s.hill(1400, 40, '#2c9a66', '#14614a')
    for x, w in [(-10, 150), (1080, 170)]: s.path(f'M{x-w} 1700Q{x-w*.4} 1200 {x-w*.6} 0H{x+w*.6}Q{x+w*.4} 1200 {x+w} 1700Z', '#3b2a3f')
    for x, y, k, c in [(190, 1600, 1.5, '#ff5d7d'), (330, 1680, .9, '#b57bff'), (890, 1620, 1.3, '#ff9a3c'), (740, 1700, .8, '#5cc8ff')]:
        s.glow(x, y-90*k, 170*k, c, .4); s.path(f'M{x-24*k} {y}Q{x-14*k} {y-60*k} {x-18*k} {y-100*k}H{x+18*k}Q{x+14*k} {y-60*k} {x+24*k} {y}Z', '#fff1dc'); s.path(f'M{x-95*k} {y-90*k}Q{x} {y-250*k} {x+95*k} {y-90*k}Q{x} {y-60*k} {x-95*k} {y-90*k}Z', c)
        for dx, dy, r in [(-40, -118, 13), (5, -148, 17), (46, -115, 12)]: s.circ(x+dx*k, y+dy*k, r*k, '#fff', .9)
    s.hill(1680, 24, '#1a6b4c', '#0a3a30', 1.6)
    for _ in range(34): x, y = s.r.uniform(30, 1050), s.r.uniform(500, 1700); s.glow(x, y, 22, '#f4ff9c', .9); s.circ(x, y, 4, '#fff')
def frozen(s):
    s.sky('#8fd3ff', '#d4f1ff', '#f7fdff'); s.mountain(200, 1300, 380, 560, '#8ab6e8', '#fff'); s.mountain(860, 1300, 440, 700, '#7aa8e0', '#fff'); s.mountain(540, 1310, 300, 380, '#a3c8f0', '#fff')
    s.hill(1290, 16, '#fff', '#dff2ff')
    for x in (60, 190, 900, 1030): s.pine(x, 1400, 1.4, '#3d8fa8', '#fff')
    s.ell(540, 1590, 620, 170, '#fff'); s.ell(540, 1590, 560, 140, s.grad([(0, '#7fd0f5', 1), (1, '#c5efff', 1)]))
    for a in [(260, 1560, 440, 1600), (600, 1520, 800, 1560), (420, 1660, 640, 1640)]: s.line(f'M{a[0]} {a[1]}L{a[2]} {a[3]}', '#fff', 8, .7)
    s.hill(1750, 22, '#fff', '#cfe9fb', 1.4)
    for _ in range(70): s.circ(s.r.uniform(0, W), s.r.uniform(0, 1700), s.r.uniform(3, 10), '#fff', s.r.uniform(.5, 1))
def starry(s):
    s.sky('#0d1547', '#2b2a86', '#7a4fb8'); s.stars(170); s.path('M-50 900Q400 500 1130 250L1130 520Q500 720 -50 1200Z', s.grad([(0, '#c9b6ff', .28), (1, '#8a7bff', .04)]))
    for x, y in [(240, 330), (820, 560), (620, 220)]: s.line(f'M{x} {y}l-150 90', '#fff', 5, .5); s.sparkle(x, y, 34, '#fff7c2')
    s.hill(1370, 50, '#3a2f8f', '#241d63'); s.hill(1540, 40, '#271f6b', '#120d3d', 1.4)
    s.path('M700 1560v-120q0-80 80-80t80 80v120Z', '#cfc6ff'); s.path('M690 1440a90 90 0 0 1 180 0Z', '#8d7ff0'); s.add('<rect x="770" y="1290" width="30" height="110" rx="10" fill="#ffd45c" transform="rotate(35 785 1370)"/>')
    for _ in range(9): s.sparkle(s.r.uniform(40, 1040), s.r.uniform(200, 1250), s.r.uniform(14, 28), '#ffeaa0')
def lava(s):
    s.sky('#3b1030', '#a32a3a', '#ff8a3c'); s.glow(540, 760, 600, '#ffb14d', .7)
    s.poly([(120, 1420), (430, 760), (500, 800), (580, 790), (650, 760), (960, 1420)], '#4a1a35'); s.poly([(430, 760), (500, 800), (580, 790), (650, 760), (610, 900), (590, 1100), (545, 960), (500, 1180), (478, 900)], '#ffb03c'); s.poly([(455, 772), (500, 800), (580, 790), (625, 772), (580, 860), (540, 920), (500, 850)], '#ffe36b')
    for x, y, k in [(420, 560, 1.2), (640, 470, 1.4), (520, 340, 1.1)]: s.cloud(x, y, k, '#5a2342', .75)
    s.hill(1400, 34, '#5a1f3a', '#2c0d25'); s.add(f'<rect y="1560" width="{W}" height="380" fill="{s.grad([(0,"#ffd24d",1),(.4,"#ff7a2e",1),(1,"#d42b2b",1)])}"/>')
    for i in range(16): s.ell(s.r.uniform(0, W), s.r.uniform(1590, 1890), s.r.uniform(40, 120), 9, '#fff0a0', .5)
    for x, w in [(60, 190), (1030, 210), (560, 120)]: s.path(f'M{x-w} 1780Q{x-w*.6} 1640 {x} 1650T{x+w} 1780Q{x} 1840 {x-w} 1780Z', '#3a1230')
    for _ in range(30): s.circ(s.r.uniform(0, W), s.r.uniform(500, 1600), s.r.uniform(3, 9), '#ffd45c', .85)
def desert(s):
    s.sky('#ff9f5c', '#ffd08a', '#fff0c4'); s.glow(300, 420, 460, '#fff3b0'); s.circ(300, 420, 120, '#fff2b8')
    s.poly([(560, 1330), (800, 960), (1040, 1330)], '#e8a24e'); s.poly([(800, 960), (1040, 1330), (850, 1330)], '#c47c34'); s.poly([(380, 1330), (540, 1090), (700, 1330)], '#f0b260'); s.poly([(540, 1090), (700, 1330), (575, 1330)], '#cf8a3e')
    s.hill(1310, 36, '#ffd27a', '#eda548'); s.hill(1470, 50, '#ffc25e', '#dd8a35', .8)
    for x, y, k in [(150, 1580, 1.4), (930, 1640, 1.7)]:
        for d in (f'M{x} {y}v{-230*k}', f'M{x} {y-90*k}h{-60*k}v{-70*k}', f'M{x} {y-60*k}h{60*k}v{-90*k}'): s.line(d, '#3f9d63', 46*k); s.line(d, '#63c483', 14*k)
        s.circ(x, y-250*k, 17*k, '#ff6f91')
    s.hill(1680, 34, '#f5ac4a', '#b9682a', 1.2)
def jungle(s):
    s.sky('#0b6b4f', '#2fb574', '#d8f7a0'); s.glow(540, 640, 520, '#fbffce', .75)
    s.path('M470 700H620L650 1500H440Z', s.grad([(0, '#e9fcff', .95), (1, '#8fe3f0', .9)]))
    s.poly([(0, 820), (470, 700), (440, 1500), (0, 1500)], '#17805a'); s.poly([(1080, 800), (620, 700), (650, 1500), (1080, 1500)], '#126f4e'); s.hill(1480, 26, '#29a868', '#0c5a40')
    def leaf(x, y, l, a, c): s.add(f'<g transform="translate({x} {y}) rotate({a})"><path d="M0 0Q{l*.32} {-l*.5} 0 {-l}Q{-l*.32} {-l*.5} 0 0Z" fill="{c}"/><path d="M0 0V{-l*.9}" stroke="#fff" stroke-opacity=".22" stroke-width="7"/></g>')
    for x, y, sgn in [(-20, 1900, 1), (1100, 1900, -1), (-30, 60, 1), (1110, 60, -1)]:
        for i in range(6): leaf(x, y, s.r.uniform(420, 640), sgn*(i*26-10) if y > 900 else sgn*(180-i*24), s.r.choice(['#0a4f3a', '#127a50', '#1f9b5c', '#36b866']))
    for x, l in [(210, 520), (870, 640), (330, 300)]: s.line(f'M{x} -10Q{x+40} {l*.5} {x} {l}', '#0a4f3a', 13); s.flower(x, l+80, .9, '#ff7eb0', '#0a4f3a')
def moonlight(s):
    s.sky('#0c1c4d', '#23508f', '#6fa8d6'); s.stars(110, 900); s.glow(760, 420, 430, '#fdf6d0', .55); s.circ(760, 420, 150, '#fff8dc'); [s.circ(x, y, r, '#e8dcae', .6) for x, y, r in [(710, 380, 26), (800, 460, 36), (770, 340, 15)]]
    s.add(f'<rect y="1180" width="{W}" height="760" fill="{s.grad([(0,"#3f7fb8",1),(1,"#0d2a5e",1)])}"/>')
    for i in range(16): s.add(f'<rect x="{760-(20+i*9)-s.r.uniform(-30,30)}" y="{1195+i*32}" width="{40+i*17}" height="10" rx="5" fill="#fff6cf" opacity="{.75-i*.035}"/>')
    s.mountain(120, 1190, 330, 220, '#1b3a72'); s.poly([(250, 1390), (470, 1390), (430, 1450), (290, 1450)], '#ff8d6b'); s.poly([(355, 1370), (355, 1170), (470, 1370)], '#fff'); s.poly([(340, 1370), (340, 1210), (260, 1370)], '#ffe1d2')
    s.hill(1720, 40, '#e9cf9a', '#8d7a6b', .7)
    s.line('M960 1800Q900 1500 990 1200', '#3a2b45', 40)
    for a in (-120, -80, -30, 10, 50, 100): s.add(f'<path d="M0 0Q110 -70 230 30Q110 -10 0 0Z" fill="#164f52" transform="translate(990 1200) rotate({a})"/>')
def aurora(s):
    s.sky('#071a3d', '#12466e', '#2a7f8f'); s.stars(120, 1000)
    for c, y, o in [('#5dffb0', 420, .6), ('#59d8ff', 560, .5), ('#c77bff', 300, .5)]:
        ph = s.r.random()*5; top = [(x, y+70*math.sin(x/170+ph)) for x in range(-20, 1120, 20)]
        s.poly(top+[(x, yy+430+60*math.sin(x/90)) for x, yy in reversed(top)], s.grad([(0, c, 0), (.3, c, o), (1, c, 0)]))
    s.mountain(260, 1420, 470, 680, '#2c5c88', '#e8fbff'); s.mountain(850, 1420, 420, 540, '#254f7a', '#e8fbff'); s.hill(1400, 24, '#dff6ff', '#8fc4dc')
    for x in (50, 170, 300, 830, 960, 1060): s.pine(x, 1570+s.r.uniform(-20, 40), 1.25, '#12384f', '#c9f0ff')
    s.hill(1640, 26, '#f3fcff', '#9fcbe2', 1.3)
def dreamland(s):
    s.sky('#b79bff', '#ffb8e0', '#ffe9c7'); s.glow(540, 520, 480, '#fff', .6)
    s.path('M640 260A190 190 0 1 0 700 590A150 150 0 0 1 640 260Z', '#fff3b8')
    for x, l in [(150, 420), (320, 250), (790, 300), (950, 520)]: s.line(f'M{x} 0V{l}', '#fff', 4, .7); s.poly([(x+(46 if i % 2 == 0 else 20)*math.sin(i*math.pi/5), l+40-(46 if i % 2 == 0 else 20)*math.cos(i*math.pi/5)) for i in range(10)], '#ffe27a')
    for x, y, k in [(180, 1000, 1), (900, 900, 1.1)]: s.ell(x, y, 90*k, 110*k, '#ff8fb8'); s.ell(x, y, 40*k, 110*k, '#fff', .55); s.line(f'M{x-50*k} {y+92*k}L{x-22*k} {y+150*k}M{x+50*k} {y+92*k}L{x+22*k} {y+150*k}', '#8a5bbf', 5); s.add(f'<rect x="{x-28*k}" y="{y+148*k}" width="{56*k}" height="{40*k}" rx="9" fill="#a56a43"/>')
    for i, c in enumerate(['#d9b8ff', '#ffc4e6', '#fff']):
        for j in range(8): s.cloud(j*160, 1420+i*150+(j % 2)*36, 1.9, c, 1)
    s.add(f'<rect y="1790" width="{W}" height="140" fill="#fff"/>')
def cosmic(s):
    s.sky('#120838', '#3a1470', '#0b2a6b'); s.glow(220, 900, 560, '#ff5db8', .4); s.glow(900, 500, 560, '#4d8bff', .45); s.stars(230, 1900)
    s.circ(820, 380, 150, s.grad([(0, '#ffd08a', 1), (1, '#e8624a', 1)])); s.ell(820, 400, 150, 18, '#fff', .16, -12); s.add('<ellipse cx="820" cy="380" rx="260" ry="52" fill="none" stroke="#ffe6b8" stroke-width="20" opacity=".85" transform="rotate(-18 820 380)"/>'); s.path('M672 380a150 150 0 0 1 296 -30z', s.grad([(0, '#ffd08a', 1), (1, '#f29a62', 1)]))
    s.circ(170, 640, 80, s.grad([(0, '#8df5e0', 1), (1, '#2a8fc0', 1)])); s.circ(145, 620, 17, '#1f7ba8', .5); s.circ(200, 670, 11, '#1f7ba8', .5)
    s.add('<g transform="translate(250 1290) rotate(32)"><path d="M-40 60Q0 -200 40 60Z" fill="#fff"/><path d="M-20 -50Q0 -140 20 -50Z" fill="#ff5d7d"/><circle cy="-10" r="17" fill="#5cc8ff"/><path d="M-40 60L-80 100L-30 30ZM40 60L80 100L30 30Z" fill="#ff5d7d"/><path d="M-22 64Q0 180 22 64Z" fill="#ffb03c"/></g>')
    s.ell(540, 1980, 900, 380, s.grad([(0, '#a58bff', 1), (1, '#4b2fa8', 1)])); [s.ell(x, y, a, a*.36, '#5a3cc0', .7) for x, y, a in [(240, 1740, 80), (620, 1690, 60), (860, 1790, 110)]]
def home(s):
    s.sky('#4a2fc0', '#8a4be0', '#ff8fb8', '#ffd59a'); s.glow(540, 620, 700, '#fff', .35); s.stars(40, 700)
    for i in range(12): a = i*math.pi/6; s.poly([(540, 620), (540+1500*math.cos(a), 620+1500*math.sin(a)), (540+1500*math.cos(a+.2), 620+1500*math.sin(a+.2))], '#fff', .05)
    s.cloud(120, 1180, 1.6, '#ffd9ec').cloud(980, 1100, 1.5, '#ffd9ec'); s.hill(1330, 60, '#b46be8', '#7a3fc4'); s.hill(1500, 50, '#7d49d8', '#4a2a9e', 1.3)
    for x, k in [(90, 1.2), (230, .8), (870, .9), (1000, 1.4)]: s.tree(x, 1600, k, '#ff9ecb', '#e8639f', '#4b2a6b')
    s.hill(1660, 40, '#54319f', '#2b1b5a', 1.1); s.bubbles(18, 100, 1500, .8)
def map_(s):
    s.sky('#5fc7f2', '#8fe0f0', '#c9f5e8'); [s.cloud(s.r.uniform(0, W), 120+i*230, s.r.uniform(.8, 1.4), '#fff', .55) for i in range(8)]
    for i in range(24): x, y = s.r.uniform(0, W), s.r.uniform(0, H); s.line(f'M{x} {y}q20 -16 40 0t40 0', '#fff', 6, .5)
def classic(s):
    s.sky('#0f3d5c', '#1c7f8f', '#8fd6b8'); s.glow(540, 700, 640, '#d6fff0', .4); s.bubbles(30, 0, 1700, .7); s.hill(1500, 40, '#1b6f7a', '#0d3f52'); s.hill(1690, 30, '#125463', '#082c3d', 1.4)
def arcade(s):
    s.sky('#1a0b3d', '#4a1470', '#c22d8a'); s.circ(540, 1080, 300, s.grad([(0, '#ffe05c', 1), (1, '#ff4f93', 1)])); [s.add(f'<rect x="200" y="{1060+i*48}" width="680" height="{8+i*5}" fill="#8a1f7d"/>') for i in range(7)]
    s.stars(80, 900); s.add(f'<rect y="1350" width="{W}" height="600" fill="#1d0b42"/>'); [s.line(f'M540 1350L{x} 1920', '#ff5dc8', 4, .7) for x in range(-1800, 2900, 220)]; [s.line(f'M0 {1350+i*i*11}H{W}', '#5ce0ff', 4, .7) for i in range(8)]
    s.poly([(0, 1350), (0, 1190), (140, 1080), (260, 1230), (330, 1350)], '#2b1058'); s.poly([(1080, 1350), (1080, 1150), (930, 1060), (820, 1240), (760, 1350)], '#2b1058')
def arcade_entry(s):
    """Night over a neon grid. The horizon is at .471 of the height; arcade_entry_screen.dart stands the machine on it."""
    hy = H * .471
    s.sky('#0c0440', '#22085f', '#4a1296', '#3a0f88', '#2a0a6e'); s.glow(540, hy, 640, '#ff4fc0', .4)
    for _ in range(90): s.circ(s.r.uniform(0, W), s.r.uniform(0, hy - 60), s.r.choice([1.5, 2, 2.5, 4]), s.r.choice(['#fff', '#ff9ae8', '#a8b4ff']), s.r.uniform(.35, .9))
    for x, y, l, c in [(150, 590, 95, '#d86aff'), (868, 505, 105, '#ff7a3c')]:
        s.path(f'M{x-5} {y-7}L{x+l} {y-l*.72}L{x+6} {y+7}Z', s.grad([(0, c, .95), (1, c, 0)], attrs='x1="0" y1="1" x2="1" y2="0"')); s.glow(x, y, 32, c, .9); s.circ(x, y, 8, '#fff3e0')
    for f in (1, -1):
        for d, top, bot, o in [(0, '#d05cff', '#7a24d0', 1), (46, '#a83cf0', '#5a18b4', 1)]:
            g = s.grad([(0, top, 1), (1, bot, 1)], attrs=f'gradientUnits="userSpaceOnUse" x1="0" y1="{hy-190}" x2="0" y2="{hy}"')
            for x, y, r in [(-10, 85, 105), (75, 50, 72), (150, 25, 55), (215, 6, 38)]: x -= d; s.circ(x if f > 0 else W - x, hy - y + d * .6, r, g, o)
    s.add(f'<rect y="{hy}" width="{W}" height="{H-hy}" fill="{s.grad([(0, "#6a1fc0", 1), (.3, "#3c1090", 1), (.75, "#3a14a0", 1), (1, "#5a12a8", 1)])}"/><rect y="{hy-2}" width="{W}" height="4" fill="#ff7ae8"/>')
    top = 1580; g = s.grad([(0, '#4d7dff', 0), (.25, '#6a7dff', .8), (1, '#ff5ae0', 1)], attrs=f'gradientUnits="userSpaceOnUse" x1="0" y1="{top}" x2="0" y2="{H}"')
    for w, o in [(12, .22), (4, .95)]:
        for i in range(-14, 15): s.line(f'M{540+i*62} {top}L{540+i*225} {H+10}', g, w, o)
        for i in range(1, 9): y = top + (H - top) * (i / 8.4) ** 1.8; s.path(f'M0 {y-w/2:.1f}H{W}V{y+w/2:.1f}H0Z', g, o)
def rush(s):
    s.sky('#ff6b4a', '#ff4f93', '#5b2fc0'); s.glow(540, 300, 700, '#ffe05c', .5)
    for i in range(26): x, y, l = s.r.uniform(0, W), s.r.uniform(-100, 1700), s.r.uniform(120, 420); s.add(f'<rect x="{x}" y="{y}" width="{s.r.choice([6,10,16])}" height="{l}" rx="8" fill="#fff" opacity="{s.r.uniform(.08,.25)}"/>')
    s.hill(1690, 24, '#42209c', '#22105c', 1.4)
def rush_entry(s):
    """Sunburst over clouds. The cannon of rush_entry_screen.dart stands in them, at .471 of the height."""
    hy = H * .471; cx, cy = 540, 330
    s.sky('#ff7a2e', '#ff6a4a', '#fb3f94', '#c43ae0', '#b348ee', '#a044ec', '#8a3ce0'); s.glow(cx, cy, 620, '#ffd98a', .75)
    ray = s.grad([(0, '#fff', .3), (1, '#fff', 0)], True, f'gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="860"')
    for i in range(22):
        a, w = i * math.pi / 11 + s.r.uniform(-.06, .06), s.r.uniform(.03, .07); s.poly([(cx, cy), (cx + 1000*math.cos(a-w), cy + 1000*math.sin(a-w)), (cx + 1000*math.cos(a+w), cy + 1000*math.sin(a+w))], ray)
    for i in range(20):
        a, d, l = [.15, 2.2][i % 2] + s.r.uniform(0, .8), s.r.uniform(330, 720), s.r.uniform(60, 170); x, y, u, v = cx + d*math.cos(a), cy + d*math.sin(a), math.cos(a), math.sin(a)
        s.line(f'M{x:.0f} {y:.0f}L{x+u*l:.0f} {y+v*l:.0f}', '#fff', s.r.choice([7, 11, 15]), s.r.uniform(.2, .5))
    for f in (1, -1):
        g = s.grad([(0, '#f0a8ff', 1), (1, '#c050f0', 1)], attrs=f'gradientUnits="userSpaceOnUse" x1="0" y1="{hy-170}" x2="0" y2="{hy+30}"')
        for x, y, r in [(80, 0, 95), (212, 70, 92), (320, 20, 70), (420, 0, 60)]: s.circ(x if f > 0 else W - x, hy - y, r, g, .85)
    s.add(f'<rect y="{hy-6}" width="{W}" height="330" fill="{s.grad([(0, "#e48cff", .9), (1, "#b348ee", 0)])}"/>')
    s.hill(1690, 26, '#5a30d8', '#3a18a8', 1.2, 2.2)
    for i, (x, y, r, c) in enumerate([(120, 1800, 105, ('#ff9aa8', '#f51a3c', '#a30f28')), (950, 1808, 105, ('#fff0a0', '#ffb51a', '#d97800')), (400, 1896, 98, ('#fff0a0', '#ffb51a', '#d97800')), (540, 1950, 80, ('#ff9aa8', '#f51a3c', '#a30f28')), (250, 1890, 112, ('#a8dcff', '#1f8cf5', '#0f4fb0')), (690, 1886, 108, ('#f0b0ff', '#c02cf0', '#7a10b0')), (855, 1896, 116, ('#a8f5a0', '#1fb52c', '#0c7018'))]):
        s.glow(x, y, r * 1.35, '#ff9af0', .55); s.circ(x, y, r + 5, '#ffe0f8'); s.circ(x, y, r, s.grad([(0, c[0], 1), (.45, c[1], 1), (1, c[2], 1)], True, 'cx=".36" cy=".3" r=".8"')); s.ell(x - r*.36, y - r*.5, r*.25, r*.14, '#fff', .85, -32)
def shop(s):
    """Wooden wall of the stall. The awning, window and shelf are drawn by the shop screen."""
    s.add(f'<rect width="{W}" height="{H}" fill="{s.grad([(0, "#a8622e", 1), (.7, "#9a5526", 1), (1, "#7d421c", 1)])}"/>')
    for x in range(0, W, 135):
        s.add(f'<rect x="{x}" width="5" height="{H}" fill="#5f2f12" opacity=".55"/><rect x="{x+5}" width="4" height="{H}" fill="#d99455" opacity=".4"/>')
        for _ in range(9): y = s.r.uniform(0, H); a = x + s.r.uniform(25, 110); s.line(f'M{a:.0f} {y:.0f}q{s.r.uniform(-9, 9):.0f} {s.r.uniform(40, 90):.0f} 0 {s.r.uniform(110, 190):.0f}', '#6e3817', 4, .3)
    s.add(f'<rect y="1905" width="{W}" height="15" fill="#5f2f12"/>')
    for x, y, r, c in [(120, 1850, 92, ('#ff9aa8', '#f0283c', '#a30f28')), (258, 1872, 72, ('#fff0a0', '#ffb51a', '#d97800')), (372, 1898, 46, ('#a8dcff', '#1f8cf5', '#0f4fb0')), (960, 1846, 98, ('#e0b8ff', '#9a3ce8', '#5a14a0')), (812, 1862, 84, ('#a8dcff', '#1f8cf5', '#0f4fb0')), (706, 1896, 48, ('#ffc0e4', '#f53fa0', '#b01468'))]:
        s.ell(x, 1912, r * .95, 12, '#3a1a08', .45); s.circ(x, y, r, s.grad([(0, c[0], 1), (.45, c[1], 1), (1, c[2], 1)], True, 'cx=".36" cy=".3" r=".8"')); s.ell(x - r * .36, y - r * .44, r * .27, r * .16, '#fff', .85, -35)
    lf = s.grad([(0, '#a4ec3a', 1), (1, '#2a9a1e', 1)])
    for x, y, f in [(70, 1940, 1), (1010, 1940, -1)]:
        for a, k in [(-150, 1.1), (-118, 1.45), (-88, 1.6), (-58, 1.5), (-28, 1.35), (-5, 1.2)]:
            s.add(f'<g transform="translate({x} {y}) scale({f} 1) rotate({a}) scale({k})"><path d="M0 0Q34 -52 128 -8Q56 42 0 0Z" fill="{lf}" stroke="#1c6e14" stroke-width="3"/><path d="M8 -2Q60 -14 112 -7" fill="none" stroke="#e0ff9a" stroke-width="4" opacity=".7"/></g>')
def daily(s):
    s.sky('#ffb35c', '#ffd98a', '#fff3cf'); s.glow(540, 420, 520, '#fff', .8); [s.poly([(540, 420), (540+1800*math.cos(a), 420+1800*math.sin(a)), (540+1800*math.cos(a+.13), 420+1800*math.sin(a+.13))], '#fff', .3) for a in [i*math.pi/12 for i in range(24)]]; s.hill(1600, 40, '#ff9a5c', '#f06b4a')
def result(s):
    s.sky('#5b2fc0', '#b14be0', '#ff9ecb'); s.glow(540, 600, 760, '#fff', .4); [s.add(f'<rect x="{s.r.uniform(0,W)}" y="{s.r.uniform(0,H)}" width="26" height="14" rx="4" fill="{s.r.choice(["#ffc93c","#5cc8ff","#4fcf8a","#ff6b8f","#fff"])}" opacity=".85" transform="rotate({s.r.uniform(-60,60)} 540 960)"/>') for _ in range(70)]

WORLDS = [('bubble_garden', garden), ('candy_valley', candy), ('ocean_splash', ocean), ('crystal_cave', cave), ('rainbow_hills', rainbow_hills), ('cloud_kingdom', clouds), ('magic_forest', forest), ('frozen_lake', frozen), ('starry_sky', starry), ('lava_lagoon', lava), ('golden_desert', desert), ('emerald_jungle', jungle), ('moonlight_bay', moonlight), ('aurora_peak', aurora), ('dreamland', dreamland), ('cosmic_adventure', cosmic)]
# campaign_home and achievements are painted: see gen_meadow.py; world_map is drawn by gen_islands.py
SCREENS = [('classic', classic), ('arcade', arcade), ('arcade_entry', arcade_entry), ('color_rush', rush), ('rush_entry', rush_entry), ('shop', shop), ('daily', daily), ('result', result)]

def render(svg, path, w, h):
    png = subprocess.run(['rsvg-convert', '-w', str(w), '-h', str(h)], input=svg.encode(), capture_output=True, check=True).stdout
    im = Image.open(io.BytesIO(png)); os.makedirs(os.path.dirname(path), exist_ok=True); im.save(path, quality=86, method=4)
def job(a):
    name, fn, world = a; s = S(name); fn(s)
    if world:
        if name != 'bubble_garden': render(s.svg(), f'{OUT}/backgrounds/background_world_{name}.webp', W, H)  # painted: see gen_garden.py
        render(s.svg((0, 800, 1080, 1080)), f'{OUT}/worlds/world_{name}.webp', 400, 400)
    else: render(s.svg(), f'{OUT}/backgrounds/background_{name}.webp', W, H)
jobs = [(n, f, True) for n, f in WORLDS] + [(n, f, False) for n, f in SCREENS]
if len(sys.argv) > 1: jobs = [j for j in jobs if j[0] in sys.argv[1:]]
with ThreadPoolExecutor(6) as ex: list(ex.map(job, jobs))
print(len(jobs), 'scenes')
