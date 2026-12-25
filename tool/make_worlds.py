"""Adds worlds 17-100 to worlds.json and their names to both languages. Each reuses the art of one of the first sixteen
worlds in other colours: `recolor` is a 3x3 matrix, row by row, that keeps white white. Safe to run again.
Usage: python3 tool/make_worlds.py"""
import json, math, os, re
DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'data')
GREY, SATURATION = (.213, .715, .072), 1.12

def hue(degrees):
    """Hue rotation that keeps brightness, slightly more vivid."""
    c, n = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    k = ((-.213, -.715, .928), (.143, .140, -.283), (-.787, .715, .072))
    h = [[GREY[j] + c * ((i == j) - GREY[j]) + n * k[i][j] for j in range(3)] for i in range(3)]
    return [[SATURATION * h[i][j] + (1 - SATURATION) * GREY[j] for j in range(3)] for i in range(3)]

# The painted garden keeps a natural sky with these.
AUTUMN = [[.35, .75, -.1], [.3, .5, .2], [0, .1, .9]]
ROSE = [[.2, .9, -.1], [.5, .2, .3], [-.1, .4, .7]]
VIOLET = [[.3, .6, .1], [.6, .1, .3], [-.1, .7, .4]]
TEAL = [[.9, -.1, .2], [0, .9, .1], [0, .45, .55]]
NIGHT = [[.42, .05, .08], [.05, .45, .12], [.1, .15, .6]]

# Theme: (colours, English name, Hindi name) for each time it returns.
LOOKS = {
 'bubble_garden': [(AUTUMN, 'Autumn Garden', 'पतझड़ बाग़'), (ROSE, 'Coral Grove', 'मूँगिया उपवन'), (VIOLET, 'Violet Meadow', 'बैंगनी मैदान'), (NIGHT, 'Firefly Garden', 'जुगनू बाग़'), (TEAL, 'Mint Meadow', 'पुदीना मैदान')],
 'candy_valley': [(35, 'Peach Parlour', 'आड़ू महल'), (255, 'Blueberry Hills', 'ब्लूबेरी पहाड़ियाँ'), (165, 'Peppermint Park', 'पिपरमिंट पार्क'), (300, 'Grape Gumdrop', 'अंगूरी टॉफ़ी'), (120, 'Lime Lollipop', 'नींबू लॉलीपॉप')],
 'ocean_splash': [(75, 'Violet Reef', 'बैंगनी चट्टान'), (120, 'Coral Kingdom', 'मूँगा राज्य'), (300, 'Seaweed Bay', 'शैवाल खाड़ी'), (35, 'Deep Blue', 'गहरा नीला सागर'), (165, 'Sunset Sea', 'सूर्यास्त सागर'), (255, 'Turtle Lagoon', 'कछुआ लैगून')],
 'crystal_cave': [(75, 'Ruby Cavern', 'माणिक गुफ़ा'), (300, 'Sapphire Cave', 'नीलम गुफ़ा'), (120, 'Amber Mine', 'अंबर खदान'), (255, 'Jade Grotto', 'जेड कंदरा'), (35, 'Amethyst Hall', 'जामुनी महल'), (165, 'Topaz Tunnel', 'पुखराज सुरंग')],
 'rainbow_hills': [(165, 'Sunrise Hills', 'सूर्योदय पहाड़ियाँ'), (75, 'Lilac Rainbow', 'लाइलैक इंद्रधनुष'), (300, 'Minty Rainbow', 'पुदीना इंद्रधनुष'), (120, 'Pink Horizon', 'गुलाबी क्षितिज'), (255, 'Clover Hills', 'तिपतिया पहाड़ियाँ')],
 'cloud_kingdom': [(75, 'Rose Castle', 'गुलाबी क़िला'), (165, 'Golden Clouds', 'सुनहरे बादल'), (300, 'Aqua Palace', 'फ़िरोज़ी महल'), (35, 'Lavender Towers', 'लैवेंडर मीनारें'), (255, 'Emerald Castle', 'पन्ना क़िला')],
 'magic_forest': [(75, 'Moonshade Woods', 'चाँदछाया वन'), (165, 'Blossom Woods', 'बहार वन'), (120, 'Wizard Woods', 'जादूगर वन'), (255, 'Honey Forest', 'शहद वन'), (210, 'Redleaf Forest', 'लालपत्ता वन')],
 'frozen_lake': [(75, 'Lilac Glacier', 'लाइलैक हिमनद'), (165, 'Peach Peaks', 'आड़ू चोटियाँ'), (300, 'Mint Glacier', 'पुदीना हिमनद'), (120, 'Pink Snowfield', 'गुलाबी हिमक्षेत्र'), (35, 'Twilight Ice', 'साँझ की बर्फ़')],
 'starry_sky': [(75, 'Crimson Comet', 'लाल धूमकेतु'), (330, 'Blue Nebula', 'नीली नीहारिका'), (120, 'Copper Cosmos', 'ताम्र ब्रह्मांड'), (300, 'Teal Twilight', 'फ़िरोज़ी साँझ'), (35, 'Purple Galaxy', 'जामुनी आकाशगंगा'), (255, 'Infinity Sky', 'अनंत आकाश')],
 'lava_lagoon': [(165, 'Frostfire Peak', 'हिमज्वाला शिखर'), (75, 'Toxic Volcano', 'हरा ज्वालामुखी'), (255, 'Plasma Peak', 'प्लाज़्मा शिखर'), (120, 'Emerald Volcano', 'पन्ना ज्वालामुखी'), (300, 'Magenta Crater', 'मैजेंटा क्रेटर'), (210, 'Bluefire Isle', 'नीलज्वाला द्वीप')],
 'golden_desert': [(255, 'Pink Dunes', 'गुलाबी टीले'), (165, 'Sky Pyramids', 'आसमानी पिरामिड'), (75, 'Cactus Oasis', 'कैक्टस नख़लिस्तान'), (210, 'Lavender Sands', 'लैवेंडर रेत'), (120, 'Mint Mirage', 'पुदीना मरीचिका')],
 'emerald_jungle': [(75, 'Sapphire Jungle', 'नीलम जंगल'), (165, 'Orchid Jungle', 'ऑर्किड जंगल'), (255, 'Amber Temple', 'अंबर मंदिर'), (120, 'Violet Falls', 'बैंगनी झरना'), (210, 'Coral Canopy', 'मूँगिया वितान')],
 'moonlight_bay': [(75, 'Plum Harbour', 'आलूबुखारा बंदरगाह'), (300, 'Emerald Harbour', 'पन्ना बंदरगाह'), (120, 'Crimson Coast', 'लाल तट'), (35, 'Indigo Island', 'नील द्वीप'), (165, 'Amber Lighthouse', 'अंबर प्रकाशस्तंभ')],
 'aurora_peak': [(120, 'Scarlet Aurora', 'लाल ऑरोरा'), (255, 'Green Glow', 'हरी आभा'), (75, 'Violet Summit', 'बैंगनी शिखर'), (165, 'Copper Ridge', 'ताम्र पर्वतमाला'), (300, 'Jade Aurora', 'जेड ऑरोरा')],
 'dreamland': [(255, 'Bluebell Dreams', 'नीलपुष्प सपने'), (75, 'Peachy Dreams', 'आड़ू सपने'), (210, 'Minty Dreams', 'पुदीना सपने'), (300, 'Lullaby Land', 'लोरी लोक'), (165, 'Pistachio Skies', 'पिस्ता आकाश')],
 'cosmic_adventure': [(75, 'Red Planet', 'लाल ग्रह'), (300, 'Blue Planet', 'नीला ग्रह'), (120, 'Orange Orbit', 'नारंगी कक्षा'), (210, 'Green Galaxy', 'हरी आकाशगंगा'), (330, 'Rocket Harbour', 'रॉकेट बंदरगाह')],
}
THEMES = list(LOOKS)
# Each round visits the themes in its own order; the last round has the four that are left.
ORDER = [THEMES[(i * step + start) % 16] for step, start in [(5, 2), (3, 6), (7, 0), (11, 4), (13, 11)] for i in range(16)]
ORDER += ['ocean_splash', 'crystal_cave', 'lava_lagoon', 'starry_sky']

