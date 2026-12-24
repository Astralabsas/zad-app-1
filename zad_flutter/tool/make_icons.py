"""Builds the pictures in zad_flutter/assets/icons/: one per value of
`ZadIconArt` and `ZadProductArt` (shared/worlds/art/zad_art_kinds.dart).

Run: python3 tool/make_icons.py  (needs Pillow and a connection)

They are Microsoft's Fluent Emoji, the 3D set (MIT, see
assets/icons/LICENSE.txt), from one fixed commit. To change a picture, change
its name here, run this again and look at the result; no Dart changes.
"""
import io
import os
import re
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

REPO = ('https://raw.githubusercontent.com/microsoft/fluentui-emoji/'
        '1ffb34c752ecf5d402f04cfb4b392c77f57c54bc/')
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'icons')
# The largest drawn size is 64, on a phone with three pixels to a point.
SIDE = 192

ICONS = {
    'alarm': 'Alarm clock',
    'bank': 'Bank',
    'beads': 'Prayer beads',
    'bell': 'Bell',
    'blood': 'Drop of blood',
    'bolt': 'High voltage',
    'brain': 'Brain',
    'calendar': 'Spiral calendar',
    'camera': 'Camera with flash',
    'car': 'Automobile',
    'cart': 'Shopping bags',
    'chart': 'Bar chart',
    'chat': 'Speech balloon',
    'check': 'Check mark button',
    'clapper': 'Clapper board',
    'coin': 'Coin',
    'compass': 'Compass',
    'crown': 'Crown',
    'download': 'Inbox tray',
    'drop': 'Droplet',
    'family': 'Busts in silhouette',
    'flame': 'Fire',
    'folder': 'Card index dividers',
    'fuel': 'Fuel pump',
    'gamepad': 'Video game',
    'gear': 'Gear',
    'gift': 'Wrapped gift',
    'heart': 'Red heart',
    'house': 'House with garden',
    'idcard': 'Identification card',
    'jar': 'Jar',
    'ledger': 'Ledger',
    'lock': 'Locked',
    'mic': 'Studio microphone',
    'moon': 'Crescent moon',
    'mosque': 'Mosque',
    'noads': 'Prohibited',
    'palette': 'Artist palette',
    'pantry': 'Canned food',
    'person': 'Bust in silhouette',
    'pill': 'Pill',
    'pin': 'Round pushpin',
    'plug': 'Electric plug',
    'pot': 'Pot of food',
    'prescription': 'Memo',
    'puzzle': 'Puzzle piece',
    'receipt': 'Receipt',
    'repeat': 'Repeat button',
    'school': 'Backpack',
    'seed': 'Chestnut',
    'shield': 'Shield',
    'sleep': 'Zzz',
    'snow': 'Snowflake',
    'sos': 'Sos button',
    'sprout': 'Seedling',
    'star': 'Star',
    'stethoscope': 'Stethoscope',
    'store': 'Convenience store',
    'sun': 'Sun',
    'support': 'Ring buoy',
    'tag': 'Label',
    'target': 'Bullseye',
    'tasks': 'Check box with check',
    'tooth': 'Tooth',
    'trash': 'Wastebasket',
    'travel': 'Airplane',
    'tree': 'Deciduous tree',
    'trend': 'Chart increasing',
    'trophy': 'Trophy',
    'wrench': 'Toolbox',
}

PRODUCTS = {
    'airfryer': 'Cooking',
    'ball': 'Soccer ball',
    'basket': 'Basket',
    'blender': 'Electric plug',
    'box': 'Package',
    'bread': 'Bread',
    'canned': 'Canned food',
    'chicken': 'Poultry leg',
    'chickpeas': 'Beans',
    'coffee': 'Hot beverage',
    'detergent': 'Soap',
    'drinks': 'Beverage box',
    'eggs': 'Egg',
    'fish': 'Fish',
    'fruit': 'Red apple',
    'koshari': 'Curry rice',
    'meat': 'Cut of meat',
    'medicine': 'Pill',
    'milk': 'Glass of milk',
    'oil': 'Olive',
    'pasta': 'Spaghetti',
    'rice': 'Cooked rice',
    'salad': 'Green salad',
    'shampoo': 'Lotion bottle',
    'tissue': 'Roll of paper',
    'tomato': 'Tomato',
    'vegetables': 'Carrot',
    'vinegar': 'Jar',
}

# Black figures vanish at night and a white balloon by day: these three take
# the app's own colours, dark to light.
RECOLOUR = {
    'person': ('#0B5B45', '#17B588', '#A9F0D3'),
    'family': ('#5B1A5E', '#B83A94', '#F5B6DD'),
    'chat': ('#0A6B50', '#15B687', '#7FEBC4'),
}


def rgb(hex_):
    return [int(hex_[i:i + 2], 16) for i in (1, 3, 5)]


def recolour(im, stops):
    """Maps the picture's own darkest-to-lightest range onto [stops]."""
    alpha = im.getchannel('A')
    grey = im.convert('L')
    solid = alpha.point(lambda a: 255 if a > 200 else 0)
    seen = [v for v, n in enumerate(grey.histogram(solid)) for _ in range(n)]
    low, high = seen[len(seen) // 50], seen[-len(seen) // 50]
    a, b, c = map(rgb, stops)
    tables = []
    for ch in range(3):
        for v in range(256):
            t = min(1, max(0, (v - low) / (high - low)))
            x, y, t = (a, b, t * 2) if t < .5 else (b, c, t * 2 - 1)
            tables.append(round(x[ch] + (y[ch] - x[ch]) * t))
    out = Image.merge('RGB', [grey] * 3).point(tables)
    out.putalpha(alpha)
    return out


def source(name):
    slug = re.sub(r'[^a-z0-9]+', '_', name.lower())
    path = f'assets/{name}/3D/{slug}_3d.png'
    with urllib.request.urlopen(REPO + urllib.parse.quote(path)) as r:
        return Image.open(io.BytesIO(r.read())).convert('RGBA')


def build(file, name):
    im = source(name)
    if file in RECOLOUR:
        im = recolour(im, RECOLOUR[file])
    im = im.resize((SIDE, SIDE), Image.LANCZOS)
    im.save(os.path.join(OUT, f'{file}.webp'), quality=88, method=6)


def main():
    os.makedirs(OUT, exist_ok=True)
    files = {**ICONS, **{f'product_{k}': v for k, v in PRODUCTS.items()}}
    with ThreadPoolExecutor(8) as pool:
        list(pool.map(build, files, files.values()))
    with urllib.request.urlopen(REPO + 'LICENSE') as r:
        text = r.read().decode()
    with open(os.path.join(OUT, 'LICENSE.txt'), 'w') as f:
        f.write('Fluent Emoji (https://github.com/microsoft/fluentui-emoji)\n\n'
                + '\n'.join(line.strip() for line in text.splitlines()) + '\n')


if __name__ == '__main__':
    main()
