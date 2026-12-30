#!/usr/bin/env python3
"""Renders the animated examples of the manual: Resources/demo-<name>.jpg, twelve frames of 480 x 320 on top of
each other. Needs numpy, scipy and Pillow. `demos.py brightness iso` renders only those.

Simulations, not test photos: exposure, blur and noise are computed on one photo or drawing. Films use the app's own
numbers, read from FilmLookParams.swift."""
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter, map_coordinates, rotate, zoom

HERE = Path(__file__).parent
W, H, N = 480, 320, 12
INK, ORANGE, PAPER = (24, 22, 20), (240, 138, 44), (255, 250, 240)
rng = np.random.default_rng(4)
T = np.linspace(0, 1, N)


def font(size):
    return ImageFont.truetype(str(HERE / 'photos/BarlowCondensed-SemiBold.ttf'), size)


def photo(name):
    im = Image.open(next((HERE / 'photos').glob(name + '.*'))).convert('RGB')
    w = min(im.width, im.height * 3 // 2)
    h = w * 2 // 3
    x, y = (im.width - w) // 2, (im.height - h) // 2
    return im.crop((x, y, x + w, y + h))


def arr(im, size=(W, H)):
    return np.asarray(im.resize(size, Image.LANCZOS), float) / 255


def expose(a, ev):
    return np.clip(np.clip(a, 0, 1) ** 2.2 * 2 ** ev, 0, 1) ** (1 / 2.2)


def crop(im, scale, cx=.5, cy=.5):
    w, h = im.width / scale, im.height / scale
    x = min(max(cx * im.width - w / 2, 0), im.width - w)
    y = min(max(cy * im.height - h / 2, 0), im.height - h)
    return np.asarray(im.resize((W, H), Image.BICUBIC, box=(x, y, x + w, y + h)), float) / 255


def iso_noise(a, iso):
    """Shot noise grows with the root of ISO; colours fade a little."""
    s = .011 * np.sqrt(iso / 50)
    grey = gaussian_filter(rng.normal(size=(H, W, 1)), (.6, .6, 0)) * 1.6
    color = gaussian_filter(rng.normal(size=(H, W, 3)), (1.1, 1.1, 0)) * 2.2
    out = a + s * (grey + .7 * color) * (.5 + .8 * np.sqrt(1 - a * .8))
    fade = min(.3, .05 * np.log2(iso / 50)) if iso > 50 else 0
    return np.clip(out + (out.mean(2, keepdims=True) - out) * fade, 0, 1)


# Films, as in ColorMatrix.swift and FilmProcessor.swift

def films():
    text = (HERE.parent / 'Packages/FilmCamCore/Sources/FilmCamCore/FilmLookParams.swift').read_text()
    looks = {}
    for name, body in re.findall(r'FilmLookParams\(name: "([^"]+)",(.*?)\)(?:,|\n    \])', text, re.S):
        looks[name] = {k: float(v) for k, v in re.findall(r'(\w+): (-?[\d.]+)', body)}
    return looks


def film(a, look, k=1.0, u=.48):
    g = lambda key: look.get(key, 0) * k
    con, sat = 1 + (look.get('contrast', 1) - 1) * k, 1 + (look.get('saturation', 1) - 1) * k
    a = halation(a, g('halation'), u)
    a = .5 + (a - .5) * con
    a = (a @ np.array([.2126, .7152, .0722]))[..., None] * (1 - sat) + a * sat
    a = a * [1 + .1 * g('warmth'), 1 - .1 * g('tint'), 1 - .1 * g('warmth')]
    a = .5 + (a - .5) * [1 + .25 * g('splitTone'), 1 - .25 * g('greenShadows'), 1 - .25 * g('splitTone')]
    lift = .15 * g('fade')
    a = np.clip(a * (1 - lift) + lift, 0, 1)
    a = leak(a, g('lightLeak'))
    a = vignette(a, g('vignette'))
    a = dust(a, g('dust'))
    return grain(a, g('grain'))


def screen(a, b):
    return 1 - (1 - a) * (1 - b)


def halation(a, k, u=.48):
    if not k:
        return a
    glow = gaussian_filter(np.clip(a.sum(2) * 5 / 3 - 4, 0, 1), 12 * u)[..., None]
    return screen(a, np.clip(glow * k * [1, .25, 0], 0, 1))


def leak(a, k):
    y, x = np.mgrid[:H, :W]
    t = np.clip(1 - np.hypot(x - W * 1.05, y - H * .3) / (W * .65), 0, 1)[..., None]
    return screen(a, t * k * [1, .45, .1])


def vignette(a, k):
    y, x = np.mgrid[:H, :W]
    t = np.clip((np.hypot(x - W / 2, y - H / 2) - .4 * H) / (np.hypot(W, H) / 2 - .4 * H), 0, 1)[..., None]
    return a * (1 - .7 * k * t)


def dust_sheet():
    im = Image.new('L', (W * 2, H * 2))
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(9)
    for _ in range(60):
        x, y, s = r.uniform(0, W * 2), r.uniform(0, H * 2), r.uniform(1.5, 4)
        d.ellipse((x, y, x + s, y + s), fill=180)
    for _ in range(4):
        p = r.uniform((60, 60), (W * 2 - 60, H * 2 - 60))
        q = [p + r.uniform(-45, 45, 2) for _ in range(3)]
        curve = [tuple((1 - t) ** 2 * q[0] + 2 * t * (1 - t) * q[1] + t * t * q[2]) for t in np.linspace(0, 1, 20)]
        d.line(curve, fill=140, width=2)
    return np.asarray(im.resize((W, H), Image.LANCZOS), float)[..., None] / 255


def dust(a, k):
    return screen(a, dust_sheet() * k) if k else a


GRAIN = rng.random((H, W, 1))


def grain(a, k):
    s = .5 + (GRAIN - .5) * .6 * k
    d = np.where(a <= .25, ((16 * a - 12) * a + 4) * a, np.sqrt(np.clip(a, 0, 1)))
    return np.where(s <= .5, a - (1 - 2 * s) * a * (1 - a), a + (2 * s - 1) * (d - a))


# Drawing

def finish(a, label='', note='', meter=None):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype('uint8'))
    d = ImageDraw.Draw(im, 'RGBA')
    if label:
        f, g = font(34), font(19)
        w = max(d.textlength(label, f), d.textlength(note, g) if note else 0) + 28
        h = 64 if note else 44
        d.rounded_rectangle((10, H - h - 10, 10 + w, H - 10), 9, fill=INK + (215,))
        d.text((24, H - h - 10 + 21), label, PAPER, f, 'lm')
        if note:
            d.text((24, H - 26), note, (226, 214, 194), g, 'lm')
    if meter is not None:
        x0, y0 = W - 176, 16
        d.rounded_rectangle((x0, y0, W - 12, y0 + 46), 8, fill=(182, 193, 162))
        for i in range(-3, 4):
            x = x0 + 82 + i * 22
            d.line((x, y0 + 26, x, y0 + (38 if i % 3 else 40)), INK, 2 if i % 3 else 3)
        d.line((x0 + 16, y0 + 39, x0 + 148, y0 + 39), INK, 2)
        x = x0 + 82 + min(max(meter, -3), 3) * 22
        d.polygon([(x - 8, y0 + 8), (x + 8, y0 + 8), (x, y0 + 22)], fill=INK)
    return im


