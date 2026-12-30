"""The drawn examples of demos.py that go step by step: a common mistake, then how to do it better."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, rotate

from demos import H, N, SPEED, SPEEDS, T, W, arr, draw, expose, finish, iso_noise, moving, night, photo, snow

SKIN, HAIR, INK, RED, BLUE = '#f0c09c', '#4a352a', '#2c2624', '#d9604a', '#4f7fa8'
ON, OFF = True, False


class Pen:
    """Draws in points of the 480 x 320 picture, whatever the real size."""

    def __init__(self, d, s):
        self.d, self.s = d, s

    def box(self, x0, y0, x1, y1, c, r=0):
        s = self.s
        self.d.rounded_rectangle((x0 * s, y0 * s, x1 * s, y1 * s), r * s, fill=c)

    def oval(self, x, y, rx, ry, c):
        s = self.s
        self.d.ellipse(((x - rx) * s, (y - ry) * s, (x + rx) * s, (y + ry) * s), fill=c)

    def poly(self, pts, c):
        self.d.polygon([(x * self.s, y * self.s) for x, y in pts], fill=c)

    def line(self, pts, c, w):
        s = self.s
        self.d.line([(x * s, y * s) for x, y in pts], fill=c, width=max(1, int(w * s)), joint='curve')
        for x, y in (pts[0], pts[-1]):
            if w > 3:
                self.oval(x, y, w / 2, w / 2, c)

    def arc(self, x, y, rx, ry, a, b, c, w):
        s = self.s
        self.d.arc(((x - rx) * s, (y - ry) * s, (x + rx) * s, (y + ry) * s), a, b, fill=c, width=max(1, int(w * s)))


def paint(f):
    return draw(lambda d, s: f(Pen(d, s)))


def over(back, f, gain=1.0, dusk=0.0):
    """Draws `f` on a picture; `gain` darkens or brightens only what was drawn. `dusk` takes its light away: it turns
    blue-grey, so that it reads as shadow and never as somebody's skin. Numbers or maps."""
    black = paint(lambda p: (p.box(0, 0, W, H, '#000000'), f(p)))
    white = paint(lambda p: (p.box(0, 0, W, H, '#ffffff'), f(p)))
    alpha = 1 - np.clip((white - black).mean(2, keepdims=True), 0, 1)
    grey = (.22 * alpha + .38 * black.mean(2, keepdims=True)) * np.array([.72, .86, 1.12])
    return np.clip(back * (1 - alpha) + black * gain * (1 - dusk) + grey * dusk, 0, 1)


def blur(a, k):
    return gaussian_filter(a, (k, k, 0))


