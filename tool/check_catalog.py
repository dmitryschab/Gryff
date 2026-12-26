"""Checks assets/data/catalog.json and tool/plates/prompts.json.

Run from anywhere: python -I tool/check_catalog.py
Exit code 0 means no errors.
"""
import collections
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CATEGORIES = set('sushi pizza burger kebab curry thai vietnamese bowl swiss mexican mezze pasta ramen vegan sweet'.split())
ALLERGENS = set('gluten crustaceans egg fish peanuts soy milk nuts celery mustard sesame sulphites lupin molluscs'.split())
TAGS = {'vegetarian', 'vegan', 'spicy', 'new'}
MEAT = {'beef', 'veal', 'pork', 'chicken', 'lamb', 'bacon', 'ham', 'salami', 'nduja', 'mortadella', 'sausage', 'guanciale',
        'salmon', 'tuna', 'prawns', 'cod', 'anchovies', 'mussels', 'chashu', 'shrimp', 'shrimps', 'squid', 'crab'}
FISHY = {'fish', 'crustaceans', 'molluscs'}
PLATE_COLOURS = set('#FF9C8A #F7C548 #A8E6CF #A9CCFF #FF7A5C #CDB7FF #C5DB7A #FFE08A #FFB3CC #9BE3E6 #FFC49B #E8B79A'.split())
WEST, SOUTH, EAST, NORTH = 7.545, 47.528, 7.640, 47.592

R_KEYS = {'id': str, 'name': str, 'real': bool, 'cuisine': dict, 'categories': list, 'blurb': dict, 'address': str, 'district': str,
          'lat': float, 'lng': float, 'carFreeZone': bool, 'color': str, 'rating': float, 'ratingCount': int, 'priceLevel': int,
          'prepMinutes': int, 'minOrder': float, 'hours': (str, type(None)), 'heroPlates': list, 'menu': list}
I_KEYS = {'id': str, 'name': dict, 'desc': dict, 'price': float, 'image': (str, type(None)), 'popular': bool, 'tags': list,
          'allergens': (list, type(None)), 'origin': (dict, type(None)), 'alcohol': int, 'options': list}
O_KEYS = {'id': str, 'name': dict, 'min': int, 'max': int, 'choices': list}
C_KEYS = {'id': str, 'name': dict, 'price': float}

errors = []


def err(where, what):
    errors.append(f'{where}: {what}')


def keys(where, obj, spec):
    """Exact keys, right types. True if the object can be checked further."""
    if not isinstance(obj, dict) or set(obj) != set(spec):
        got = set(obj) if isinstance(obj, dict) else type(obj).__name__
        err(where, f'keys differ from the format: {got ^ set(spec) if isinstance(got, set) else got}')
        return False
    ok = True
    for k, t in spec.items():
        v = obj[k]
        good = isinstance(v, t) and not (isinstance(v, bool) and t is not bool)
        if t is float:
            good = isinstance(v, (int, float)) and not isinstance(v, bool)
        if not good:
            err(where, f'{k} has the wrong type: {v!r}')
            ok = False
    return ok


def text(where, t):
    if set(t) != {'en', 'de'}:
        return err(where, 'needs en and de')
    for lang, s in t.items():
        if not isinstance(s, str) or not s.strip():
            err(where, f'{lang} is empty')
            continue
        if s != s.strip() or '  ' in s:
            err(where, f'stray space in {s!r}')
        if re.search('[ß·•→–—]', s):
            err(where, f'forbidden character in {s!r}')
        if re.search(r'\b[A-ZÄÖÜ]{2,}\b', s):
            err(where, f'capitals-only word in {s!r}')
    if re.search(r'\b(Sie|Ihnen|Ihre?[nmrs]?)\b', str(t.get('de'))):
        err(where, 'formal address in German')


def unique(where, ids):
    for i, n in collections.Counter(ids).items():
        if n > 1:
            err(where, f'id {i} used {n} times')
        if not re.fullmatch(r'[a-z0-9_]+', i):
            err(where, f'bad id {i!r}')