def accent(theme_accent, m):
    """The theme's name-plate colour in the new palette, dark enough for white text."""
    rgb = [int(theme_accent[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    out = [min(1, max(0, sum(a * b for a, b in zip(row, rgb)))) for row in m]
    light = lambda c: sum(k * (v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4) for k, v in zip((.2126, .7152, .0722), c))
    while 1.05 / (light(out) + .05) < 3.2: out = [v * .96 for v in out]
    return '#' + ''.join(f'{round(v * 255):02X}' for v in out)

path = f'{DATA}/worlds/worlds.json'; doc = json.load(open(path)); worlds = doc['worlds'][:16]; base = {w['key']: w['accent'] for w in worlds}
seen, names = {}, []
for n, theme in enumerate(ORDER, 17):
    look, en, hi = LOOKS[theme][seen.get(theme, 0)]; seen[theme] = seen.get(theme, 0) + 1
    m = look if isinstance(look, list) else hue(look); key = re.sub('[^a-z]+', '_', en.lower())
    worlds.append({'id': n, 'key': key, 'art': theme, 'recolor': [round(v, 4) for row in m for v in row], 'accent': accent(base[theme], m), 'file': f'world_{n:02d}.json'})
    names.append((f'world_{key}', en, hi))
assert len(worlds) == 100 and len({w['key'] for w in worlds}) == 100 and len({hi for _, _, hi in names}) == 84
assert all(a != b for a, b in zip(ORDER, ORDER[1:]))
text = json.dumps({'schema': 1, 'worlds': worlds}, indent=1, ensure_ascii=False)
open(path, 'w').write(re.sub(r'"recolor": \[([^\]]*)\]', lambda x: '"recolor": [' + ' '.join(x[1].split()) + ']', text) + '\n')
for code, column in (('en', 1), ('hi', 2)):
    p = f'{DATA}/l10n/{code}.json'; s = json.load(open(p)); fixed = {'world_map', 'world_complete', 'world_unlocked'}
    assert not fixed & {x[0] for x in names}
    s.update({x[0]: x[column] for x in names}); open(p, 'w').write(json.dumps(s, indent=1, ensure_ascii=False) + '\n')
print(len(worlds), 'worlds')
