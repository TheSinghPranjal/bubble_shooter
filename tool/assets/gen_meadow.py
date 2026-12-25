"""Exports the painted castle meadow and cuts the title logo out of the home mockup.
Usage: python3 tool/assets/gen_meadow.py"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
REF, IMG = f'{ROOT}/tool/assets/reference', f'{ROOT}/assets/images'
EXTRA = 370  # rows of sky added for the game screen, so the castle clears the bubbles and tall phones show the full width
soft = lambda m, r: np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255

def save(im, path, **kw):
    im.save(path, method=6, **kw) if path.endswith('webp') else im.save(path, optimize=True)
    print(os.path.basename(path), im.size, os.path.getsize(path) // 1024, 'KB')

src = Image.open(f'{REF}/meadow.png').convert('RGB')
save(src, f'{IMG}/backgrounds/background_campaign_home.webp', quality=90)

# Game screen: leaves stay at the top edge, the sky below them is stretched.
a = np.asarray(src).astype(np.float32); H, W = a.shape[:2]
yy, xx = np.mgrid[0:H, 0:W]
sky = np.median(a[:, 345:640], axis=1)  # clear sky for the rows used here
CUT = 160   # no cloud above this row
corner = (yy < 215) & ((xx < 330) | (xx > 655))
leaf = corner & ((a[..., 2] < a[..., 1] + 25) | (a[..., 2] < 150)) & ~(a.min(2) > 150)
grown = np.asarray(Image.fromarray((leaf * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 0
bare = np.where((grown & corner)[..., None], sky[:, None], a)
rows = np.linspace(0, CUT, CUT + EXTRA)
top = np.stack([np.interp(rows, np.arange(H), sky[:, k]) for k in range(3)], 1)[:, None]
out = np.concatenate([np.broadcast_to(top, (CUT + EXTRA, W, 3)), bare[CUT:]], 0).copy()
al = soft(leaf, .8)[..., None]
out[:215] = out[:215] * (1 - al[:215]) + a[:215] * al[:215]
save(Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)), f'{IMG}/backgrounds/background_world_bubble_garden.webp', quality=90)

# Logo: everything the sky cannot reach from outside. Bubbles are listed, as the blue ones look like sky.
X, Y = 140, 100
crop = Image.open(f'{REF}/home_mockup.png').convert('RGB').crop((X, Y, X + 670, Y + 412))
c = np.asarray(crop).astype(np.float32); h, w = c.shape[:2]
k = 4; m = Image.new('L', (w * k, h * k)); d = ImageDraw.Draw(m)
for x, y, r in [(120, 508, 69), (203, 610, 86), (340, 697, 80), (485, 731, 78), (632, 723, 76), (790, 724, 82), (950, 695, 81), (1073, 589, 85), (715, 616, 82), (1060, 505, 80)]:
    d.ellipse([v * k / 2 for v in (x - r, y - r, x + r, y + r)], fill=255)
balls = np.asarray(m.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255
barrier = np.where((balls > .5) | (c[..., 0] > 200) | (c[..., 2] < 150), 255, 0).astype(np.uint8)
barrier[:14] = 0; barrier[270:, :35] = 0; barrier[180:, 580:] = np.where(balls[180:, 580:] > .5, 255, np.where((yy[180:h, 580:w] < 245), barrier[180:, 580:], 0))
barrier[:240, 657:] = 0; barrier[170:, :12] = 0
flood = Image.fromarray(barrier).copy()
for p in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w // 2, 1), (w // 2, h - 1)]:
    if flood.getpixel(p) == 0: ImageDraw.floodfill(flood, p, 128)
solid = Image.fromarray(np.where(np.asarray(flood) != 128, 255, 0).astype(np.uint8)).copy()
ImageDraw.floodfill(solid, (300, 200), 64)  # keep the logo's own piece only
alpha = soft((np.asarray(solid) == 64) & (yy[:h, :w] < 404), .7)
box = Image.fromarray((alpha * 255).astype(np.uint8)).getbbox()
logo = Image.fromarray(np.dstack([c, alpha * 255]).astype(np.uint8)).crop(box)
save(logo, f'{IMG}/ui/logo.webp', quality=92)

# Achievements: calm sky for the list, with the meadow's leaves above and its flowers below, joined by drawn hills and bushes.
TALL, LINE = 1840, 1390  # LINE is the row of the painting where its grass starts
top = TALL - (H - LINE)
y = np.arange(TALL)
sky3 = np.stack([np.interp(y, [0, 900, top - 120, TALL], v) for v in ([8, 14, 96, 150], [62, 110, 200, 226], [205, 226, 250, 252])], 1)
out = np.repeat(sky3[:, None], W, 1).astype(np.float32)
out[:215] = out[:215] * (1 - al[:215]) + a[:215] * al[:215]
out[top:] = a[LINE:]
rng = np.random.default_rng(4)
def bush(cx, cy, w, h, n):
    """Clump of leaves, darker below."""
    s = f'<ellipse cx="{cx}" cy="{cy}" rx="{w * .8}" ry="{h * .8}" fill="#1f7d1c"/>'
    pts = sorted(((rng.uniform(-1, 1), rng.uniform(-1, .8)) for _ in range(n)), key=lambda p: p[1])
    for u, v in pts:
        if u * u + v * v > 1: continue
        ang = np.degrees(np.arctan2(v - .6, u)) + rng.uniform(-22, 22); c = ('#7ed52c', '#5cbf25', '#3fa321', '#2b8a1e')[min(3, int((v + 1) * 2))]
        s += f'<path transform="translate({cx + u * w:.0f} {cy + v * h:.0f}) rotate({ang:.0f})" d="M-26 0Q0 -24 36 0Q0 24 -26 0Z" fill="{c}" stroke="#1c6e14" stroke-width="1.5"/><path transform="translate({cx + u * w:.0f} {cy + v * h:.0f}) rotate({ang:.0f})" d="M-18 -2Q2 -13 24 -2" stroke="#d6ff8a" stroke-width="2.500" fill="none" opacity=".45"/>'
    return s
def cloud(x, y, k): return f'<g transform="translate({x} {y}) scale({k})" fill="#fff"><ellipse cx="0" cy="0" rx="120" ry="26"/><circle cx="-40" cy="-24" r="40"/><circle cx="18" cy="-40" r="52"/><circle cx="68" cy="-14" r="32"/></g>'
import io, subprocess
def art(body):
    r = subprocess.run(['rsvg-convert'], input=f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{TALL}">{body}</svg>'.encode(), capture_output=True, check=True)
    return Image.open(io.BytesIO(r.stdout)).convert('RGBA')
T = top
far = art(f'<defs><linearGradient id="h" x2="0" y2="1"><stop offset="0" stop-color="#3f9fe0"/><stop offset="1" stop-color="#8fdcf0"/></linearGradient><linearGradient id="n" x2="0" y2="1"><stop offset="0" stop-color="#2fae7a"/><stop offset="1" stop-color="#7fd65a"/></linearGradient></defs>'
    f'<g opacity=".55">{cloud(70, 430, 1.1)}{cloud(880, 400, 1.2)}</g><g opacity=".5">{cloud(690, T - 250, 1)}{cloud(190, T - 330, .7)}</g>'
    f'<path d="M0 {T-150}Q90 {T-230} 190 {T-150}T400 {T-90}Q520 {T-70} 600 {T-130}T790 {T-190}T941 {T-130}V{T+20}H0Z" fill="url(#h)"/>'
    f'<path d="M0 {T-60}Q170 {T-120} 330 {T-50}T620 {T-46}T941 {T-90}V{T+6}H0Z" fill="url(#n)"/>')
im = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).convert('RGBA')
far.paste((0, 0, 0, 0), (0, T + 2, W, TALL)); im.alpha_composite(far)
im.alpha_composite(art(bush(30, T - 10, 150, 95, 150) + bush(195, T + 4, 80, 44, 60) + bush(915, T - 20, 160, 110, 170) + bush(745, T + 4, 80, 46, 60)))
save(im.convert('RGB'), f'{IMG}/backgrounds/background_achievements.webp', quality=90)