def price(where, p, made_up):
    cents = round(p * 100)
    if p < 0 or abs(p * 100 - cents) > 1e-6:
        err(where, f'bad price {p}')
    elif made_up and cents % 100 not in (0, 50, 90):
        err(where, f'price {p} must end in .00, .50 or .90')


def check_options(where, options, made_up):
    unique(where, [o.get('id', '') for o in options])
    for o in options:
        w = f"{where}/{o.get('id')}"
        if not keys(w, o, O_KEYS):
            continue
        text(w, o['name'])
        n = len(o['choices'])
        if not (0 <= o['min'] <= o['max'] <= n and o['max'] >= 1 and n >= 2):
            err(w, f"min {o['min']}, max {o['max']} do not fit {n} choices")
        unique(w, [c.get('id', '') for c in o['choices']])
        for c in o['choices']:
            if keys(w, c, C_KEYS):
                text(w, c['name'])
                price(w, c['price'], made_up)


def check_item(where, i, r):
    made_up = not r['real']
    text(where, i['name'])
    text(where, i['desc'])
    price(where, i['price'], made_up)
    if i['price'] <= 0:
        err(where, 'price is zero')
    if i['alcohol'] not in (0, 16, 18):
        err(where, 'alcohol must be 0, 16 or 18')
    if set(i['tags']) - TAGS or len(set(i['tags'])) != len(i['tags']):
        err(where, f"bad tags {i['tags']}")
    if 'vegan' in i['tags'] and 'vegetarian' not in i['tags']:
        err(where, 'vegan needs the vegetarian tag too')
    al = i['allergens']
    if al is not None and (set(al) - ALLERGENS or len(set(al)) != len(al)):
        err(where, f'bad allergens {al}')
    if made_up and al is None:
        err(where, 'made-up restaurants state their allergens')
    if i['origin'] is not None:
        text(where, i['origin'])
    if 'vegan' in i['tags'] and set(al or []) & (FISHY | {'milk', 'egg'}):
        err(where, 'vegan, but has animal allergens')
    if 'vegetarian' in i['tags'] and (set(al or []) & FISHY or i['origin']):
        err(where, 'vegetarian, but has fish or a meat origin')
    # every dish with meat or fish says where it comes from
    said = ' '.join([i['name']['en'], i['desc']['en']]).lower()
    if made_up and 'vegetarian' not in i['tags'] and i['origin'] is None and set(re.findall('[a-z]+', said)) & MEAT:
        err(where, 'meat or fish without origin')
    if i['image'] not in (None, i['id']):
        err(where, 'image must be the item id')
    if i['popular'] and not i['image']:
        err(where, 'popular without image')
    check_options(where, i['options'], made_up)


