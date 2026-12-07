"""The Mausoleum's three lights as bubble orbs (the user 2026-12-06): a see-through glass bubble of each colour with a
bright core of light inside, a white gloss up top-left, a thin rim and a faint reflection low on the right.
Drawn in code (no AI art): python tools/make_bubble_orbs.py -> assets/Puppet/Events/event_bubble_orb_<red|blue|green>.png
"""
import math
import os
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'Puppet', 'Events')
N = 512  # final size
SS = 2  # supersampling
COLOURS = {'red': (255, 82, 64), 'blue': (80, 150, 255), 'green': (90, 255, 130)}


def bubble(col):
    s = N * SS
    c = s / 2.0
    r = s * 0.44
    img = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    px = img.load()
    for y in range(s):
        for x in range(s):
            d = math.hypot(x - c, y - c) / r
            if d > 1.0:
                continue
            edge = d ** 3.2  # (glass is thin in the middle, thick at the rim)
            core = max(0.0, 1.0 - d / 0.55) ** 1.6  # (the light inside)
            hot = max(0.0, 1.0 - d / 0.16) ** 2  # (a small white-hot centre)
            a = 0.2 + 0.6 * edge + 0.75 * core
            k = 0.5 + 0.5 * edge
            lit = [col[i] * k * (1.0 - core) + (col[i] * 0.75 + 255 * 0.25) * core for i in range(3)]
            rr, gg, bb = [lit[i] * (1.0 - hot) + 255 * hot for i in range(3)]
            px[x, y] = (int(min(255, rr)), int(min(255, gg)), int(min(255, bb)), int(min(255, a * 255)))
    # the rim
    rim = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    dr = ImageDraw.Draw(rim)
    w = int(s * 0.012)
    dr.ellipse([c - r, c - r, c + r, c + r], outline=(255, 255, 255, 150), width=w)
    rim = rim.filter(ImageFilter.GaussianBlur(s * 0.004))
    img = Image.alpha_composite(img, rim)
    # the gloss, up top-left, and a soft reflection low on the right
    gl = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    dg = ImageDraw.Draw(gl)
    gx, gy = c - r * 0.38, c - r * 0.45
    dg.ellipse([gx - r * 0.3, gy - r * 0.17, gx + r * 0.3, gy + r * 0.17], fill=(255, 255, 255, 215))
    gl = gl.rotate(32, center=(gx, gy), resample=Image.BICUBIC)
    gl = gl.filter(ImageFilter.GaussianBlur(s * 0.012))
    dg2 = ImageDraw.Draw(gl)
    dg2.ellipse([gx - r * 0.07, gy - r * 0.05, gx + r * 0.05, gy + r * 0.04], fill=(255, 255, 255, 255))
    refl = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    da = ImageDraw.Draw(refl)
    da.arc([c - r * 0.82, c - r * 0.82, c + r * 0.82, c + r * 0.82], 10, 70, fill=(255, 255, 255, 120), width=int(s * 0.03))
    refl = refl.filter(ImageFilter.GaussianBlur(s * 0.01))
    img = Image.alpha_composite(img, gl)
    img = Image.alpha_composite(img, refl)
    return img.resize((N, N), Image.LANCZOS)


for name, col in COLOURS.items():
    path = os.path.join(OUT, 'event_bubble_orb_%s.png' % name)
    bubble(col).save(path)
    print('wrote', path)
