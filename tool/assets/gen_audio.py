"""Synthesises every sound effect and music loop from scratch. Usage: python3 tool/assets/gen_audio.py"""
import os, subprocess, wave
from concurrent.futures import ThreadPoolExecutor
import numpy as np
SR = 44100; ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'audio')
rng = np.random.default_rng(7)
T = lambda d: np.arange(int(SR*d))/SR
def env(n, a=.004, d=.2): t = np.arange(n)/SR; return np.minimum(1, t/a)*np.exp(-t/d)
def sweep(f0, f1, d, dec, shape='sin', a=.004):
    t = T(d); f = f0*(f1/f0)**(t/d); p = 2*np.pi*np.cumsum(f)/SR
    w = np.sin(p) if shape == 'sin' else np.sin(p)+.3*np.sin(2*p)+.15*np.sin(3*p); return w*env(len(t), a, dec)
def noise(d, dec, lp=.2, a=.002):
    x = rng.standard_normal(int(SR*d)); k = max(1, int(1/lp)); x = np.convolve(x, np.ones(k)/k, 'same'); return x/np.max(abs(x))*env(len(x), a, dec)
def note(m, d=.4, dec=.18): f = 440*2**((m-69)/12); t = T(d); return (np.sin(2*np.pi*f*t)+.35*np.sin(4*np.pi*f*t)*np.exp(-t/.06)+.12*np.sin(6*np.pi*f*t)*np.exp(-t/.03))*env(len(t), .004, dec)
def mix(*parts):
    n = max(int(o*SR)+len(x) for o, x in parts); y = np.zeros(n)
    for o, x in parts: i = int(o*SR); y[i:i+len(x)] += x
    return y
def seq(ms, step, dec=.18, d=.5): return mix(*[(i*step, note(m, d, dec)) for i, m in enumerate(ms)])
def wav(p, y, peak):
    f = min(200, len(y)//4); y = y.copy(); y[-f:] *= np.linspace(1, 0, f); y = y/np.max(abs(y))*peak
    with wave.open(p, 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y*32767).astype('<i2').tobytes())
SFX = {
 'launch': lambda: mix((0, sweep(260, 720, .16, .07)), (0, .3*noise(.1, .03))), 'bounce': lambda: sweep(520, 340, .1, .04), 'attach': lambda: mix((0, sweep(300, 170, .1, .04)), (0, .25*noise(.04, .01))),
 'pop': lambda: mix((0, sweep(500, 1300, .09, .035)), (0, .35*noise(.05, .012, .6))), 'multi_pop': lambda: mix(*[(i*.045, sweep(480+i*110, 1250+i*170, .09, .035)) for i in range(6)], (0, .3*noise(.2, .06, .5))),
 'fall': lambda: sweep(900, 220, .42, .2), 'bomb': lambda: mix((0, 1.2*sweep(160, 38, .8, .25, 'x')), (0, noise(.8, .18, .08))), 'fireball': lambda: mix((0, noise(.9, .35, .12, .15)), (0, .6*sweep(120, 420, .8, .4, 'x', .1))),
 'booster_select': lambda: seq([72, 79], .07), 'charge_ready': lambda: seq([67, 72, 76, 84], .07), 'level_complete': lambda: mix((0, seq([60, 64, 67, 72], .11, .3, .9)), (.44, note(76, 1.2, .5)), (.44, note(79, 1.2, .5)), (.44, note(84, 1.2, .5))),
 'level_failed': lambda: seq([67, 65, 62, 57], .2, .3, .8), 'star': lambda: seq([79, 84, 91], .06, .25, .6), 'coin': lambda: seq([88, 93], .06, .12, .3), 'button': lambda: sweep(640, 860, .06, .025), 'daily_reward': lambda: seq([72, 76, 79, 84, 88, 91], .08, .3, .8),
 'wrong': lambda: sweep(220, 130, .28, .12, 'x'), 'shatter': lambda: mix((0, noise(.25, .06, .9)), *[(i*.02, .4*note(96+i*3, .2, .05)) for i in range(5)]), 'unlock': lambda: mix((0, .5*noise(.05, .01, .7)), (.06, seq([76, 83], .06))), 'danger': lambda: mix((0, sweep(330, 300, .16, .1)), (.2, sweep(330, 300, .16, .1)))}
def music(root, prog, bpm, bars, lead, minor=False, drums=0, seed=1, soft=False):
    r = np.random.default_rng(seed); b = 60/bpm; n = int(SR*b*4*bars); y = np.zeros(n+SR*3)
    def put(at, x, g): i = int(at*SR); y[i:i+len(x)] += x*g
    sc = [0, 3, 5, 7, 10] if minor else [0, 2, 4, 7, 9]; motif = [[int(v) if r.random() < lead else None for v in r.integers(0, 8, 8)] for _ in range(4)]
    for bar in range(bars):
        c = prog[bar % len(prog)]; t0 = bar*4*b; third = c[1]
        for m in (0, third, 7): x = note(root+c[0]+m, 4*b, 1.6 if soft else 1.0); put(t0, x, .16)
        for i in range(4 if soft else 8):
            st = 4/(4 if soft else 8); put(t0+i*st*b, note(root+12+c[0]+[0, third, 7, 12, 7, third, 7, 12][i], .5, .2), .13)
        put(t0, note(root-12+c[0], 2*b, .6), .4); put(t0+2*b, note(root-12+c[0]+(0 if soft else 7), 2*b, .5), .32)
        for i, v in enumerate(motif[[0, 1, 0, 2, 0, 1, 3, 2][bar % 8]]):
            if v is not None: put(t0+i*.5*b, note(root+24+sc[v % 5]+12*(v//5), .7, .3), .2)
        for i in range(8 if drums else 0):
            if i % (4 if drums == 1 else 2) == 0: put(t0+i*.5*b, sweep(130, 45, .16, .06), .45)
            if i % 4 == 2: put(t0+i*.5*b, noise(.12, .04, .5), .16*drums)
            put(t0+i*.5*b, noise(.04, .012, .9), .06)
    y[:len(y)-n] += y[n:]  # wrap the tail so the loop is seamless
    return y[:n]
M, m = 4, 3
MUSIC = {'theme_main': (60, [(0, M), (9, m), (5, M), (7, M)], 104, 16, .62, False, 1, 3), 'music_campaign': (62, [(0, M), (5, M), (9, m), (7, M)], 96, 16, .5, False, 1, 11), 'ambience_classic': (57, [(0, M), (4, m), (5, M), (5, M)], 72, 12, .32, False, 0, 5, True), 'music_arcade': (57, [(0, m), (8, M), (3, M), (10, M)], 126, 20, .66, True, 2, 21), 'music_color_rush': (64, [(0, m), (5, m), (8, M), (10, M)], 140, 24, .72, True, 2, 34)}
os.makedirs(f'{ROOT}/sfx', exist_ok=True); os.makedirs(f'{ROOT}/music', exist_ok=True)
for k, f in SFX.items(): wav(f'{ROOT}/sfx/{k}.wav', f(), .7)
tr = {k: music(*a) for k, a in MUSIC.items()}
def enc(k):
    p = f'{ROOT}/music/{k}'; wav(p+'.wav', tr[k], .6); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', p+'.wav', '-c:a', 'aac', '-b:a', '80k', p+'.m4a'], check=True); os.remove(p+'.wav')
with ThreadPoolExecutor(4) as ex: list(ex.map(enc, MUSIC))
print(len(SFX), 'sfx', len(MUSIC), 'tracks')