def draw(paint, scale=2):
    im = Image.new('RGB', (W * scale, H * scale))
    d = ImageDraw.Draw(im)
    paint(d, scale)
    return np.asarray(im.resize((W, H), Image.LANCZOS), float) / 255


HOUSES = [(0, 130, '#d98c5f'), (130, 100, '#e8d5a3'), (230, 150, '#8fb0a9'), (380, 110, '#c96f5a'), (490, 140, '#efe3c8')]


def street(bike, camera=0.0):
    """A cyclist at `bike`, seen by a camera that has turned by `camera` (points)."""
    def paint(d, s):
        def R(x0, y0, x1, y1, c):
            d.rectangle((x0 * s, y0 * s, x1 * s, y1 * s), fill=c)
        R(0, 0, W, H, '#bcd6e6')
        for turn in range(-2, 3):
            for x, w, c in HOUSES:
                x += turn * 630 - camera
                if -w < x < W:
                    top = 40 + (w * 7) % 50
                    R(x, top, x + w, 220, c)
                    d.polygon([((x - 4) * s, top * s), ((x + w / 2) * s, (top - 26) * s), ((x + w + 4) * s, top * s)], fill='#6b4a3e')
                    for wx in range(14, int(w) - 20, 32):
                        for wy in range(int(top) + 16, 180, 40):
                            R(x + wx, wy, x + wx + 16, wy + 24, '#4d5b66')
                            R(x + wx + 2, wy + 2, x + wx + 14, wy + 11, '#dfeaf0')
        R(0, 220, W, 236, '#c9c2b6')
        R(0, 236, W, H, '#6f7277')
        for x in range(-2, 12):
            x = x * 90 - camera % 90
            R(x, 290, x + 45, 295, '#e9e6dd')
        X = lambda x: (bike - camera + x) * s
        L = lambda pts, c, w: d.line([(X(x), y * s) for x, y in pts], fill=c, width=int(w * s), joint='curve')
        for wheel in (-38, 38):
            d.ellipse((X(wheel - 27), 227 * s, X(wheel + 27), 281 * s), outline='#22201e', width=4 * s)
            for a in np.arange(3) * np.pi / 3 + (bike / 27):
                L([(wheel - 25 * np.cos(a), 254 - 25 * np.sin(a)), (wheel + 25 * np.cos(a), 254 + 25 * np.sin(a))], '#8a8a8a', 1)
        L([(-38, 254), (-14, 216), (26, 216), (38, 254)], '#f08a2c', 4)
        L([(-14, 216), (0, 254), (26, 216)], '#f08a2c', 4)
        L([(-38, 254), (0, 254)], '#f08a2c', 4)
        swing = np.sin(bike / 27)
        L([(-16, 206), (6 + 8 * swing, 226), (2 + 12 * swing, 256)], '#2f4a6d', 8)
        L([(-16, 206), (4 - 156 / 27 * swing, 172)], '#d8432f', 14)
        L([(4, 176), (24, 192), (30, 206)], '#d8432f', 7)
        d.ellipse((X(0), 142 * s, X(24), 166 * s), fill='#e8b893')
        d.pieslice((X(-3), 137 * s, X(27), 167 * s), 180, 360, fill='#22201e')
    return draw(paint)


