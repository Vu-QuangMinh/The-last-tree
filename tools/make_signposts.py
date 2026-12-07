"""The Watchtower's country signposts (the user 2026-12-06): a wooden arrow plank nailed to a post, pointing west
(left), north (up) or east (right). Drawn in code (no AI art); the charcoal sketch on the plank is added in the game
(EventStage "sketch", MapBoard.sketch). python tools/make_signposts.py -> assets/Puppet/Events/event_sign_<west|north|east>.png
"""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'Puppet', 'Events')
SS = 2
WOOD = (150, 103, 58)
WOOD_DARK = (92, 60, 32)
EDGE = (58, 36, 18)
POST = (118, 80, 45)


def grain(img, box, seed, vertical=False):
    """Darker wavy lines along the plank, and a knot."""
    rnd = random.Random(seed)
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = box
    n = 9
    for k in range(n):
        pts = []
        for t in range(0, 101, 4):
            u = t / 100.0
            if vertical:
                y = y0 + (y1 - y0) * u
                x = x0 + (x1 - x0) * (k + 0.5) / n + math.sin(u * 7 + k) * 6 * SS + rnd.uniform(-1, 1) * SS
            else:
                x = x0 + (x1 - x0) * u
                y = y0 + (y1 - y0) * (k + 0.5) / n + math.sin(u * 6 + k * 1.7) * 5 * SS + rnd.uniform(-1, 1) * SS
            pts.append((x, y))
        d.line(pts, fill=WOOD_DARK + (110,), width=int(2.2 * SS))
    kx, ky = rnd.uniform(x0 + (x1 - x0) * 0.2, x0 + (x1 - x0) * 0.8), rnd.uniform(y0 + (y1 - y0) * 0.25, y0 + (y1 - y0) * 0.75)
    d.ellipse([kx - 10 * SS, ky - 6 * SS, kx + 10 * SS, ky + 6 * SS], outline=WOOD_DARK + (200,), width=int(3 * SS))


def sign(direction):
    w, h = 620 * SS, 760 * SS
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # the post
    px0, px1 = w / 2 - 34 * SS, w / 2 + 34 * SS
    d.rectangle([px0, 200 * SS, px1, h - 6 * SS], fill=POST, outline=EDGE, width=int(5 * SS))
    grain(img, (px0, 200 * SS, px1, h), 3, vertical=True)
    # the plank: an arrow
    if direction == 'north':
        x0, x1, y_tip, y_base, y1 = w / 2 - 150 * SS, w / 2 + 150 * SS, 18 * SS, 210 * SS, 560 * SS
        poly = [(w / 2, y_tip), (x1 + 50 * SS, y_base), (x1, y_base), (x1, y1), (x0, y1), (x0, y_base), (x0 - 50 * SS, y_base)]
        box = (x0, y_tip, x1, y1)
        vert = True
    else:
        y0, y1 = 120 * SS, 420 * SS
        tip, base, end = (18 * SS, 170 * SS, w - 18 * SS) if direction == 'west' else (w - 18 * SS, w - 170 * SS, 18 * SS)
        poly = [(tip, (y0 + y1) / 2), (base, y0 - 40 * SS), (base, y0), (end, y0), (end, y1), (base, y1), (base, y1 + 40 * SS)]
        box = (min(tip, end), y0 - 40 * SS, max(tip, end), y1 + 40 * SS)
        vert = False
    shadow = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).polygon([(x + 8 * SS, y + 10 * SS) for x, y in poly], fill=(0, 0, 0, 110))
    shadow = shadow.filter(ImageFilter.GaussianBlur(8 * SS))
    img = Image.alpha_composite(img, shadow)
    plank = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(plank).polygon(poly, fill=WOOD)
    grain(plank, box, {'west': 11, 'north': 12, 'east': 13}[direction], vertical=vert)
    mask = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask).polygon(poly, fill=255)
    clipped = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    clipped.paste(plank, (0, 0), mask)
    img = Image.alpha_composite(img, clipped)
    d = ImageDraw.Draw(img)
    d.polygon(poly, outline=EDGE, width=int(6 * SS))
    # a lighter bevel along the top edge, and two nails into the post
    if direction == 'north':
        nails = [(w / 2 - 110 * SS, 530 * SS), (w / 2 + 110 * SS, 530 * SS)]
    else:
        nx = end + (-40 * SS if direction == 'west' else 40 * SS)
        nails = [(nx, y0 + 38 * SS), (nx, y1 - 38 * SS)]
    for nx2, ny in nails:  # (at the plank's back end: the middle is for the charcoal sketch)
        d.ellipse([nx2 - 9 * SS, ny - 9 * SS, nx2 + 9 * SS, ny + 9 * SS], fill=(70, 70, 75), outline=(30, 30, 30), width=int(2 * SS))
        d.ellipse([nx2 - 4 * SS, ny - 5 * SS, nx2 + 1 * SS, ny], fill=(150, 150, 155))
    return img.resize((w // SS, h // SS), Image.LANCZOS)


for dirn in ['west', 'north', 'east']:
    p = os.path.join(OUT, 'event_sign_%s.png' % dirn)
    sign(dirn).save(p)
    print('wrote', p)
