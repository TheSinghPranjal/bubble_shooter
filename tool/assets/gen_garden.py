"""Lifts the painted Bubble Garden out of the gameplay mockup: removes the UI, rebuilds sky and grass behind it, exports WebP.
Usage: python3 tool/assets/gen_garden.py"""
import os
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OUT = f'{ROOT}/tool/assets/reference/garden_previous.webp'  # superseded in the game by gen_meadow.py
X0, X1, Y0, Y1 = 23, 826, 40, 1806  # the screen inside the phone frame and the board's edge lines
src = Image.open(f'{ROOT}/tool/assets/reference/gameplay_mockup.png').convert('RGB')
W, H = src.size
a = np.asarray(src).astype(np.float32)
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
smooth = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))

def fill(img, hole):
    """Smooth fill: coarse to fine averages of the known pixels, then relaxation."""
    h, w = hole.shape
    if min(h, w) <= 4 or not hole.any():
        k = ~hole
        return np.where(hole[..., None], img[k].mean(0) if k.any() else 0, img)
    H2, W2 = (h + 1) // 2, (w + 1) // 2
    p = np.pad(np.where(hole[..., None], 0, img), ((0, H2*2-h), (0, W2*2-w), (0, 0))); k = np.pad((~hole).astype(np.float32), ((0, H2*2-h), (0, W2*2-w)))
    s = p.reshape(H2, 2, W2, 2, 3).sum((1, 3)); n = k.reshape(H2, 2, W2, 2).sum((1, 3))
    small = fill(s / np.maximum(n, 1)[..., None], n == 0)
    out = np.where(hole[..., None], np.repeat(np.repeat(small, 2, 0), 2, 1)[:h, :w], img)
    for _ in range(40):
        q = np.pad(out, ((1, 1), (1, 1), (0, 0)), mode='edge')
        out = np.where(hole[..., None], (q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:]) / 4, out)
    return out