def moving(travel, track=0.0, center=240.0):
    """Average of the light while the bike travels; `track` is how much of it the camera follows."""
    steps = max(1, min(40, int(abs(travel) / 1.6) + 1))
    total = 0
    for t in (np.arange(steps) + .5) / steps - .5:
        total = total + street(center + travel * t, travel * t * track) ** 2.2
    return (total / steps) ** (1 / 2.2)


def head(azimuth):
    """A plaster head, lit from the camera (0), the side (90) or behind (180)."""
    y, x = np.mgrid[:H, :W].astype(float)
    x, y = (x - W / 2) / 105, (y - H / 2 + 6) / 105
    bump = lambda cx, cy, sx, sy, h: h * np.exp(-((x - cx) / sx) ** 2 - ((y - cy) / sy) ** 2)
    base = 1 - (x / .92) ** 2 - (y / 1.22) ** 2
    inside = base > 0
    z = np.sqrt(np.clip(base, 0, None)) + bump(0, .1, .13, .3, .34) + bump(0, .26, .2, .11, .12) \
        - bump(-.33, -.12, .2, .12, .16) - bump(.33, -.12, .2, .12, .16) + bump(0, .58, .3, .07, .08) + bump(0, -.33, .6, .1, .06)
    gy, gx = np.gradient(z, 1 / 105)
    n = np.stack([-gx, -gy, np.ones_like(z)], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    a = np.radians(azimuth)
    light = np.clip(n @ np.array([np.sin(a) * .94, -.34, np.cos(a) * .94]), 0, 1)
    rim = np.clip(1 - base * 4.5, 0, 1) ** 2 * max(0, -np.cos(a)) * np.clip(.65 - y * .5 + x * np.sin(a), 0, 1.4)
    shade = .035 + .92 * light + 1.1 * rim
    behind = np.exp(-(x ** 2 + (y + .3) ** 2) / 2.4)
    back = .05 + .1 * behind * (1 + 1.6 * max(0, -np.cos(a)))
    v = gaussian_filter(np.where(inside, shade, back), .7)
    return np.clip(v[..., None] * [1, .95, .88], 0, 1) ** (1 / 2.2)


def snow():
    def paint(d, s):
        P = lambda pts, c: d.polygon([(x * s, y * s) for x, y in pts], fill=c)
        d.rectangle((0, 0, W * s, H * s), fill='#cfe0ee')
        P([(0, 170), (110, 90), (230, 165), (330, 100), (480, 170), (480, 320), (0, 320)], '#e6edf4')
        P([(0, 190), (200, 170), (480, 200), (480, 320), (0, 320)], '#f7f9fb')
        for x, h in ((60, 80), (110, 60), (400, 95), (440, 65)):
            for i in range(3):
                P([(x - 22 + i * 4, 205 - i * h / 4), (x, 205 - h * .5 - i * h / 4), (x + 22 - i * 4, 205 - i * h / 4)], '#5e7f72')
        for r, y in ((44, 250), (31, 190), (22, 146)):
            d.ellipse(((240 - r) * s, (y - r) * s, (240 + r) * s, (y + r) * s), fill='#fdfeff', outline='#c9d6e2', width=2 * s)
        P([(240, 146), (268, 152), (240, 156)], '#f08a2c')
        for x in (232, 247):
            d.ellipse(((x - 2.5) * s, 137 * s, (x + 2.5) * s, 142 * s), fill='#22201e')
        P([(222, 128), (258, 128), (254, 100), (226, 100)], '#33302d')
    return draw(paint)


def night():
    def paint(d, s):
        d.rectangle((0, 0, W * s, H * s), fill='#141b2e')
        for x, w, top in ((0, 110, 60), (110, 90, 100), (290, 100, 80), (390, 90, 50)):
            d.rectangle((x * s, top * s, (x + w) * s, 235 * s), fill='#1f2740')
            for wx in range(12, w - 14, 26):
                for wy in range(top + 14, 220, 34):
                    if (wx * 7 + wy * 3 + x) % 5 < 2:
                        d.rectangle(((x + wx) * s, wy * s, (x + wx + 12) * s, (wy + 16) * s), fill='#e9b65c')
        d.rectangle((0, 235 * s, W * s, H * s), fill='#232a3a')
        for x, y, r in ((150, 90, 13), (245, 130, 9), (345, 90, 13)):
            d.line((x * s, y * s, x * s, (235 + r) * s), fill='#0c0f18', width=4 * s)
            d.ellipse(((x - r) * s, (y - r) * s, (x + r) * s, (y + r) * s), fill='#ffffff')
            d.ellipse(((x - r * 1.6) * s, (252 + r) * s, (x + r * 1.6) * s, (256 + r) * s), fill='#8d8468')
    return draw(paint)


# The steps of real cameras
SPEEDS = [1000, 500, 320, 250, 160, 125, 80, 60, 30, 15, 8, 6]
ISOS = [32, 50, 100, 160, 200, 320, 400, 640, 800, 1250, 1600, 3200]


# The examples

def closer():
    im = photo('coffee')
    for t in T:
        yield finish(crop(im, 1 + 1.25 * t, .5, .47), 'One step closer' if t < .5 else 'Closer still')


def focus():
    a = arr(photo('coffee'))
    levels = [gaussian_filter(a, (s, s, 0)) for s in np.linspace(0, 7, 15)]
    y = np.linspace(0, 1, H)[:, None] * np.ones((1, W))
    for t in T:
        at = .95 - .85 * t
        depth = np.clip(np.abs(y - at) * 1.9 - .12, 0, 1) * 14
        low = np.clip(depth.astype(int), 0, 13)
        mix = (depth - low)[..., None]
        stack = np.stack(levels)
        yy, xx = np.mgrid[:H, :W]
        yield finish(stack[low, yy, xx] * (1 - mix) + stack[low + 1, yy, xx] * mix, 'Focus near' if t < .35 else 'Focus far' if t > .65 else 'Focus middle')


def level():
    big = np.asarray(photo('temple').resize((640, 427), Image.LANCZOS), float) / 255
    for t in T:
        angle = 7 * (1 - min(1, t * 1.25))
        a = np.clip(rotate(big, angle, reshape=False, order=1, mode='nearest'), 0, 1)[53:373, 80:560]
        im = finish(a, 'Level' if angle < .5 else f'{angle:.0f}° off')
        d = ImageDraw.Draw(im, 'RGBA')
        for i in (1, 2):
            d.line((W * i / 3, 0, W * i / 3, H), PAPER + (120,), 1)
            d.line((0, H * i / 3, W, H * i / 3), PAPER + (120,), 1)
        r = np.radians(-angle)
        x, y = 55 * np.cos(r), 55 * np.sin(r)
        d.line((W / 2 - x, H / 2 - y, W / 2 + x, H / 2 + y), ORANGE if angle < .5 else PAPER, 4)
        yield im


def brightness():
    a = arr(photo('temple'))
    for ev in np.linspace(-2, 2, N):
        yield finish(expose(a, ev), f'{ev:+.1f} EV', 'darker' if ev < -.4 else 'brighter' if ev > .4 else 'as metered', ev)


def light():
    for t in T:
        az = 175 * t
        yield finish(head(az), 'Light in front' if az < 40 else 'Light from the side' if az < 125 else 'Light from behind')


SPEED = 420.0  # points per second


def shutter():
    for n in SPEEDS:
        s = 1 / n
        yield finish(moving(SPEED * s), f'1/{n}', 'frozen' if s < 1 / 200 else 'blurred' if s > 1 / 40 else 'slightly blurred')


def shake():
    a = arr(photo('temple')) ** 2.2
    walk = np.cumsum(rng.normal(size=(60, 2)) + [.5, .35], 0)
    walk = gaussian_filter(walk, (4, 0))
    walk -= walk[0]
    for speed in (250, 160, 125, 100, 80, 60, 40, 30, 15, 10, 8, 4):
        n = max(1, int(60 * (4 / speed) ** .8))
        y, x = np.mgrid[:H, :W]
        total = sum(np.stack([map_coordinates(a[..., c], (y + p[1] * 1.1, x + p[0] * 1.1), order=1, mode='nearest')
                              for c in range(3)], 2) for p in walk[:n])
        yield finish((total / n) ** (1 / 2.2), f'1/{speed}', 'held by hand')


def panning():
    for t in T:
        yield finish(moving(SPEED / 9, t), 'Camera still' if t < .3 else 'Camera follows' if t > .7 else 'Starting to follow')


def iso():
    a = arr(photo('cat'))
    for v in ISOS:
        yield finish(iso_noise(a, v), f'ISO {v}', 'clean' if v < 150 else 'grainy' if v > 900 else '')


def triangle():
    for speed, v in ((1000, 1600), (800, 1250), (640, 1000), (500, 800), (320, 500), (250, 400), (160, 250), (125, 200),
                     (80, 125), (60, 100), (30, 50), (20, 32)):
        yield finish(iso_noise(moving(SPEED / speed), v * 1.6), f'1/{speed}   ISO {v}', 'always equally bright', 0)


def meter():
    a = arr(photo('coffee'))
    for speed in (500, 400, 320, 250, 200, 160, 125, 100, 80, 60, 40, 30):
        ev = np.log2(125 / speed)
        yield finish(expose(a, ev), f'1/{speed}', 'M, ISO 100', ev)


def snowman():
    a = snow()
    for t in T:
        ev = 1.3 * t
        yield finish(expose(a, ev - 1.3), 'AUTO: grey snow' if t < .15 else f'+{ev:.1f} EV', '' if t < .15 else 'white again' if t > .8 else 'turn the wheel up')


def white_balance():
    a = arr(photo('coffee')) ** 2.2
    for k in np.geomspace(2500, 10000, N):
        w = np.log2(k / 5500)
        g = np.array([2 ** (.5 * w), 1, 2 ** (-.85 * w)])
        out = np.clip(a * g / (g @ [.2126, .7152, .0722]), 0, 1) ** (1 / 2.2)
        yield finish(out, f'{int(round(k, -2))} K', 'cool' if k < 4300 else 'warm' if k > 7000 else 'neutral')


def film_names():
    a, looks = arr(photo('temple')), films()
    names = ['Gold 200', 'Classic Neg', 'Nostalgic Neg', 'Green 200', 'Classic Chrome', 'Vivid 100F', 'Bleach Bypass',
             'Pro Neg', 'Cine 500T', 'Faded 70s', 'Sun Leak', 'Mono 400']
    for name in names:
        yield finish(film(a, looks[name]), name)


def mono():
    a, look = arr(photo('temple')), films()['Mono 400']
    for t in T:
        yield finish(film(a, look, t), 'Colour' if t < .2 else 'Mono 400' if t > .8 else '')


def hours():
    a = arr(photo('temple'))
    y = np.linspace(0, 1, H)[:, None, None]
    keys = [('Noon', a),
            ('Golden hour', np.clip(expose(a, -.2) * [1.12, .93, .68] + (1 - y) * [.1, .05, 0], 0, 1)),
            ('Blue hour', np.clip(expose(a, -1.7) * [.62, .8, 1.25] + [0, .015, .06], 0, 1))]
    for t in T:
        p = t * 2
        i = min(int(p), 1)
        m = np.clip((p - i) * 1.6 - .3, 0, 1)
        yield finish(keys[i][1] * (1 - m) + keys[i + 1][1] * m, keys[i + (m > .5)][0], 'the same place, simulated')


def figure(d, s, x, ground, h, color):
    r = h * .11
    d.ellipse([(x - r) * s, (ground - h) * s, (x + r) * s, (ground - h + 2 * r) * s], fill=color)
    d.rounded_rectangle([(x - h * .16) * s, (ground - h + 2.1 * r) * s, (x + h * .16) * s, (ground - h * .42) * s],
                        int(h * .12 * s), fill=color)
    for leg in (-.09, .09):
        d.line([(x + h * leg * .6) * s, (ground - h * .45) * s, (x + h * leg) * s, ground * s], fill=color,
               width=int(h * .085 * s))


def angle():
    """Seen from the side: the phone above the eyes, level with them, and at the waist."""
    spots = [(78, 'A little above', 'kind to faces and selfies'), (112, 'At eye level', 'natural; bend for children'),
             (222, 'From low', 'tall and strong, shows the chin')]
    for i in range(N):
        y, name, note = spots[i // 4]

        def paint(d, s):
            d.rectangle((0, 0, 2000, 2000), fill='#e9e1cf')
            d.rectangle((0, 292 * s, 2000, 2000), fill='#b9a88a')
            figure(d, s, 350, 292, 210, '#3f5a70')
            eye = (342, 100)
            phone = (110, y)
            for k in range(14):
                a, b = k / 14, (k + .5) / 14
                d.line([(phone[0] + (eye[0] - phone[0]) * a) * s, (phone[1] + (eye[1] - phone[1]) * a) * s,
                        (phone[0] + (eye[0] - phone[0]) * b) * s, (phone[1] + (eye[1] - phone[1]) * b) * s],
                       fill='#d9402f', width=3 * s)
            d.rounded_rectangle([96 * s, (y - 28) * s, 116 * s, (y + 28) * s], 5 * s, fill='#1c1a17')
        yield finish(draw(paint), name, note)


def place():
    """A frame with the grid: the person in the middle, on a side line, near with the view behind."""
    spots = [(240, 190, 'In the middle', 'calm, formal'), (320, 190, 'On a side line', 'space where they look'),
             (320, 300, 'Near, with the view', 'both are clear')]
    for i in range(N):
        x, h, name, note = spots[i // 4]

        def paint(d, s):
            d.rectangle((0, 0, 2000, 2000), fill='#a9cfdd')
            d.ellipse([330 * s, 60 * s, 380 * s, 110 * s], fill='#ffe3a3')
            d.polygon([(u * s, v * s) for u, v in ((0, 230), (150, 130), (260, 215), (360, 150), (480, 225), (480, 320), (0, 320))],
                      fill='#5f7d6b')
            d.rectangle((0, 236 * s, 2000, 2000), fill='#8aa06a')
            # Eyes on the upper line.
            figure(d, s, x, 107 + .89 * h, h, '#b4432f')
            for k in (1, 2):
                d.line((k * 160 * s, 0, k * 160 * s, 320 * s), fill='#ffffff', width=s)
                d.line((0, k * 107 * s, 480 * s, k * 107 * s), fill='#ffffff', width=s)
        yield finish(draw(paint), name, note)


def layers():
    a = arr(photo('temple'))
    def paint(d, s):
        d.rectangle((0, 0, 2000, 2000), fill='#ffffff')
        r = np.random.default_rng(3)
        for i in range(46):
            x, y = 470 - r.gamma(2, 38), r.gamma(1.6, 34)
            w, q = r.uniform(26, 48), r.uniform(9, 15)
            leaf = [(x + w * np.cos(t) * np.cos(.6 + i) - q * np.sin(t) * np.sin(.6 + i),
                     y + w * np.cos(t) * np.sin(.6 + i) + q * np.sin(t) * np.cos(.6 + i)) for t in np.linspace(0, 6.28, 20)]
            d.polygon([(u * s, v * s) for u, v in leaf], fill='#000000')
    mask = 1 - gaussian_filter(draw(paint), (2.2, 2.2, 0))
    for t in T:
        shift = int((1 - min(1, t * 1.3)) * 230)
        m = np.zeros_like(mask)
        m[:, shift:] = mask[:, :W - shift]
        yield finish(a * (1 - m) + np.array([.07, .12, .06]) * m, 'Flat' if t < .25 else 'Near, middle, far' if t > .7 else 'Add something near')


def story():
    im = photo('temple')
    for i, _ in enumerate(T):
        scale, x, y, name = ((1, .5, .5, 'Wide: where we are'), (2, .5, .55, 'Medium: what is there'), (4.2, .5, .36, 'Detail'))[i // 4]
        yield finish(crop(im, scale * (1 + .03 * (i % 4)), x, y), name)


def roll():
    look, tiles = films()['Classic Chrome'], []
    for name, spots in (('temple', ((1, .5, .5), (2, .3, .6), (2.6, .5, .4))), ('coffee', ((1, .5, .5), (2, .5, .5), (2.4, .75, .5))),
                        ('cat', ((1, .5, .5), (2, .45, .4), (2.4, .6, .3))), ('flower', ((1, .5, .5), (1.8, .4, .5), (3, .5, .5)))):
        for s in spots:
            tiles.append(Image.fromarray((film(crop(photo(name), *s), look) * 255).astype('uint8')).resize((105, 70), Image.LANCZOS))
    sheet = Image.new('RGB', (W, H), (18, 17, 16))
    order = [0, 3, 6, 9, 1, 4, 7, 10, 2, 5, 8, 11]
    for i in range(N):
        sheet.paste(tiles[order[i]], (18 + i % 4 * 113, 16 + i // 4 * 78))
        yield finish(np.asarray(sheet, float) / 255, f'{i + 1} / 12', 'one film, one theme')


def zoomed():
    im = photo('flower')
    for t in T:
        z = 5 ** t
        yield finish(crop(im, z, .5, .5), f'{z:.1f}x', 'only cuts: detail gets lost' if z > 2.5 else '')


def flash():
    def room(power):
        def paint(d, s):
            d.rectangle((0, 0, W * s, H * s), fill='#8b7f74')
            d.polygon([(0, H * s), (W * s, H * s), (W * s * .75, 190 * s), (W * s * .25, 190 * s)], fill='#a08c78')
        base = draw(paint)
        out = base ** 2.2 * (.012 + power * .035)
        for x, y, r, dist, c in ((345, 128, 20, 4, '#c96f5a'), (265, 140, 34, 2.2, '#5f8fae'), (140, 150, 62, 1.2, '#e8a53c')):
            def figure(d, s):
                d.ellipse(((x - r * .5) * s, (y - r) * s, (x + r * .5) * s, (y) * s), fill='#e8c3a4')
                d.pieslice(((x - r) * s, (y + r * .1) * s, (x + r) * s, (y + r * 3.4) * s), 180, 360, fill=c)
            on = draw(figure)
            m = (on.max(2, keepdims=True) > .05).astype(float)
            m = gaussian_filter(m, (.6, .6, 0))
            out = out * (1 - m) + on ** 2.2 * (.012 + power * 1.5 / dist ** 2) * m
        return np.clip(out, 0, 1) ** (1 / 2.2)
    for t in T:
        p = np.clip((t - .25) * 2.2, 0, 1)
        yield finish(room(p), 'No flash' if p == 0 else 'Flash', '' if p < .9 else 'near is bright, far stays dark')


def shape():
    im = photo('temple')
    a = np.asarray(im.resize((W, H), Image.LANCZOS), float) / 255
    for i, _ in enumerate(T):
        shapes = ((4 / 3, '4:3'), (1, '1:1'), (16 / 9, '16:9'))
        k, m = i // 4, max(0, (i % 4) - 2) / 2
        ratio = shapes[k][0] * (1 - m) + shapes[min(k + 1, 2)][0] * m
        w, h = (W, W / ratio) if ratio > W / H else (H * ratio, H)
        out = a * .18
        x, y = int((W - w) / 2), int((H - h) / 2)
        out[y:H - y, x:W - x] = a[y:H - y, x:W - x]
        yield finish(out, shapes[k][1])


def strength():
    a, look = arr(photo('flower')), films()['Cine 500T']
    for t in T:
        yield finish(film(a, look, t), f'{t * 100:.0f} %', 'Cine 500T')


def amount(name, effect, picture):
    def frames():
        a = picture()
        for t in T:
            yield finish(effect(a, t), f'{name} {t * 100:.0f} %')
    return frames


def fade(a, k):
    return a * (1 - .15 * k) + .15 * k


DEMOS = {
    'closer': closer, 'focus': focus, 'level': level, 'brightness': brightness, 'light': light, 'shutter': shutter,
    'shake': shake, 'panning': panning, 'iso': iso, 'triangle': triangle, 'meter': meter, 'snow': snowman,
    'balance': white_balance, 'film': film_names, 'mono': mono, 'hours': hours, 'layers': layers, 'story': story,
    'roll': roll, 'angle': angle, 'place': place, 'zoom': zoomed, 'flash': flash, 'shape': shape, 'strength': strength,
    'grain': amount('Grain', grain, lambda: arr(photo('cat'))),
    'glow': amount('Glow', lambda a, k: halation(a, k, .75), night),
    'leak': amount('Light leak', leak, lambda: arr(photo('temple'))),
    'dust': amount('Dust', dust, lambda: arr(photo('flower'))),
    'vignette': amount('Dark corners', vignette, lambda: arr(photo('temple'))),
    'fade': amount('Fade', fade, lambda: arr(photo('cat')))
}

if __name__ == '__main__':
    for name in sys.argv[1:] or DEMOS:
        sheet = Image.new('RGB', (W, H * N))
        for i, frame in enumerate(DEMOS[name]()):
            sheet.paste(frame, (0, H * i))
        sheet.save(HERE.parent / f'Resources/demo-{name}.jpg', quality=72, optimize=True)
