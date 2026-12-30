"""The drawn examples of demos.py that go step by step: a common mistake, then how to do it better."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, rotate

from demos import H, N, SPEED, SPEEDS, T, W, arr, draw, expose, finish, head, iso_noise, moving, night, photo, snow

SKIN, HAIR, INK, RED, BLUE = '#e9b892', '#3b2a21', '#1f1c1a', '#c8432f', '#3f6186'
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


def over(back, f, gain=1.0):
    """Draws `f` on a picture; `gain` darkens or brightens only what was drawn. A number or a map."""
    black = paint(lambda p: (p.box(0, 0, W, H, '#000000'), f(p)))
    white = paint(lambda p: (p.box(0, 0, W, H, '#ffffff'), f(p)))
    alpha = 1 - np.clip((white - black).mean(2, keepdims=True), 0, 1)
    return np.clip(back * (1 - alpha) + black * gain, 0, 1)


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


# People

def person(p, x, eye, h, top=RED, look=0, arms='down', heads=1.0, legs=1.0, skin=SKIN, hair=HAIR, pants='#2d3a50'):
    """A whole body of height h with its eyes at `eye`. look: -1 left, 1 right."""
    r = h * .085 * heads
    neck, hip = eye + r * 1.1, eye + r * 1.1 + h * .33
    foot = hip + h * .47 * legs
    w = h * .1 * (heads ** .5)
    for side in (-1, 1):
        p.line([(x + side * w * .5, hip - 4), (x + side * w * .62 * legs, foot)], pants, w * .85 / heads ** .5)
        hand = (x + side * w * 1.45, hip) if arms == 'down' else (x + side * w * 3.1, neck - h * .06)
        p.line([(x + side * w * .95, neck + w * .55), hand], top, w * .6)
        p.oval(*hand, w * .32, w * .32, skin)
    p.box(x - w * 1.15, neck + 1, x + w * 1.15, hip + 2, top, w * .55)
    p.box(x - r * .35, eye, x + r * .35, neck + 4, skin)
    p.oval(x - look * r * .12, eye - r * .15, r * 1.06, r * 1.1, hair)
    p.oval(x + look * r * .18, eye + r * .12, r * .82, r * .95, skin)
    if r > 6:
        for side in (-1, 1):
            p.oval(x + (look * .42 + side * .32) * r, eye, r * .1, r * .13, INK)
        p.arc(x + look * r * .38, eye + r * .42, r * .3, r * .22, 20, 160, '#8c3b2e', r * .09)
    if look:
        p.poly([(x + look * r * .92, eye + r * .1), (x + look * r * 1.18, eye + r * .3), (x + look * r * .9, eye + r * .36)], skin)


def bust(p, x, y, r, top=RED, turn=0.0, pitch=0.0, nose=1.0, hard=False, skin=SKIN, hair=HAIR, arm=None, long=True):
    """Head and shoulders. turn: -1 to 1 sideways; pitch: above 0 seen from above, below 0 from below."""
    p.oval(x, y + r * 2.55, r * 1.75, r * 1.25, top)
    p.box(x - r * 1.75, y + r * 2.5, x + r * 1.75, y + r * 9, top)
    if arm:
        p.line([(x + np.sign(arm[0] - x) * r * 1.3, y + r * 2.1), arm], top, r * .62)
    if long:
        p.box(x - r * 1.02, y - r * .1, x + r * 1.02, y + r * 1.5, hair, r * .4)
    p.box(x - r * .34, y + r * .5, x + r * .34, y + r * 1.55, '#d39f7a' if skin == SKIN else skin)
    p.oval(x, y - r * .2, r * 1.04, r * (1.12 + .1 * pitch), hair)
    chin = 1 - .25 * pitch
    p.oval(x + turn * r * .08, y + r * .1, r * .82, r * 1.0, skin)
    p.oval(x + turn * r * .08, y + r * .5, r * .66 * chin, r * .66, skin)
    u, v = x + turn * r * .3, y + pitch * r * .22
    big = 1 + .3 * pitch
    for side in (-1, 1):
        e = u + side * r * .33
        if hard:
            p.oval(e, v + r * .02, r * .25, r * .22, '#a9744f')
        p.oval(e, v, r * .15 * big, r * .1 * big, '#ffffff')
        p.oval(e + turn * r * .03, v, r * .08 * big, r * .095 * big, INK)
        p.oval(e + r * .03, v - r * .03, r * .025, r * .025, '#ffffff')
        p.arc(e, v - r * .08, r * .2, r * .14, 200, 340, hair, r * .06)
    if hard:
        p.poly([(u - r * .16, v + r * .4), (u + r * .16, v + r * .4), (u, v + r * .6)], '#b07a55')
        p.box(x - r * .34, y + r * 1.05, x + r * .34, y + r * 1.5, '#9a6644')
    n = r * .1 * nose
    p.oval(u + turn * r * .05, v + r * .34, n * 1.35, n, '#d99c76')
    p.line([(u + turn * r * .06, v + r * .08), (u + turn * r * .1, v + r * .3)], '#d99c76', r * .06 * nose)
    p.arc(u, v + r * .5, r * .28, r * .2, 15, 165, '#a8402f', r * .08)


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
    def dog(p):
        p.box(0, 0, W, H, '#2a2a2e')
        p.box(0, 235, W, H, '#212124')
        p.oval(240, 330, 130, 120, '#141416')
        for side in (-1, 1):
            p.poly([(240 + side * 40, 95), (240 + side * 92, 120), (240 + side * 88, 205), (240 + side * 58, 190)], '#0c0c0e')
        p.oval(240, 150, 66, 72, '#18181b')
        p.oval(240, 188, 38, 32, '#202024')
        p.oval(240, 172, 14, 10, '#050506')
        for side in (-1, 1):
            p.oval(240 + side * 27, 138, 9, 9, '#5a3d22')
            p.oval(240 + side * 27, 138, 5, 5, '#000000')
            p.oval(240 + side * 27 + 2, 135, 2, 2, '#ffffff')
    white, black = snow(), paint(dog)
    return steps((expose(white, -1.3), 'White on AUTO', 'turns grey', OFF), (white, 'LIGHT +1.3', 'white is white', ON),
                 (expose(black, 2.2), 'Black on AUTO', 'turns grey', OFF), (black, 'LIGHT -1.3', 'black is black', ON))


def from_above(angle_, bright=1.0):
    """A room seen from above: the window shines from `angle_`, measured from the camera."""
    a = np.radians(angle_)
    x, y, r = 100, 95, 105 if angle_ < 30 else 75 if angle_ < 90 else 60
    wx, wy = x + np.sin(a) * r, y + np.cos(a) * r

    def f(p):
        p.box(0, 0, 184, H, '#e9e1cf')
        side = np.array([np.cos(a), -np.sin(a)]) * 34
        for k in (-1, 0, 1):
            sx, sy = wx + side[0] * k * .7, wy + side[1] * k * .7
            p.line([(sx, sy), (x + (sx - x) * .42, y + (sy - y) * .42)], '#f2b632', 3)
        p.line([(wx - side[0], wy - side[1]), (wx + side[0], wy + side[1])], '#5a9fc4', 8)
        p.oval(x, y, 25, 12, RED)
        p.oval(x, y, 13, 14, HAIR)
        p.poly([(x - 5, y + 12), (x + 5, y + 12), (x, y + 20)], SKIN)
        cy = 165
        p.box(x - 14, cy - 4, x + 14, cy + 4, INK, 2)
        p.line([(x, cy - 8), (x, y + 26)], '#a59b88', 1.5)
        p.line([(184, 0), (184, H)], '#ffffff', 3)
    # A real room gives some light back into the shadows.
    soft = head(angle_) if angle_ > 90 else head(angle_) * .62 + head(10) * .36
    face = np.clip(soft * [1, .9, .8], 0, 1)
    if bright != 1:
        warm = np.array([.93, .72, .57])
        y0, x0 = np.mgrid[:H, :W]
        inside = np.clip(1 - ((x0 - W / 2) / 97) ** 2 - ((y0 - H / 2 + 6) / 128) ** 2, 0, 1)
        lifted = head(20) * warm * .92
        m = np.clip(inside * 14, 0, 1)[..., None]
        face = np.clip(face * 1.9 + .25, 0, 1) * (1 - m) + lifted * m
    out = np.zeros((H, W, 3))
    out[:, 184:] = face[:, 92:92 + W - 184]
    left = paint(f)
    out[:, :185] = left[:, :185]
    return out


def window():
    return steps((from_above(5), 'Window behind you', 'soft, but flat', None),
                 (from_above(52), 'Turned a quarter', 'shape, and kind skin', ON),
                 (from_above(172), 'Window behind them', 'the face goes dark', OFF),
                 (from_above(172, 2), 'Tap the face, LIGHT +1', 'bright face, glowing edge', ON))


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


# The guide: people

def portrait():
    def busy(p):
        park(p)
        p.box(350, 60, 420, 110, '#e8c02e', 4)
        p.line([(385, 110), (385, 240)], '#444444', 6)
        p.box(60, 170, 150, 235, '#b03a3a', 8)
        p.line([(243, 0), (243, 90)], '#5a4636', 9)
    street_ = paint(busy)
    calm = blur(paint(lambda p: park(p, 260)), 9) * .8
    sun = lambda p: bust(p, 240, 130, 62, '#efe9dd', hard=True)
    return steps((np.clip(over(street_, sun, 1.12) * 1.06, 0, 1), 'Midday sun', 'dark eyes, busy background', OFF),
                 (over(calm, lambda p: bust(p, 240, 140, 104, '#efe9dd', nose=2.3)), 'Too close', 'the nose grows', OFF),
                 (over(calm, lambda p: bust(p, 250, 120, 58, '#efe9dd', turn=-.4)), 'Shade, two steps back', 'calm background', ON))


def group():
    back = blur(paint(park), 2)
    look = [('#c8432f', '#3b2a21'), ('#3f6186', '#1f1a17'), ('#e0a33a', '#7a4a24'), ('#5b8757', '#2b211c'), ('#8a5a94', '#4a3324'), ('#2f7f86', '#22201e')]

    def people(spots):
        def f(p):
            for i, (x, y, r) in enumerate(spots):
                bust(p, x, y, r, look[i % 6][0], hair=look[i % 6][1], long=i % 2 == 0)
        return f
    cut = over(back, people([(6, 130, 40), (120, 120, 40), (240, 130, 40), (360, 120, 40), (476, 130, 40)]))
    far = blur(over(back, people([(120, 88, 24), (240, 84, 24), (360, 88, 24)])), 3.2)
    rows = over(far, people([(70, 165, 42), (185, 172, 42), (300, 172, 42), (415, 165, 42)]))
    curve = over(back, people([(95, 128, 31), (166, 142, 31), (240, 148, 31), (314, 142, 31), (385, 128, 31)]))
    return steps((cut, 'No room at the sides', 'someone is cut off', OFF), (rows, 'Two deep rows', 'the back one is not sharp', OFF),
                 (curve, 'One gentle curve', 'same distance: all sharp', ON))


def backlit():
    bright = sky('#9cc8e6', '#fff3d6', 260)
    who = lambda p: bust(p, 240, 128, 60, '#8a5a94')
    auto = over(bright, who, .22)
    tap = over(auto, lambda p: [p.line(q, '#ffd257', 2.5) for q in ([(196, 86), (284, 86), (284, 178), (196, 178), (196, 86)],)])
    lit = over(np.clip(bright * .35 + .68, 0, 1), who, .95)
    return steps((auto, 'AUTO', 'the sky wins, the face is dark', OFF), (tap, 'Tap the face', 'then raise LIGHT', None),
                 (lit, 'LIGHT +1', 'face clear; a white sky is fine', ON))


# The guide: selfies

def selfie():
    room = blur(paint(lambda p: (p.box(0, 0, W, H, '#cdbfa8'), p.box(40, 40, 150, 200, '#8a6f52'), p.box(330, 70, 440, 220, '#6f8a72'))), 6)
    glare = blur(paint(lambda p: (p.box(0, 0, W, H, '#cdbfa8'), p.box(140, 0, 340, 240, '#ffffff'))), 5)
    behind = over(glare, lambda p: bust(p, 240, 130, 62, BLUE, arm=(400, 330)), .28)
    low = over(room * .9, lambda p: bust(p, 240, 110, 78, BLUE, pitch=-1, nose=1.7, arm=(420, 330)))
    good = over(room, lambda p: bust(p, 235, 138, 62, BLUE, pitch=.8, turn=.35, arm=(390, 330)), .82 + .26 * ramp('x', 330, 150))
    return steps((behind, 'Window behind you', 'dark face', OFF), (low, 'Phone too low', 'big chin and nose', OFF),
                 (good, 'Face the window', 'phone a little above your eyes', ON))


def friends():
    back = blur(paint(park), 5)
    look = [('#c8432f', '#3b2a21'), ('#3f6186', '#1f1a17'), ('#e0a33a', '#7a4a24'), ('#5b8757', '#2b211c'), ('#8a5a94', '#4a3324')]

    def people(spots):
        def f(p):
            for x, y, r, i, turn in spots:
                bust(p, x, y, r, look[i][0], turn=turn, hair=look[i][1], long=i % 2 == 0, arm=(430, 340) if i == 9 else None)
        return f

    def upright(a):
        out = a * .06
        out[:, 125:355] = a[:, 125:355]
        return out
    apart = upright(over(back, people([(164, 140, 27, 1, 0), (240, 140, 27, 0, 0), (316, 140, 27, 2, 0)])))
    close = upright(over(back, people([(196, 92, 44, 1, .3), (290, 108, 44, 2, -.3), (236, 180, 50, 0, 0)])))
    wide = over(back, people([(110, 110, 42, 3, .4), (196, 90, 42, 1, .2), (290, 92, 42, 2, -.2), (374, 112, 42, 4, -.4), (242, 178, 50, 0, 0)]))
    return steps((apart, 'Heads in a row', 'far apart, stiff', OFF), (close, 'Heads together', 'at different heights', ON),
                 (wide, 'More than three', 'turn the phone sideways', ON))


def selfie_view():
    base = over(SEE, view)
    hide = over(base, lambda p: bust(p, 245, 150, 92, '#e0a33a'))
    good = over(base, lambda p: bust(p, 385, 200, 46, '#e0a33a', turn=-.3, pitch=.4), .85 + .22 * ramp('x', 440, 340))
    tilted = np.clip(rotate(np.pad(good, ((70, 70), (70, 70), (0, 0)), mode='edge'), -9, reshape=False, order=1), 0, 1)[70:-70, 70:-70]
    return steps((hide, 'In the middle', 'you hide the view', OFF), (tilted, 'Phone not level', 'the lake runs out', OFF),
                 (over(good, grid), 'In a lower corner', 'arm long, sun from the side', ON))


def selfie_night():
    lights = blur(night(), 5)
    who = lambda p: bust(p, 240, 135, 64, '#2f7f86', arm=(400, 330))
    dark = iso_noise(over(lights, who, .16), 2000)
    warm = over(lights, who, np.array([1.02, .86, .66]) * (.55 + .5 * ramp('x', 360, 160)))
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
    light = .34 + .72 * patch
    for i in range(N):
        a, x = lit * light, -30 + max(0, i - 2) * 38
        if i > 2:
            x = min(x, 270)
            a = over(a, lambda p: person(p, x, 128, 170, '#f0c23f', look=1), .34 + .72 * patch)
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
    lit = over(window_, lambda p: person(p, 245, 130, 160, '#3f6186', look=1), np.array([1, .84, .62]) * (.35 + .6 * (1 - ramp('x', 215, 275))))
    return steps((shaken, 'Free in the hand', 'shaken', OFF), (wet, 'Lean on a wall', 'sharp; wet streets shine', ON),
                 (lit, 'Use a shop window', 'it is your lamp', ON))


# The guide: everything else

def silhouette():
    glow = sky('#5a4a8a', '#ffb765', 235)
    ground = lambda p: p.box(0, 262, W, H, '#1a1518')
    who = lambda arms, look: lambda p: person(p, 240, 95, 210, RED, look=look, arms=arms)
    auto = over(over(np.clip((glow * .55 + glow.mean(2, keepdims=True) * .45) * .55 + .42, 0, 1), lambda p: p.box(0, 262, W, H, '#6f625c')), who('down', 0), .55)
    black = lambda arms, look: over(over(glow, ground), who(arms, look), .04)
    return steps((auto, 'AUTO', 'neither light nor dark', OFF), (black('down', 0), 'LIGHT -2', 'black, but the shape is a block', None),
                 (black('out', 1), 'Arms away, face in profile', 'the shape speaks', ON))


def concert():
    v = np.mgrid[:H, :W].astype(float)
    beams = sum(np.exp(-((v[1] - (x + (240 - x) * v[0] / 210)) / (6 + v[0] * .13)) ** 2)[..., None] * np.array(c)
                for x, c in ((60, (.55, .15, .6)), (240, (.7, .6, .45)), (420, (.15, .3, .75)))) * np.clip(1 - v[0] / 330, 0, 1)[..., None]
    stage = np.clip(.03 + beams * .75, 0, 1)
    singer = lambda p: (person(p, 240, 108, 165, '#8a2f3a', arms='down'), p.line([(228, 150), (236, 124)], '#111111', 4))
    r = np.random.default_rng(2)
    heads = [(x, 292 + r.uniform(-8, 8)) for x in range(10, 480, 44)]
    crowd = lambda p: [(p.oval(x, y, 17, 20, HAIR), p.box(x - 24, y + 17, x + 24, H + 30, '#4a5568', 9)) for x, y in heads]
    good = over(over(np.clip(stage * 1.35 + .02, 0, 1), singer, np.array([1.08, .98, .9])), crowd, .1)
    burnt = over(np.clip(stage * 1.9 + .1, 0, 1), lambda p: (person(p, 240, 108, 165, '#ffd9d9', skin='#ffffff', hair='#b9a08e')), 1.15)
    return steps((over(over(stage * .4, singer, .16), crowd, 1.7), 'Flash', 'lights the heads before you', OFF),
                 (over(burnt, crowd, .25), 'AUTO', 'the face burns out', OFF), (good, 'Tap the face, LIGHT -0.7', 'face and beams', ON))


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
    closer, thirds, freeze, white_black, window, angle, place, horizon, roll, portrait, group, backlit, selfie, friends, selfie_view,
    selfie_night, sunset, woods, walker, night_street, silhouette, concert, food, water, keystone)}