def main():
    catalog = json.loads((ROOT / 'assets/data/catalog.json').read_text(encoding='utf-8'))
    prompts = json.loads((ROOT / 'tool/plates/prompts.json').read_text(encoding='utf-8'))
    rs = catalog['restaurants']
    unique('restaurants', [r.get('id', '') for r in rs])
    all_items, used, beer = [], set(), 0
    print(f"{'restaurant':<18}{'items':>6}{'images':>8}{'popular':>9}{'sections':>10}  price range")
    for n, r in enumerate(rs):
        w = r.get('id', f'#{n}')
        if not keys(w, r, R_KEYS):
            continue
        text(w, r['cuisine'])
        text(w, r['blurb'])
        if not r['categories'] or set(r['categories']) - CATEGORIES:
            err(w, f"bad categories {r['categories']}")
        if not (WEST < r['lng'] < EAST and SOUTH < r['lat'] < NORTH):
            err(w, 'outside the map box')
        if r['color'] not in PLATE_COLOURS:
            err(w, f"{r['color']} is not a plate colour")
        if n and rs[n - 1].get('color') == r['color']:
            err(w, 'same colour as the restaurant before')
        if not re.fullmatch(r'.+, 40\d\d Basel', r['address']):
            err(w, f"address {r['address']!r}")
        if not r['real'] and re.search(r'\d', r['address'].split(',')[0]):
            err(w, 'made-up restaurant with a house number')
        if not (1 <= r['rating'] <= 5 and r['ratingCount'] > 0 and 1 <= r['priceLevel'] <= 3 and 5 <= r['prepMinutes'] <= 60):
            err(w, 'rating, price level or minutes out of range')
        price(w, r['minOrder'], not r['real'])
        if r['hours'] is not None and not re.fullmatch(r'\d\d:\d\d-\d\d:\d\d(, \d\d:\d\d-\d\d:\d\d)*', r['hours']):
            err(w, f"hours {r['hours']!r}")
        unique(w, [s.get('id', '') for s in r['menu']])
        items = []
        for s in r['menu']:
            if not keys(f'{w}/section', s, {'id': str, 'name': dict, 'items': list}):
                continue
            text(f"{w}/{s['id']}", s['name'])
            if not s['items']:
                err(w, f"section {s['id']} is empty")
            for i in s['items']:
                if keys(i.get('id', w), i, I_KEYS):
                    items.append(i)
                    check_item(i['id'], i, r)
        all_items += items
        images = {i['image'] for i in items if i['image']}
        used |= images
        popular = sum(i['popular'] for i in items)
        beer += (not r['real']) and any(i['alcohol'] == 16 for i in items)
        if popular < 2:
            err(w, 'needs two popular items')
        if len(set(r['heroPlates'])) != 3 or set(r['heroPlates']) - images:
            err(w, f"heroPlates {r['heroPlates']}")
        if r['real']:
            if len(items) > 60 or len(images) > 22:
                err(w, 'more than 60 items or 22 images')
        elif not (9 <= len(items) <= 12 and len(images) <= 7 and 3 <= len(r['menu']) <= 5):
            err(w, f"{len(items)} items, {len(images)} images, {len(r['menu'])} sections")
        for name in images & set(prompts):
            if (prompts[name].get('restaurant'), prompts[name].get('color')) != (r['name'], r['color']):
                err(name, 'prompt has another restaurant or colour')
        ps = [i['price'] for i in items]
        print(f"{r['name']:<18}{len(items):>6}{len(images):>8}{popular:>9}{len(r['menu']):>10}  {min(ps):.2f} to {max(ps):.2f}")
    unique('items', [i['id'] for i in all_items])
    for name in used ^ set(prompts):
        err(name, 'image without prompt or prompt without image')
    for name, p in prompts.items():
        if set(p) != {'restaurant', 'color', 'plate', 'dish'} or not all(isinstance(v, str) and v for v in p.values()):
            err(name, 'prompt needs restaurant, color, plate and dish')
            continue
        words = len(p['dish'].split())
        if not 15 <= words <= 35:
            err(name, f'dish text has {words} words')
        if 'round' not in p['plate']:
            err(name, 'plate is not called round')
    car_free = sum(r.get('carFreeZone') is True for r in rs)
    if car_free != 2:
        err('restaurants', f'{car_free} in the car-free zone, not 2')
    if beer < 5:
        err('restaurants', f'only {beer} made-up ones sell beer or wine')
    tags = collections.Counter(t for i in all_items for t in i['tags'])
    print(f"\n{len(rs)} restaurants, {len(all_items)} items, {len(used)} images, {len(prompts)} prompts, "
          f"{sum(len(i['options']) for i in all_items)} option groups")
    print('tags: ' + ', '.join(f'{t} {c}' for t, c in tags.most_common()))
    print(f'car-free {car_free}, made-up with beer or wine {beer}')
    print(f'\n{len(errors)} errors')
    for e in errors:
        print('  ' + e)
    return 1 if errors else 0


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    sys.exit(main())