def steps(*items):
    """Each item is (picture, label, note, right or wrong or None). All stay equally long."""
    for i in range(N):
        a, label, note, ok = items[i * len(items) // N]
        yield finish(a, label, note, ok=ok)


def ramp(axis, a, b):
    """1 before a, 0 after b, along x or y."""
    v = np.mgrid[:H, :W][1 if axis == 'x' else 0].astype(float)
    return np.clip((b - v) / (b - a), 0, 1)[..., None]


# People: soft and simple. Dot eyes, rosy cheeks, no detail that could stare back.

BLUSH, MOUTH, NOSE = '#f0a08a', '#b5533f', '#dda07c'
SHADE = np.array([.62, .60, .68])  # what shadow leaves of a colour


def shade(light):
    """A gain for `over`: 1 is full light, 0 is shadow. A number or a map."""
    return SHADE + (1 - SHADE) * light


def face(p, x, y, r, look=0.0, eyes='dot', nose=0.0, skin_dark=False):
    """Eyes, cheeks and mouth round a point between the eyes."""
    for side in (-1, 1):
        e = x + side * r * .34
        p.oval(e + side * r * .14, y + r * .25, r * .15, r * .09, BLUSH)
        if eyes == 'dot':
            p.oval(e, y, r * .068, r * .085, INK)
        elif eyes == 'happy':
            p.arc(e, y + r * .05, r * .11, r * .11, 190, 350, INK, r * .055)
        else:
            p.line([(e - r * .11, y), (e + r * .11, y)], INK, r * .055)
    if nose:
        p.oval(x + look * r * .1, y + r * .2, r * .17 * nose, r * .13 * nose, '#c4875f' if skin_dark else NOSE)
    if eyes == 'squint':
        p.line([(x - r * .1, y + r * .42), (x + r * .1, y + r * .42)], MOUTH, r * .05)
    else:
        p.arc(x, y + r * (.26 + .12 * bool(nose)), r * .16, r * .14, 20, 160, MOUTH, r * .055)


def person(p, x, eye, h, top=RED, look=0, arms='down', heads=1.0, legs=1.0, skin=SKIN, hair=HAIR, pants='#41506b', eyes='dot'):
    """A whole body of height h with its eyes at `eye`. look: -1 left, 1 right."""
    r = h * .105 * heads
    neck, hip = eye + r * .95, eye + r * .95 + h * .29
    foot = hip + h * .43 * legs
    w = h * .092 * (heads ** .5)
    for side in (-1, 1):
        p.line([(x + side * w * .5, hip - 4), (x + side * w * .55, foot)], pants, w * .9 / heads ** .5)
        p.oval(x + side * w * .62, foot + w * .2, w * .55, w * .3, '#5a4a40')
        hand = (x + side * w * 1.35, hip - h * .02) if arms == 'down' else (x + side * w * 3.0, neck - h * .05)
        p.oval(*hand, w * .3, w * .3, skin)
        p.line([(x + side * w * .8, neck + w * .55), (x + side * w * .8 + (hand[0] - x - side * w * .8) * .86,
                                                    neck + w * .55 + (hand[1] - neck - w * .55) * .86)], top, w * .62)
    p.box(x - w * 1.08, neck, x + w * 1.08, hip + 3, top, w * .75)
    p.box(x - r * .26, eye + r * .5, x + r * .26, neck + r * .2, skin)
    p.oval(x - look * r * .1, eye - r * .18, r * 1.0, r * .95, hair)
    p.oval(x + look * r * .1, eye + r * .1, r * .84, r * .82, skin)
    fringe(p, x + look * r * .1, eye - r * .02, r * 1.03, hair, -.3 * look or .25)
    if r > 5:
        face(p, x + look * r * .36, eye + r * .12, r, look, eyes)


def fringe(p, x, y, r, hair, part, lift=0.0):
    """Hair over the forehead, swept from a parting."""
    a = np.linspace(np.pi, 2 * np.pi, 24)
    top_ = [(x + r * .84 * np.cos(t), y + r * .12 + r * .88 * np.sin(t)) for t in a]
    u = np.linspace(1, -1, 24)
    low = [(x + r * .84 * v, y + min(r * .12, r * (-.46 + .42 * abs(v - part) ** 1.5 + lift))) for v in u]
    p.poly(top_ + low, hair)


def bust(p, x, y, r, top=RED, turn=0.0, pitch=0.0, nose=0.0, eyes='dot', skin=SKIN, hair=HAIR, arm=None, style='bob'):
    """Head and shoulders. turn: -1 to 1 sideways; pitch: above 0 seen from above, below 0 from below."""
    body = 1 - .18 * pitch
    if style in ('bob', 'long'):
        p.box(x - r * 1.0, y - r * .5, x + r * 1.0, y + r * (1.02 if style == 'bob' else 1.75), hair, r * .5)
    if style == 'curly':
        for t in np.linspace(np.pi * .92, np.pi * 2.08, 9):
            p.oval(x + r * .84 * np.cos(t), y + r * .12 + r * .8 * np.sin(t), r * .34, r * .34, hair)
    if style == 'bun':
        p.oval(x, y - r * 1.05, r * .36, r * .34, hair)
    if arm:
        p.line([(x + np.sign(arm[0] - x) * r * 1.0 * body, y + r * 1.75), arm], top, r * .56)
    p.oval(x, y + r * 2.25, r * 1.4 * body, r * 1.12, top)
    p.box(x - r * 1.4 * body, y + r * 2.2, x + r * 1.4 * body, y + r * 9, top)
    p.box(x - r * .27, y + r * .7, x + r * .27, y + r * 1.25, skin)
    p.oval(x, y + r * 1.24, r * .27, r * .15, skin)
    p.oval(x, y - r * (.14 + .06 * pitch), r * .98, r * (.92 + .06 * pitch), hair)
    if style in ('short', 'bun', 'curly'):
        for side in (-1, 1):
            p.oval(x + side * r * .82, y + r * .22, r * .13, r * .17, skin)
    p.oval(x, y + r * .13, r * .84, r * .84, skin)
    if pitch < 0:
        p.oval(x, y + r * .42, r * .8, r * .66, skin)
    fringe(p, x, y, r, hair, .25 if turn <= 0 else -.25, .16 * pitch)
    face(p, x + turn * r * .3, y + r * (.2 + .16 * pitch), r * (1 + .12 * pitch), turn, eyes, nose, skin != SKIN)


def phone(p, x, y, h=52):
    p.box(x - h * .19, y - h / 2, x + h * .19, y + h / 2, INK, 4)
    p.oval(x + h * .19, y - h * .32, 3, 3, '#7d8b99')


def tree(p, x, ground, h, c='#4f7a4c'):
    p.box(x - h * .05, ground - h * .45, x + h * .05, ground, '#6b4c35')
    for dx, dy, r in ((0, .75, .26), (-.17, .58, .2), (.17, .58, .2)):
        p.oval(x + dx * h, ground - dy * h, r * h, r * h, c)


def grid(p):
    for k in (1, 2):
        p.line([(W * k / 3, 0), (W * k / 3, H)], '#ffffff', 1)
        p.line([(0, H * k / 3), (W, H * k / 3)], '#ffffff', 1)


def sky(top, bottom, end=H):
    f = np.clip(np.arange(H) / end, 0, 1)[:, None, None]
    rgb = lambda c: np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    return np.ones((H, W, 1)) * (rgb(top) * (1 - f) + rgb(bottom) * f)


def park(p, ground=225):
    p.box(0, 0, W, H, '#bfdcec')
    for x, h in ((20, 150), (95, 120), (170, 160), (330, 140), (400, 165), (465, 130)):
        tree(p, x, ground, h, '#5b8757')
    p.box(0, ground, W, H, '#93b06b')


def view(p):
    """Mountains over a lake."""
    p.oval(90, 70, 24, 24, '#fff0bd')
    p.poly([(0, 190), (90, 95), (170, 170), (270, 80), (380, 175), (480, 110), (480, 215), (0, 215)], '#5f7f93')
    p.poly([(245, 103), (270, 80), (298, 104), (282, 112), (270, 102), (258, 114)], '#f4f7f9')
    p.poly([(72, 114), (90, 95), (107, 111), (90, 118)], '#f4f7f9')
    p.box(0, 205, W, 262, '#7fb0c4')
    p.box(0, 255, W, H, '#7f9d62')


SEE = sky('#8fc1dd', '#dcebf0', 200)


# Lessons

def closer():
    def scene(p):
        park(p)
        p.box(20, 120, 62, 180, '#d8b23c', 4)
        p.line([(41, 180), (41, 235)], '#555555', 4)
        p.box(385, 215, 420, 262, '#4c6b58', 4)
        person(p, 330, 160, 95, '#7a4a8c')
        person(p, 125, 158, 90, '#4a8c86')
        person(p, 240, 152, 105, RED)
        p.oval(300, 118, 13, 16, '#e8a62e')
        p.line([(255, 187), (300, 134)], INK, 1)
    im = Image.new('RGB', (W * 5, H * 5))
    from PIL import ImageDraw
    scene(Pen(ImageDraw.Draw(im), 5))
    from demos import crop
    for t in T:
        k = np.clip(t * 1.25 - .15, 0, 1)
        z = 4.4 ** k
        yield finish(crop(im, z, .5 + .02 * k, .5 + .03 * k), 'From where you stand' if t < .2 else 'Fills the picture' if t > .8
                     else 'Step closer', 'what is it about?' if t < .2 else 'no doubt what it is about' if t > .8 else '',
                     ok=OFF if t < .2 else ON if t > .8 else None)


def thirds():
    def scene(x, angle, lines=True):
        def f(p):
            p.box(-200, -200, 800, 600, '#a9cfe0')
            p.box(-200, 213, 800, 600, '#3f7f96')
            p.poly([(x - 60, 222), (x - 20, 196), (x + 30, 196), (x + 75, 222)], '#6b5a4c')
            p.poly([(x - 14, 200), (x + 14, 200), (x + 9, 90), (x - 9, 90)], '#f5f0e6')
            for y in (110, 145, 180):
                p.poly([(x - 10.5 - (y - 110) * .035, y), (x + 10.5 + (y - 110) * .035, y), (x + 11 + (y - 95) * .035, y + 14),
                        (x - 11 - (y - 95) * .035, y + 14)], RED)
            p.box(x - 8, 72, x + 8, 90, '#ffe08a')
            p.poly([(x - 11, 73), (x + 11, 73), (x, 60)], INK)
            for bx, by in ((70, 70), (100, 86), (130, 64)):
                p.line([(bx - 8, by - 4), (bx, by), (bx + 8, by - 4)], '#ffffff', 2)
        a = paint(f)
        if angle:
            a = np.clip(rotate(np.pad(a, ((60, 60), (60, 60), (0, 0)), mode='edge'), angle, reshape=False, order=1), 0, 1)[60:-60, 60:-60]
        return over(a, grid) if lines else a
    return steps((scene(240, 6), 'Horizon tilts', 'it looks like a mistake', OFF),
                 (scene(240, 0), 'Level, in the middle', 'calm, a little stiff', None),
                 (scene(320, 0), 'Level, on a line', 'room to look into', ON))


def freeze():
    for n in reversed(SPEEDS):
        s = 1 / n
        yield finish(moving(SPEED * s), f'1/{n}', 'frozen' if s < 1 / 200 else 'blurred' if s > 1 / 40 else 'nearly',
                     ok=ON if s < 1 / 200 else OFF if s > 1 / 40 else None)


def white_black():
    def cat(p):
        p.box(0, 0, W, H, '#33323a')
        p.box(0, 240, W, H, '#28272e')
        p.oval(240, 318, 112, 108, '#17171b')
        p.line([(335, 300), (385, 285), (392, 235)], '#17171b', 22)
        for side in (-1, 1):
            p.poly([(240 + side * 22, 100), (240 + side * 66, 62), (240 + side * 74, 135)], '#17171b')
            p.poly([(240 + side * 36, 98), (240 + side * 60, 76), (240 + side * 64, 118)], '#6a4a52')
        p.oval(240, 150, 80, 68, '#1b1b20')
        for side in (-1, 1):
            p.arc(240 + side * 34, 152, 13, 12, 190, 350, '#d9c27a', 4)
            for k in (-1, 0, 1):
                p.line([(240 + side * 44, 172 + k * 5), (240 + side * 84, 170 + k * 11)], '#55555e', 1.5)
        p.poly([(234, 166), (246, 166), (240, 173)], '#c98a92')
        for side in (-1, 1):
            p.arc(240 + side * 7, 173, 7, 7, 10, 170, '#8a8a94', 2)
    white, black = snow(), paint(cat)
    return steps((expose(white, -1.3), 'White on AUTO', 'turns grey', OFF), (white, 'LIGHT +1.3', 'white is white', ON),
                 (expose(black, 1.9), 'Black on AUTO', 'turns grey', OFF), (black, 'LIGHT -1.3', 'black is black', ON))


def from_above(angle_, bright=False):
    """A room seen from above, with the window at `angle_` from the camera; beside it the photo."""
    a = np.radians(angle_)
    x, y, r = 100, 95, 105 if angle_ < 30 else 72 if angle_ < 90 else 60
    wx, wy = x + np.sin(a) * r, y + np.cos(a) * r

    def plan(p):
        p.box(0, 0, 184, H, '#f1e8d6')
        side = np.array([np.cos(a), -np.sin(a)]) * 32
        cone = [(wx - side[0], wy - side[1]), (wx + side[0], wy + side[1]), (x + side[0] * .5, y + side[1] * .5), (x - side[0] * .5, y - side[1] * .5)]
        p.poly(cone, '#ffe2a0')
        p.line([cone[0], cone[1]], '#6fb1cf', 9)
        p.oval(x, y, 27, 13, RED)
        p.oval(x, y - 1, 15, 15, HAIR)
        p.oval(x, y + 11, 4, 4, SKIN)
        p.box(x - 15, 160, x + 15, 169, INK, 3)
        p.box(182, 0, 186, H, '#ffffff')

    def room(p):
        p.box(0, 0, W, H, '#d9c4a3')
        if angle_ > 90:
            p.box(222, 0, 444, 214, '#ffffff', 6)
            p.box(232, 0, 434, 204, '#d6ecf5')
            p.box(328, 0, 338, 204, '#ffffff')
    back = paint(room)
    if angle_ > 90:
        back = np.clip(back * .5 + .52, 0, 1) if bright else back
        back = blur(back, 3)
    who = lambda gain=1.0, dusk=0.0: over(back, lambda p: bust(p, 333, 125, 72), gain, dusk)
    if angle_ < 30:
        photo_ = who(1.0)
    elif angle_ < 90:
        photo_ = np.clip(who(shade(.25 + .8 * (1 - ramp('x', 270, 390)))) * 1.02, 0, 1)
    else:
        photo_ = who(1.05) if bright else who(dusk=.95)
    left = paint(plan)
    photo_[:, :186] = left[:, :186]
    return photo_


def window():
    return steps((from_above(5), 'Window behind you', 'soft, but flat', None),
                 (from_above(52), 'Turned a quarter', 'shape, and kind skin', ON),
                 (from_above(172), 'Window behind them', 'the face goes dark', OFF),
                 (from_above(172, True), 'Tap the face, LIGHT +1', 'bright face, glowing edge', ON))


def angle():
    """From the side, and beside it the picture that comes out."""
    def scene(y, heads, legs, eye, h):
        def f(p):
            p.box(0, 0, W, H, '#e9e1cf')
            p.box(0, 292, W, H, '#b9a88a')
            person(p, 232, 112, 196, BLUE, look=-1)
            for k in range(12):
                a, b = k / 12, (k + .5) / 12
                p.line([(98 + 114 * a, y + (114 - y) * a), (98 + 114 * b, y + (114 - y) * b)], RED, 3)
            phone(p, 86, y)
            p.box(306, 22, 466, 236, '#ffffff', 5)
            p.box(312, 28, 460, 230, '#b9d6e4')
            p.box(312, 200 if heads >= 1 else 214, 460, 230, '#a9b98a')
            person(p, 386, eye, h, BLUE, heads=heads, legs=legs)
        return paint(f)
    return steps((scene(66, 1.75, .62, 88, 150), 'A little above', 'big eyes, slim chin: faces, selfies', ON),
                 (scene(112, 1, 1, 70, 165), 'At eye level', 'natural; bend down for children', ON),
                 (scene(205, .72, 1.25, 56, 158), 'From the waist', 'tall and strong: whole bodies', None))


def place():
    base = over(SEE, view)
    show = lambda *a, **k: over(over(base, lambda p: person(p, *a, **k)), grid)
    return steps((show(250, 238, 42), 'Far away', 'tiny: who is it?', OFF),
                 (show(240, 107, 200), 'In the middle', 'calm, formal', None),
                 (show(320, 107, 200, look=-1), 'On a side line', 'looks into the free space', ON),
                 (show(335, 107, 330, look=-1), 'Near you', 'person and view both clear', ON))


def horizon():
    def land(y, near=False):
        def f(p):
            for x, cy, r in ((60, .3, 30), (100, .24, 40), (150, .32, 28), (320, .5, 34), (370, .42, 46), (425, .52, 32)):
                p.oval(x, y * cy, r * (y / 160), r * .5 * (y / 160), '#ffffff')
            p.poly([(0, y), (80, y - 34), (160, y - 6), (300, y - 48), (420, y - 10), (480, y - 28), (480, y)], '#5c7c8f')
            p.box(0, y, W, H, '#7da05c')
            p.poly([(230, y), (246, y), (380, H), (190, H)], '#d9c59a')
            r = np.random.default_rng(5)
            for i in range(130):
                v = r.random() ** 1.6
                p.oval(r.random() * W, y + 6 + v * (H - y), 1 + 3.4 * v, 1 + 3 * v, ('#e2543f', '#f0c23f', '#ffffff')[i % 3])
            if near:
                p.poly([(300, H), (322, 250), (372, 226), (430, 236), (480, 215), (480, H)], '#5b534b')
                p.poly([(322, 250), (372, 226), (430, 236), (395, 252)], '#80766b')
        return over(over(sky('#4f93c4', '#dcebf0', y), f), grid)
    return steps((land(160), 'In the middle', 'sky or ground? undecided', OFF), (land(213), 'Great sky', 'horizon on the lower line', ON),
                 (land(107), 'Great ground', 'horizon on the upper line', ON), (land(107, True), 'Something near', 'gives depth', ON))


def roll():
    from demos import crop, film, films
    look, im = films()['Classic Chrome'], photo('temple')
    spots = [(1, .5, .5), (1.7, .35, .55), (3, .35, .2), (3.4, .3, .5), (4.2, .42, .72), (2.4, .85, .4), (2.2, .8, .85), (5, .33, .35),
             (1.35, .5, .6), (3.6, .2, .75), (4.6, .5, .45), (1.15, .3, .5)]
    tiles = [Image.fromarray((film(crop(im, *s), look) * 255).astype('uint8')).resize((105, 70), Image.LANCZOS) for s in spots]
    sheet = Image.new('RGB', (W, H), (18, 17, 16))
    for i in range(N):
        sheet.paste(tiles[i], (18 + i % 4 * 113, 10 + i // 4 * 78))
        yield finish(np.asarray(sheet, float) / 255, f'{i + 1} / 12', 'one film, one theme: this tower')


def light():
    """A pear, lit from the camera, the side and behind, with the lamp's place beside it."""
    y, x = np.mgrid[:H, :W].astype(float)
    x, y = (x - 300) / 100, (y - 165) / 100
    wide = np.sqrt(np.clip(1 - ((y - .32) / .92) ** 2, 0, 1)) * .95
    neck = np.sqrt(np.clip(1 - ((y + .5) / .72) ** 2, 0, 1)) * .56
    k = 14
    half = np.log(np.exp(k * wide) + np.exp(k * neck)) / k - .05
    half = np.where((y > -1.2) & (y < 1.23), half, 0)
    depth = half ** 2 - x ** 2
    inside = np.clip(depth * 60, 0, 1)
    z = gaussian_filter(np.sqrt(np.clip(depth, 0, None)), 2)
    gy, gx = np.gradient(z, .01)
    n = np.stack([-gx, -gy, np.ones_like(z)], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    pear = np.array([.86, .78, .30])
    scene = paint(lambda p: (p.box(0, 0, W, H, '#8fa9b3'), p.box(0, 248, W, H, '#b98d66')))
    for t in T:
        deg = 172 * t
        a = np.radians(deg)
        lit = np.clip(n @ np.array([np.sin(a) * .95, -.3, np.cos(a) * .95]), 0, 1)
        rim = np.clip(1 - depth * 5, 0, 1) ** 2 * max(0, -np.cos(a)) * .9
        c = pear * (.2 + .85 * lit + rim)[..., None] * np.where(lit < .15, 1, 1)[..., None]
        out = scene * (1 + .28 * max(0, -np.cos(a)))
        # Its shadow falls away from the lamp.
        sx, sy = 3.0 - .75 * np.sin(a), 2.72 + .16 * -np.cos(a)
        fall = np.exp(-(((x + 3 - sx) / 1.0) ** 2 + ((y + 1.65 - sy) / .13) ** 2) ** 2)[..., None]
        out = out * (1 - .42 * fall)
        out = out * (1 - inside[..., None]) + np.clip(c, 0, 1) ** (1 / 1.5) * inside[..., None]

        def rest(p):
            p.line([(300, 52), (306, 30)], '#6b4a34', 6)
            p.box(14, 70, 124, 222, '#f1e8d6', 8)
            p.oval(69, 135, 13, 13, '#c9b53f')
            p.box(55, 200, 83, 209, INK, 3)
            lx, ly = 69 + 44 * np.sin(a), 137 + 46 * np.cos(a)
            p.poly([(lx, ly), (69 + 13 * np.cos(a), 135 - 13 * np.sin(a)), (69 - 13 * np.cos(a), 135 + 13 * np.sin(a))], '#ffe2a0')
            p.oval(lx, ly, 9, 9, '#f5b52e')
        yield finish(over(np.clip(out, 0, 1), rest), 'Light in front' if deg < 40 else 'Light from the side' if deg < 125 else 'Light from behind',
                     'flat' if deg < 40 else 'shows the shape' if deg < 125 else 'draws an edge')


def flash():
    """A party in a dark room."""
    def room(p):
        p.box(0, 0, W, H, '#7c6a8e')
        for i, bx in enumerate(range(0, 500, 40)):
            p.poly([(bx, 14 + 10 * (i % 2)), (bx + 30, 14 + 10 * (i % 2)), (bx + 15, 44 + 10 * (i % 2))], ('#e8a63c', '#d9604a', '#5fa8b0')[i % 3])
        for bx, by, c in ((60, 105, '#d9604a'), (425, 95, '#eab04a'), (395, 130, '#5fa8b0')):
            p.line([(bx, by), (bx + 6, 250)], '#d8d0e0', 1.5)
            p.oval(bx, by, 21, 25, c)
    base = paint(room)
    pair = lambda r, y, eyes: lambda p: (friend(p, 2, 240 - r * 1.05, y, r, turn=.2, eyes=eyes), friend(p, 1, 240 + r * 1.05, y + r * .1, r, turn=-.2, eyes=eyes))
    dim = np.array([.36, .38, .48])
    none = iso_noise(over(base * dim, pair(62, 140, 'dot'), np.array([.50, .52, .68]), .25), 320)
    near = over(base * [.52, .54, .64], pair(62, 140, 'happy'), 1.05)
    far = over(base * dim, pair(24, 175, 'dot'), np.array([.50, .52, .68]), .25)
    return steps((none, 'No flash', 'dark and grainy', OFF), (far, 'Flash, too far', 'its light does not reach', OFF),
                 (near, 'Flash, 1 to 2 metres', 'friends bright, room darker', ON))


# The guide: people

FRIENDS = [('#d9604a', '#4a352a', SKIN, 'bob'), ('#4f7fa8', '#2e2622', '#d49a72', 'short'), ('#eab04a', '#9a5f34', '#f3cbaa', 'long'),
           ('#6e9a66', '#2b2320', '#a86f4c', 'curly'), ('#a274ac', '#6b4630', SKIN, 'bun')]


def friend(p, i, x, y, r, **more):
    top, hair, skin, style = FRIENDS[i % len(FRIENDS)]
    bust(p, x, y, r, top, hair=hair, skin=skin, style=style, **more)


def portrait():
    def busy(p):
        park(p)
        p.box(350, 60, 420, 110, '#e8c02e', 4)
        p.line([(385, 110), (385, 240)], '#7a6a5a', 6)
        p.box(60, 170, 150, 235, '#c8685a', 8)
        p.line([(243, 0), (243, 90)], '#7a5f4a', 9)
    calm = blur(paint(lambda p: park(p, 260)), 9) * .92
    blouse = '#f3e3c8'

    def sun(p):
        bust(p, 240, 132, 66, blouse, eyes='squint', skin='#f7cda6')
    return steps((np.clip(over(paint(busy), sun) * 1.08, 0, 1), 'Midday sun', 'squinting, busy background', OFF),
                 (over(calm, lambda p: bust(p, 240, 150, 118, blouse, nose=1.5)), 'Too close', 'the nose grows', OFF),
                 (over(calm, lambda p: bust(p, 250, 128, 62, blouse, turn=-.3, eyes='happy')), 'Shade, two steps back', 'calm background', ON))


def group():
    back = blur(paint(park), 2)

    def people(spots, eyes='dot'):
        def f(p):
            for i, (x, y, r) in enumerate(spots):
                friend(p, i, x, y, r, eyes=eyes)
        return f
    cut = over(back, people([(0, 130, 43), (120, 124, 43), (240, 130, 43), (360, 124, 43), (480, 130, 43)]))
    far = blur(over(back, people([(120, 80, 27), (240, 76, 27), (360, 80, 27)])), 3)
    rows = over(far, people([(70, 165, 44), (185, 172, 44), (300, 172, 44), (415, 165, 44)]))
    curve = over(back, people([(80, 124, 36), (160, 138, 36), (240, 144, 36), (320, 138, 36), (400, 124, 36)], 'happy'))
    return steps((cut, 'No room at the sides', 'someone is cut off', OFF), (rows, 'Two deep rows', 'the back one is not sharp', OFF),
                 (curve, 'One gentle curve', 'same distance: all sharp', ON))


def backlit():
    bright = over(sky('#9cc8e6', '#fff3d6', 260), lambda p: p.oval(240, 60, 44, 44, '#fffbe6'))
    who = lambda eyes: lambda p: friend(p, 2, 240, 142, 66, eyes=eyes)
    auto = over(bright, who('dot'), dusk=.95)
    tap = over(auto, lambda p: p.line([(188, 96), (292, 96), (292, 206), (188, 206), (188, 96)], '#ffd257', 3))
    lit = over(np.clip(bright * .35 + .68, 0, 1), who('happy'))
    return steps((auto, 'AUTO', 'the sky wins, the face is dark', OFF), (tap, 'Tap the face', 'then raise LIGHT', None),
                 (lit, 'LIGHT +1', 'face clear; a white sky is fine', ON))


# The guide: selfies

def selfie():
    def room(p):
        p.box(0, 0, W, H, '#e6d3b3')
        p.box(45, 45, 135, 165, '#d98f6a', 4)
        p.box(350, 60, 440, 150, '#8fb0a0', 4)
        p.box(0, 262, W, H, '#c9a57c')
    plain = blur(paint(room), 4)
    glare = blur(paint(lambda p: (room(p), p.box(130, 0, 350, 230, '#ffffff'), p.box(140, 0, 340, 220, '#e4f3fa'))), 3)
    me = lambda **k: lambda p: friend(p, 1, 240, 140, 68, arm=(430, 345), **k)
    behind = over(glare, me(), dusk=.95)
    low = over(plain, lambda p: friend(p, 1, 240, 118, 86, pitch=-1, nose=1.2, arm=(450, 345)))
    good = over(plain, me(pitch=.8, turn=.3, eyes='happy'), shade(.82 + .25 * ramp('x', 330, 190)))
    return steps((behind, 'Window behind you', 'dark face', OFF), (low, 'Phone too low', 'big chin and nose', OFF),
                 (good, 'Face the window', 'phone a little above your eyes', ON))


def friends():
    back = blur(paint(park), 4)

    def people(spots, eyes='dot'):
        def f(p):
            for x, y, r, i, turn in spots:
                friend(p, i, x, y, r, turn=turn, eyes=eyes)
        return f

    def upright(a):
        out = np.ones_like(a) * np.array([.16, .15, .14])
        out[:, 120:360] = a[:, 120:360]
        return out
    apart = upright(over(back, people([(160, 140, 29, 1, 0), (240, 140, 29, 0, 0), (320, 140, 29, 2, 0)])))
    close = upright(over(back, people([(190, 92, 48, 1, .3), (292, 104, 48, 2, -.3), (238, 182, 52, 0, 0)], 'happy')))
    wide = over(back, people([(108, 112, 46, 3, .3), (196, 84, 46, 1, .2), (292, 84, 46, 2, -.2), (380, 112, 46, 4, -.3), (242, 182, 52, 0, 0)], 'happy'))
    return steps((apart, 'Heads in a row', 'far apart, stiff', OFF), (close, 'Heads together', 'at different heights', ON),
                 (wide, 'More than three', 'turn the phone sideways', ON))


def selfie_view():
    base = over(SEE, view)
    hide = over(base, lambda p: friend(p, 2, 245, 150, 100))
    good = over(base, lambda p: friend(p, 2, 385, 196, 50, turn=-.3, pitch=.4, eyes='happy'), shade(.75 + .3 * ramp('x', 440, 340)))
    tilted = np.clip(rotate(np.pad(good, ((70, 70), (70, 70), (0, 0)), mode='edge'), -9, reshape=False, order=1), 0, 1)[70:-70, 70:-70]
    return steps((hide, 'In the middle', 'you hide the view', OFF), (tilted, 'Phone not level', 'the lake runs out', OFF),
                 (over(good, grid), 'In a lower corner', 'arm long, sun from the side', ON))


def selfie_night():
    lights = np.clip(blur(night(), 5) * 1.25 + .03, 0, 1)
    who = lambda eyes: lambda p: friend(p, 0, 240, 142, 68, arm=(430, 345), eyes=eyes)
    dark = iso_noise(over(lights, who('dot'), np.array([.50, .52, .68]), .25) * .9, 400)
    warm = over(lights, who('happy'), np.array([1.03, .95, .84]) * shade(.5 + .55 * ramp('x', 350, 180)))
    return steps((dark, 'Away from the light', 'dark and grainy', OFF), (warm, 'Face a shop window', 'it lights your face', ON))


# The guide: scenery

def sunset():
    def sea(sun, top, mid, low, water):
        def f(p):
            if sun:
                p.oval(300, 168, 30, 30, '#fff4c8')
            p.box(0, 205, W, H, water)
            if sun:
                for i in range(7):
                    p.box(300 - 34 + i * 3, 212 + i * 13, 300 + 34 - i * 3, 215 + i * 13, '#ffd68a')
            p.poly([(0, 205), (0, 165), (70, 182), (150, 205)], '#2b2430')
            p.poly([(150, 232), (215, 232), (205, 244), (162, 244)], '#1d1820')
            p.poly([(182, 230), (182, 178), (212, 226)], '#1d1820')
        a = sky(top, low, 205)
        half = sky(mid, low, 205)
        m = np.clip(np.arange(H) / 205 * 1.4 - .3, 0, 1)[:, None, None]
        return over(a * (1 - m) + half * m, f)
    rich = sea(True, '#6a4a86', '#e0653a', '#ffb54a', '#8a4a4a')
    after = sea(False, '#2f3f7a', '#c4567f', '#ff8f5a', '#54406e')
    washed = np.clip((rich * .55 + rich.mean(2, keepdims=True) * .45) * .62 + .42, 0, 1)
    return steps((washed, 'AUTO', 'too bright: the orange is gone', OFF), (rich, 'LIGHT -1', 'the colours are back', ON),
                 (after, 'Ten minutes later', 'often the best of all', ON))


def woods():
    def base(p, gap=False):
        p.box(0, 0, W, H, '#cfe3d6')
        r = np.random.default_rng(8)
        for x in range(262, 366, 13) if gap else ():
            tree(p, x, 214, 62, '#8fb58a')
        for x in range(-10, 500, 38):
            if gap and 240 < x < 370:
                continue
            tree(p, x + r.uniform(-9, 9), 215 + r.uniform(-8, 12), 170 + r.uniform(-20, 30), ('#4f7a4c', '#5f8a55', '#6e9a5c')[x // 38 % 3])
        p.box(0, 215, W, H, '#7fa05e')

    def path(p):
        base(p, gap=True)
        p.poly([(300, 212), (318, 212), (330, 235), (270, 262), (330, H), (140, H), (215, 262), (292, 236)], '#dcc9a0')
    p1, p2 = paint(base), paint(path)
    small = over(over(p2, lambda p: person(p, 308, 196, 46, RED)), grid)
    return steps((p1, 'Only trees', 'nothing to look at', OFF), (p2, 'One subject', 'a path leads the eye in', ON),
                 (small, 'A small person', 'shows how large it is', ON))


def walker():
    """Street by day: the light first, then somebody walks into it."""
    def wall(p):
        p.box(0, 0, W, H, '#c98f63')
        for x in (40, 150):
            p.box(x, 60, x + 50, 140, '#5a7f86', 3)
        p.box(300, 90, 372, 250, '#3f5a55', 4)
        p.box(0, 250, W, H, '#a89a88')
    lit = paint(wall)
    v = np.mgrid[:H, :W]
    patch = blur((((v[1] - v[0] * .35) > 150) & ((v[1] - v[0] * .35) < 330)).astype(float)[..., None], 2)
    light = np.array([.46, .5, .6]) * (1 - patch) + 1.04 * patch
    for i in range(N):
        a, x = lit * light, -30 + max(0, i - 2) * 38
        if i > 2:
            x = min(x, 270)
            a = over(a, lambda p: person(p, x, 128, 170, '#f0c23f', look=1), dusk=.95 * (1 - patch))
        yield finish(np.clip(a, 0, 1), 'Find the light' if i < 3 else 'Wait' if x < 230 else 'Now', 'and a plain background' if i < 3
                     else 'somebody is coming' if x < 230 else 'they step into it', ok=ON if x >= 230 else None)


def night_street():
    base = night()
    wet = base.copy()
    wet[235:] = np.clip(base[235:] * .7 + blur(base[150:235][::-1], 2.5) * .75, 0, 1)
    shaken = sum(np.roll(np.roll(base, int(9 * np.sin(k * .5)), 1), k - 6, 0) for k in range(13)) / 13

    def shop(p):
        p.box(285, 95, 440, 250, '#ffdf9a', 4)
        p.box(285, 80, 440, 100, '#b03a3a', 3)
        for x in (320, 360, 400):
            p.box(x, 150, x + 18, 210, ('#c96f5a', '#5f8fae', '#8a5a94')[(x - 320) // 40], 4)
    glow = np.exp(-(((np.mgrid[:H, :W][1] - 360) / 130.) ** 2 + ((np.mgrid[:H, :W][0] - 190) / 110.) ** 2))[..., None]
    window_ = np.clip(over(wet, shop) + glow * [.14, .09, .02], 0, 1)
    lit = over(window_, lambda p: person(p, 245, 130, 160, '#3f6186', look=1), np.array([1.03, .95, .84]), .5 * ramp('x', 228, 262))
    return steps((shaken, 'Free in the hand', 'shaken', OFF), (wet, 'Lean on a wall', 'sharp; wet streets shine', ON),
                 (lit, 'Use a shop window', 'it is your lamp', ON))


# The guide: everything else

def silhouette():
    glow = sky('#5a4a8a', '#ffb765', 235)
    ground = lambda p: p.box(0, 262, W, H, '#1a1518')
    who = lambda arms, look: lambda p: person(p, 240, 100, 200, RED, look=look, arms=arms)
    auto = over(over(np.clip((glow * .55 + glow.mean(2, keepdims=True) * .45) * .55 + .42, 0, 1), lambda p: p.box(0, 262, W, H, '#8f8078')), who('down', 0), dusk=.75)
    black = lambda arms, look: over(over(glow, ground), who(arms, look), .04)
    return steps((auto, 'AUTO', 'neither light nor dark', OFF), (black('down', 0), 'LIGHT -2', 'black, but the shape is a block', None),
                 (black('out', 1), 'Arms away, face in profile', 'the shape speaks', ON))


def concert():
    v = np.mgrid[:H, :W].astype(float)
    beams = sum(np.exp(-((v[1] - (x + (240 - x) * v[0] / 210)) / (6 + v[0] * .13)) ** 2)[..., None] * np.array(c)
                for x, c in ((60, (.55, .15, .6)), (240, (.7, .6, .45)), (420, (.15, .3, .75)))) * np.clip(1 - v[0] / 330, 0, 1)[..., None]
    stage = np.clip(.03 + beams * .75, 0, 1)
    singer = lambda eyes: lambda p: (person(p, 240, 108, 165, '#d9604a', eyes=eyes), p.line([(229, 152), (237, 131)], '#4a4a55', 4),
                                     p.oval(238, 129, 4, 4, '#6a6a78'))
    spots = [(x, 292 + 7 * np.sin(x)) for x in range(10, 480, 46)]

    def crowd(p):
        for i, (x, y) in enumerate(spots):
            top, hair, _, _ = FRIENDS[i % 5]
            p.box(x - 23, y + 14, x + 23, H + 30, top, 10)
            p.oval(x, y, 18, 19, hair)
    good = over(over(np.clip(stage * 1.35 + .05, 0, 1), singer('happy')), crowd, .22)
    burnt = over(over(np.clip(stage * 1.7 + .22, 0, 1), singer('dot'), 1.0) , crowd, .4)
    m = (over(np.zeros((H, W, 3)), singer('dot')).max(2, keepdims=True) > .02) * .62
    burnt = burnt * (1 - m) + m
    return steps((over(over(stage * .5 + .03, singer('dot'), dusk=1) * .75, crowd, 1.15), 'Flash', 'lights the heads before you', OFF),
                 (burnt, 'AUTO', 'the face burns out', OFF), (good, 'Tap the face, LIGHT -0.7', 'face and beams', ON))


def food():
    a = arr(photo('coffee')) ** 2.2
    tint = lambda g, k: np.clip(a * np.array(g) * k, 0, 1) ** (1 / 2.2)
    side = .62 + .75 * ramp('x', 0, W)
    return steps((tint((1.35, .85, .3), .55), 'Room lamp', 'yellow and dull', OFF), (tint((1.08, .97, .8), .75), 'WHITE turned down', 'white is white again', None),
                 (np.clip(tint((1, 1, 1.12), 1.15) * side, 0, 1), 'Beside a window', 'lamps off: fresh, with shape', ON))


def water():
    r = np.random.default_rng(6)
    noise = gaussian_filter(r.random((H * 3, W)), (1.6, 1.1))
    noise = (noise - noise.min()) / (noise.max() - noise.min())
    streak = gaussian_filter(r.random((H * 3, W)), (60, 1.6))
    streak = (streak - streak.min()) / (streak.max() - streak.min())

    def rock(p):
        p.box(0, 0, W, H, '#4c6b45')
        for x in range(0, 500, 60):
            p.oval(x, 20, 46, 34, ('#55784c', '#3f5c3a')[x // 60 % 2])
        p.poly([(0, 60), (175, 40), (165, 250), (0, 270)], '#5a544c')
        p.poly([(480, 60), (305, 40), (318, 250), (480, 270)], '#665f55')
        p.box(0, 240, W, H, '#3f6670')
    base = paint(rock)
    fall = gaussian_filter(paint(lambda p: (p.box(0, 0, W, H, '#000000'), p.poly([(172, 36), (308, 36), (322, 252), (160, 252)], '#ffffff'),
                                            p.oval(240, 256, 125, 20, '#ffffff'))), (2, 2, 0))
    for i, n in enumerate((500, 250, 160, 125, 60, 30, 15, 10, 8, 6, 4, 3)):
        k = (i / 11) ** 1.2
        drops = gaussian_filter(noise[200:200 + H], (.1 + k * 40, k * .8))
        drops = np.clip((drops - drops.mean()) * (3 - k) + .72, .34, 1)
        silk = .55 + .45 * streak[300:300 + H]
        w = (drops * (1 - k) + silk * k)[..., None] * np.array([.93, .98, 1])
        yield finish(base * (1 - fall) + w * fall, f'1/{n}', 'every drop' if i < 3 else 'silk: put the phone down' if i > 7 else '',
                     ok=ON if i > 7 else None)


def keystone():
    def scene(k):
        def f(p):
            q = lambda u, v: (240 + (u - .5) * 300 * (1 - k * (1 - v)), 26 + v * 262)
            quad = lambda u0, v0, u1, v1, c: p.poly([q(u0, v0), q(u1, v0), q(u1, v1), q(u0, v1)], c)
            quad(0, 0, 1, 1, '#d9b98a')
            quad(-.03, -.03, 1.03, .03, '#8a5a3e')
            for row in range(4):
                for col in range(5):
                    u, v = .07 + col * .185, .09 + row * .225
                    if row == 3 and col == 2:
                        quad(u, v, u + .12, 1, '#5b3f2e')
                    else:
                        quad(u, v, u + .12, v + .14, '#5f7d8a')
                        quad(u + .055, v, u + .065, v + .14, '#efe6d3')
            p.box(0, 288, W, H, '#8f8a82')
        return over(over(sky('#9cc6de', '#e4eef0', 280), f), grid)
    for t in T:
        k = .42 * (1 - np.clip(t * 1.3 - .15, 0, 1))
        yield finish(scene(k), 'Phone tilted up' if k > .3 else 'Phone upright' if k < .03 else 'Straighten it', 'the walls fall inwards' if k > .3
                     else 'walls straight: step back to fit it' if k < .03 else '', ok=OFF if k > .3 else ON if k < .03 else None)


SCENES = {f.__name__.replace('_', ''): f for f in (
    closer, thirds, light, flash, freeze, white_black, window, angle, place, horizon, roll, portrait, group, backlit, selfie, friends, selfie_view,
    selfie_night, sunset, woods, walker, night_street, silhouette, concert, food, water, keystone)}