# Everything that is not scenery.
m = Image.new('L', (W, H)); d = ImageDraw.Draw(m)
for x, y in [(498, 993), (485, 1029), (475, 1065), (467, 1099), (460, 1122), (453, 1154), (447, 1193), (440, 1233), (434, 1266)]: d.ellipse((x-17, y-17, x+17, y+17), fill=255)
for box in [(362, 1274, 488, 1440), (306, 1416, 534, 1556), (174, 1392, 306, 1520), (528, 1372, 699, 1512)] + [(x, 1558, x+146, 1708) for x in (82, 260, 440, 619)]: d.rounded_rectangle(box, 24, fill=255)
hole = np.asarray(m) > 0
dash = (a.min(2) > 175) & (np.abs(yy - 1236) < 7)
hole |= np.asarray(Image.fromarray((dash * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 0
flood = src.copy()
for p in [(17, 41), (833, 41), (17, 1805), (833, 1805), (5, 900), (849, 900)]: ImageDraw.floodfill(flood, p, (255, 0, 255), thresh=70)
diff = np.asarray(flood).astype(int)
hole |= np.asarray(Image.fromarray(((diff == (255, 0, 255)).all(2) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(11))) > 0

# Sky as it was, and the brighter sky it should be without the board's tint.
def ramp(stops):
    ys = [s[0] for s in stops]
    return np.stack([np.interp(yy[:, 0], ys, [s[1][k] for s in stops]) for k in range(3)], 1)[:, None, :].astype(np.float32)
low = [(900, (44, 156, 239)), (960, (66, 174, 249)), (1020, (95, 194, 252)), (1080, (125, 210, 253)), (1140, (142, 216, 252))]
was = ramp([(660, (1, 90, 182)), (720, (3, 105, 199)), (780, (15, 120, 214)), (840, (29, 137, 227)), (870, (36, 147, 234))] + low)
sky = ramp([(40, (1, 137, 252)), (350, (22, 160, 253)), (700, (36, 162, 250))] + low)
out = fill(a[:, X0:X1], hole[:, X0:X1]); full = a.copy(); full[:, X0:X1] = out; out = full
# Across the horizon a smooth fill smears hill into sky; join each row's two sides instead.
for y in range(1080, 1180):
    xs = np.flatnonzero(hole[y, 420:500]) + 420
    if len(xs):
        l, r_ = xs[0] - 1, xs[-1] + 1; t = ((xs - l) / (r_ - l))[:, None]; out[y, xs] = a[y, l] * (1 - t) + a[y, r_] * t

lift = np.where((yy > 654) & (yy < 900) & (out[..., 2] > was[..., 2] - 30), 1.0, 0.0)[..., None]
lift = np.asarray(Image.fromarray((lift[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.8))).astype(np.float32)[..., None] / 255
cloud = np.clip((out[..., :1] - was[..., :1] - 6) / (235 - was[..., :1]), 0, 1) * lift * (yy < 850)[..., None]
clean = np.broadcast_to(sky, a.shape).copy()

# The sun, drawn afresh.
r = np.hypot(xx - 684, yy - 248)[..., None]
clean += (np.array([255, 244, 120], np.float32) - clean) * (.85 * np.exp(-np.maximum(r - 62, 0) / 30))
clean += (np.array([255, 236, 30], np.float32) - clean) * smooth((66 - r) / 5)
clean += (np.array([255, 250, 130], np.float32) - clean) * smooth((60 - np.hypot(xx - 668, yy - 226)[..., None]) / 60) * .7
def add_cloud(box, at, k, strength=1.0, flip=False):
    c = Image.fromarray((cloud[box[1]:box[3], box[0]:box[2], 0] * 255).astype(np.uint8))
    if flip: c = c.transpose(Image.FLIP_LEFT_RIGHT)
    c = c.resize((round(c.width*k), round(c.height*k)), Image.LANCZOS)
    layer = Image.new('L', (W, H)); layer.paste(c, at)
    al = np.clip(np.asarray(layer).astype(np.float32)[..., None] / 255 * 1.25 * strength, 0, 1)
    clean[:] = clean + (np.array([244, 251, 255], np.float32) - clean) * al
puff = (70, 660, 280, 752)
add_cloud(puff, (-60, 186), 1.15); add_cloud(puff, (330, 300), .7, .75, True)
clean += (np.array([240, 249, 255], np.float32) - clean) * np.clip(cloud * 1.2, 0, 1)

# Scenery over sky. Below 900 the painting's own sky already matches.
scenery = np.where(yy[..., None] >= 900, 1.0, np.where(yy[..., None] > 700, 1 - lift, 0.0))
leaf = np.clip((out[..., 1] - out[..., 2] * .80 - 4) / 26, 0, 1) * (((yy < 168) & (xx < 168)) | ((yy < 215) & (xx > 730))) * (r[..., 0] > 118)
clock = (xx > 131) & (yy > 84) & (yy < 124) & (xx < 215)
leaf = np.where(clock, 0, leaf)
scenery = np.maximum(scenery, np.asarray(Image.fromarray((leaf * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.6)))[..., None] / 255)
final = clean * (1 - scenery) + out * scenery

# Give the rebuilt grass the grain of the painted grass around it.
patch = a[1300:1370, 520:650]; blur = np.asarray(Image.fromarray(patch.astype(np.uint8)).filter(ImageFilter.GaussianBlur(5))).astype(np.float32)
grain = patch - blur; tile = np.concatenate([grain, grain[::-1]], 0); tile = np.concatenate([tile, tile[:, ::-1]], 1)
tile = np.tile(tile, (H // tile.shape[0] + 1, W // tile.shape[1] + 1, 1))[:H, :W]
final += tile * (hole & (yy > 1250))[..., None]

im = Image.fromarray(np.clip(final, 0, 255).astype(np.uint8)).crop((X0, Y0, X1, Y1))
im = im.resize((1080, round(1080 * im.height / im.width)), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.6, 70, 2))
im.save(OUT, quality=88, method=6); print(im.size, os.path.getsize(OUT) // 1024, 'KB')
