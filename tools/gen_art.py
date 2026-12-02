"""Procedural pixel-art generator for JETDELVE.

Run from the project root:  python tools/gen_art.py
Writes every PNG the game uses into assets/ (sprites, tiles, icons, backgrounds, font).
Deterministic: same output every run.
"""
import math
import os
import random

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A = os.path.join(ROOT, "assets")

OUT = (20, 12, 28)


def hx(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def mix(c1, c2, t):
    return tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3)) + (255,)


def darken(c, f=0.7):
    return (int(c[0] * f), int(c[1] * f), int(c[2] * f), c[3] if len(c) > 3 else 255)


def lighten(c, f=0.3):
    return mix(c, (255, 255, 255), f)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = [[None] * w for _ in range(h)]

    def set(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            if c is not None and len(c) == 3:
                c = c + (255,)
            self.px[y][x] = c

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[y][x]
        return None

    def rect(self, x, y, w, h, c):
        for j in range(h):
            for i in range(w):
                self.set(x + i, y + j, c)

    def line(self, x0, y0, x1, y1, c, w=1):
        x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            for i in range(w):
                self.set(x0 + i, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def ellipse(self, cx, cy, rx, ry, c):
        for y in range(self.h):
            for x in range(self.w):
                nx = (x + 0.5 - cx) / rx
                ny = (y + 0.5 - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    self.set(x, y, c)

    def shaded(self, cx, cy, rx, ry, base, dark=None, light=None, shine=True):
        """Filled ellipse lit from the top-left."""
        dark = dark or darken(base, 0.62)
        light = light or lighten(base, 0.35)
        for y in range(self.h):
            for x in range(self.w):
                nx = (x + 0.5 - cx) / rx
                ny = (y + 0.5 - cy) / ry
                d2 = nx * nx + ny * ny
                if d2 <= 1.0:
                    lit = nx * 0.55 + ny * 0.85
                    col = base
                    if lit > 0.45:
                        col = dark
                    elif lit < -0.55 and d2 > 0.25:
                        col = light
                    self.set(x, y, col)
        if shine:
            sx = int(cx - rx * 0.45)
            sy = int(cy - ry * 0.5)
            self.set(sx, sy, (255, 255, 255, 255))
            if rx > 4:
                self.set(sx + 1, sy, lighten(base, 0.7))
                self.set(sx, sy + 1, lighten(base, 0.7))

    def poly(self, pts, c):
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            xs = []
            n = len(pts)
            for i in range(n):
                x0, y0 = pts[i]
                x1, y1 = pts[(i + 1) % n]
                if (y0 <= y + 0.5 < y1) or (y1 <= y + 0.5 < y0):
                    xs.append(x0 + (y + 0.5 - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for k in range(0, len(xs) - 1, 2):
                for x in range(int(round(xs[k])), int(round(xs[k + 1]))):
                    self.set(x, y, c)

    def ascii(self, rows, pal, ox=0, oy=0):
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in pal and pal[ch] is not None:
                    self.set(ox + i, oy + j, pal[ch])

    def outline(self, c=OUT, diag=False):
        add = []
        for y in range(self.h):
            for x in range(self.w):
                if self.px[y][x] is None:
                    nb = [(1, 0), (-1, 0), (0, 1), (0, -1)]
                    if diag:
                        nb += [(1, 1), (-1, 1), (1, -1), (-1, -1)]
                    for dx, dy in nb:
                        p = self.get(x + dx, y + dy)
                        if p is not None and p != c and p[3] > 0:
                            add.append((x, y))
                            break
        for x, y in add:
            self.px[y][x] = c + (255,) if len(c) == 3 else c

    def flip(self):
        c = Canvas(self.w, self.h)
        for y in range(self.h):
            c.px[y] = list(reversed(self.px[y]))
        return c

    def image(self):
        img = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        for y in range(self.h):
            for x in range(self.w):
                p = self.px[y][x]
                if p is not None:
                    img.putpixel((x, y), p)
        return img


def sheet(frames):
    w = sum(f.w for f in frames)
    h = max(f.h for f in frames)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    x = 0
    for f in frames:
        img.paste(f.image(), (x, 0))
        x += f.w
    return img


def save(img, *parts):
    path = os.path.join(A, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)


# ---------------------------------------------------------------- humanoids
def humanoid(pal, legs, bob=0, arm=0, flame=None, zombie=False, pick=False, scarf=None, short=False):
    """16x24 frame, facing right. legs = ((dx, lift), (dx, lift)) for back/front leg.
    short=True draws the hero 16 px (2 blocks) tall: same body, much shorter legs."""
    c = Canvas(16, 24)
    H, h, L = pal["H"], pal["h"], pal.get("L")
    V, v, S = pal["V"], pal["v"], pal["S"]
    O, o, b, Y = pal["O"], pal["o"], pal["b"], pal["Y"]
    J, j, G, B = pal["J"], pal["j"], pal["G"], pal["B"]
    shift = 4 if short else 0
    oy = bob + shift
    # legs (drawn first so torso overlaps hips)
    for idx, (dx, lift) in enumerate(legs):
        hipx = 6 if idx == 0 else 9
        col = o if idx == 0 else O
        fx = hipx + (max(-2, min(2, dx)) if short else dx)
        fy = 19 - (min(lift, 1) if short else lift)
        hip_y = 14 + shift
        c.line(hipx, hip_y, fx, max(hip_y, fy), col, 2)
        c.rect(fx - (0 if idx == 0 else 0), fy + 1, 3, 2, B)
        c.set(fx + 3, fy + 2, B if idx == 1 else None)
    # jetpack
    if J is not None:
        c.rect(2, 7 + oy, 3, 8, J)
        c.rect(2, 7 + oy, 1, 8, j)
        c.rect(3, 7 + oy, 2, 1, lighten(J, 0.4))
        c.rect(2, 15 + oy, 3, 1, pal["r"])
        if flame:
            fl = [(255, 240, 160, 255), (255, 170, 50, 255), (230, 70, 30, 255)]
            for k in range(flame):
                c.rect(2 + (k % 2 == 1), 16 + oy + k, 3 - (k % 2 == 1) * 1, 1, fl[min(k, 2)])
    # torso
    c.ascii([
        ".....oOOOOO.....",
        ".....oOOOOOO....",
        ".....oOOOOOO....",
        ".....oOOOOOO....",
        ".....bbbbYbb....",
    ], {"o": o, "O": O, "b": b, "Y": Y}, 0, 9 + oy)
    # head
    c.ascii([
        "......hHHHH.....",
        ".....hHHHHHHL...",
        ".....hHHHHHHLL..",
        "....hhhhhhhhh...",
        ".....sVVVVw.....",
        ".....sVVVVV.....",
        "......SSSSs.....",
    ], {"h": h, "H": H, "L": L, "V": V, "w": pal["w"], "s": v, "S": S}, 0, 2 + oy)
    # scarf: wraps the neck and trails behind (the hero's signature)
    if scarf and pal.get("scarf"):
        sc, sd = pal["scarf"], pal["scarf_d"]
        c.rect(6, 8 + oy, 5, 1, sc)
        for i, (dx, dy) in enumerate(scarf):
            c.set(5 + dx, 8 + oy + dy, sc if i % 2 == 0 else sd)
            c.set(5 + dx, 9 + oy + dy, sd)
    # arm
    if zombie:
        c.rect(9, 10 + oy, 5, 2, O)
        c.rect(13, 10 + oy, 2, 2, G)
    else:
        c.rect(9 + arm, 10 + oy, 2, 3, O)
        c.rect(9 + arm, 12 + oy, 2, 2, G)
    if pick:
        c.line(14, 6 + oy, 13, 12 + oy, (120, 80, 50, 255))
        c.rect(11, 5 + oy, 5, 1, (150, 150, 165, 255))
        c.set(11, 6 + oy, (150, 150, 165, 255))
    c.outline()
    return c


PLAYER_PAL = {
    "H": hx("e8c547"), "h": hx("b07a2a"), "L": hx("fff6a0"),
    "V": hx("2fd5e0"), "v": hx("187d96"), "w": hx("c8ffff"), "S": hx("f0b890"),
    "O": hx("e0702f"), "o": hx("a4441c"), "b": hx("3b2a3a"), "Y": hx("f0d060"),
    "J": hx("8a93a6"), "j": hx("4e5468"), "r": hx("3a3a46"),
    "G": hx("d8d8e0"), "B": hx("5a3a28"),
    "scarf": hx("e8406a"), "scarf_d": hx("a02048"),
}

GHOUL_PAL = {
    "H": hx("7a7f8a"), "h": hx("4a4e58"), "L": hx("6a5a3a"),
    "V": hx("88b070"), "v": hx("5a7a48"), "w": hx("ff4040"), "S": hx("6a8a58"),
    "O": hx("3e5a8c"), "o": hx("2a3c60"), "b": hx("4a3020"), "Y": hx("8a8a50"),
    "J": None, "j": None, "r": None,
    "G": hx("88b070"), "B": hx("3a2a20"),
}


# scarf tail offsets from the neck, per pose
HANG = [(-1, 1), (-1, 2), (-2, 3), (-2, 4)]
RUN_A = [(-1, 0), (-2, 0), (-3, 1), (-4, 1), (-5, 0)]
RUN_B = [(-1, 0), (-2, 1), (-3, 1), (-4, 0), (-5, 0)]
JUMP = [(-1, 1), (-2, 2), (-3, 2), (-4, 3)]
FALL = [(-1, -1), (-2, -2), (-3, -2), (-4, -3)]
FLY_A = [(-1, 1), (-2, 2), (-2, 3), (-3, 4), (-3, 5)]
FLY_B = [(-1, 1), (-1, 2), (-2, 3), (-2, 4), (-3, 5)]


def hero(*a, **k):
    """The player character: 2 blocks tall."""
    return humanoid(*a, short=True, **k)


def gen_player():
    st = ((0, 0), (0, 0))
    frames = [
        hero(PLAYER_PAL, st, scarf=HANG),                                   # 0 idle
        hero(PLAYER_PAL, st, bob=1, scarf=HANG),                            # 1 idle2
        hero(PLAYER_PAL, ((-3, 0), (3, 0)), arm=-1, scarf=RUN_A),           # 2 run
        hero(PLAYER_PAL, ((0, 0), (1, 2)), bob=-1, scarf=RUN_B),            # 3 run
        hero(PLAYER_PAL, ((3, 0), (-3, 0)), arm=1, scarf=RUN_A),            # 4 run
        hero(PLAYER_PAL, ((1, 2), (0, 0)), bob=-1, scarf=RUN_B),            # 5 run
        hero(PLAYER_PAL, ((-1, 1), (2, 3)), scarf=JUMP),                    # 6 jump
        hero(PLAYER_PAL, ((-2, 0), (1, 1)), arm=1, scarf=FALL),             # 7 fall
        hero(PLAYER_PAL, ((-1, 2), (1, 3)), flame=3, scarf=FLY_A),          # 8 fly
        hero(PLAYER_PAL, ((-1, 2), (1, 3)), flame=4, bob=1, scarf=FLY_B),   # 9 fly
    ]
    save(sheet(frames), "sprites", "player.png")


def gen_ghoul():
    frames = [
        humanoid(GHOUL_PAL, ((-2, 0), (2, 0)), zombie=True, pick=False),
        humanoid(GHOUL_PAL, ((0, 0), (1, 1)), bob=-1, zombie=True),
        humanoid(GHOUL_PAL, ((2, 0), (-2, 0)), zombie=True),
        humanoid(GHOUL_PAL, ((1, 1), (0, 0)), bob=-1, zombie=True),
    ]
    save(sheet(frames), "sprites", "ghoul.png")


# ---------------------------------------------------------------- blobs
def slime_frame(w, h, base, eye=OUT, size=16, spots=None):
    c = Canvas(size, size)
    cx = size / 2
    cy = size - 2 - h / 2
    c.shaded(cx, cy, w / 2, h / 2, base)
    # flat bottom
    for x in range(size):
        if c.get(x, size - 2) is not None:
            c.set(x, size - 2, darken(base, 0.55))
    ey = int(cy)
    c.rect(int(cx - w * 0.22) - 1, ey, 2, 2, eye)
    c.rect(int(cx + w * 0.22) - 0, ey, 2, 2, eye)
    if spots:
        for sx, sy in spots:
            c.set(int(cx + sx * w / 2), int(cy + sy * h / 2), lighten(base, 0.5))
    c.outline()
    return c


def gen_slimes():
    for name, base in (("slime", hx("5ec850")), ("magma_slime", hx("e8582a"))):
        sp = [(0.3, 0.1), (-0.1, 0.4)] if name == "magma_slime" else None
        frames = [
            slime_frame(13, 9, base, spots=sp),
            slime_frame(10, 13, base, spots=sp),
            slime_frame(15, 7, base, spots=sp),
        ]
        save(sheet(frames), "sprites", name + ".png")


def gen_bat():
    pal = {"x": hx("6a4a8a"), "X": hx("4a2e66"), "b": hx("8a6aa8"), "R": hx("ff5050"), "w": hx("f0f0f0")}
    up = [
        "x..............x",
        "xX............Xx",
        "xXX...bbbb...XXx",
        ".XXX.bbbbbb.XXX.",
        "..XXXbRbbRbXXX..",
        "...XXbbbbbbXX...",
        ".....bbwwbb.....",
        "......bbbb......",
        ".......bb.......",
        "................",
    ]
    down = [
        "................",
        "................",
        "......bbbb......",
        ".....bbbbbb.....",
        "..XXXbRbbRbXXX..",
        ".XXXXbbbbbbXXXX.",
        "XXX..bbwwbb..XXX",
        "XX....bbbb....XX",
        "x......bb......x",
        "................",
    ]
    frames = []
    for art in (up, down):
        c = Canvas(16, 12)
        c.ascii(art, pal, 0, 1)
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "bat.png")


def gen_eye():
    frames = []
    for k in range(2):
        c = Canvas(16, 16)
        # little wings
        wing = hx("8a2a3a")
        c.poly([(1, 5 + k), (5, 7), (5, 10), (2, 9 + k)], wing)
        c.poly([(15, 5 + k), (11, 7), (11, 10), (14, 9 + k)], wing)
        c.shaded(8, 8, 5.5, 5.5, hx("f0e8e0"), hx("b8a8a8"), hx("ffffff"), shine=False)
        c.ellipse(8 + (1 if k else 0), 8.5, 2.6, 2.6, hx("d02a3a"))
        c.ellipse(8 + (1 if k else 0), 8.5, 1.2, 1.2, OUT)
        c.set(7 + k, 7, (255, 255, 255, 255))
        c.set(4, 10, hx("d05050"))
        c.set(5, 11, hx("d05050"))
        c.set(12, 5, hx("d05050"))
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "eye.png")


def gen_spitter():
    frames = []
    for k in range(2):
        c = Canvas(16, 16)
        wing = hx("c0f0a0")
        c.poly([(2, 4 - k), (6, 6), (5, 8)], wing)
        c.poly([(14, 4 - k), (10, 6), (11, 8)], wing)
        c.shaded(8, 9, 5.5, 5, hx("8ac040"))
        c.rect(5, 11, 6, 2 + k, hx("402018"))
        c.set(6, 11, (255, 255, 255, 255))
        c.set(9, 11, (255, 255, 255, 255))
        c.rect(5, 7, 2, 2, OUT)
        c.rect(10, 7, 2, 2, OUT)
        c.set(5, 7, hx("ffff80"))
        c.set(10, 7, hx("ffff80"))
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "spitter.png")


def gen_burrower():
    frames = []
    for k in range(2):
        c = Canvas(16, 16)
        c.shaded(7, 9, 6, 5.5, hx("8a5a3a"))
        # drill nose
        drill = hx("b8b8c8")
        c.poly([(11, 5), (16, 9), (11, 13)], drill)
        for i in range(3):
            c.line(12 + i, 6 + i + k, 12 + i, 12 - i - k, darken(drill, 0.7) if i % 2 == k else drill)
        c.rect(7, 7, 2, 2, OUT)
        c.set(7, 7, hx("ffd040"))
        # claws
        c.rect(3, 13, 2, 2, hx("e0c0a0"))
        c.rect(7, 14, 2, 1, hx("e0c0a0"))
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "burrower.png")


def gen_sporeling():
    frames = []
    for k in range(2):
        c = Canvas(12, 12)
        r = 4.5 + k * 0.5
        c.shaded(6, 6, r, r, hx("e070b0"))
        for sx, sy in ((4, 4), (8, 5), (6, 8), (3, 7)):
            c.set(sx, sy, hx("ffd0f0"))
        c.set(5, 6, OUT)
        c.set(7, 6, OUT)
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "sporeling.png")


def gen_shroom():
    frames = []
    for k in range(4):
        c = Canvas(16, 20)
        bob = 1 if k % 2 else 0
        # stem / legs
        lx = [(-1, 1), (0, 0), (1, -1), (0, 0)][k]
        c.rect(6 + lx[0], 15, 2, 4, hx("d8c8a8"))
        c.rect(9 + lx[1], 15, 2, 4, hx("c8b898"))
        c.rect(5, 10 + bob, 7, 6, hx("e8dcc0"))
        c.rect(5, 10 + bob, 1, 6, hx("b8a888"))
        c.rect(6, 12 + bob, 1, 1, OUT)
        c.rect(9, 12 + bob, 1, 1, OUT)
        # cap
        cap = hx("5a8ae0")
        c.shaded(8, 8 + bob, 7.5, 4.5, cap)
        for x in range(1, 15):
            if c.get(x, 10 + bob) == cap or c.get(x, 10 + bob) is not None:
                pass
        for sx, sy in ((4, 6), (9, 5), (12, 8), (7, 8)):
            c.set(sx, sy + bob, hx("b0e8ff"))
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "shroom.png")


def gen_imp():
    frames = []
    for k in range(2):
        c = Canvas(16, 16)
        wing = hx("6a1a2a")
        c.poly([(1, 3 + k * 2), (6, 7), (5, 10)], wing)
        c.poly([(15, 3 + k * 2), (10, 7), (11, 10)], wing)
        c.shaded(8, 9, 4.5, 5, hx("e04030"))
        # horns
        c.set(5, 3, hx("f0e0b0"))
        c.set(5, 4, hx("f0e0b0"))
        c.set(11, 3, hx("f0e0b0"))
        c.set(11, 4, hx("f0e0b0"))
        c.rect(6, 7, 2, 2, hx("ffe040"))
        c.rect(9, 7, 2, 2, hx("ffe040"))
        c.set(7, 8, OUT)
        c.set(10, 8, OUT)
        c.rect(7, 11, 3, 1, OUT)
        # tail
        c.line(8, 14, 11, 15, hx("a02020"))
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "imp.png")


# ---------------------------------------------------------------- bosses
def gen_moth():
    frames = []
    for k in range(2):
        c = Canvas(48, 40)
        wing = hx("8a7aa8")
        wing_d = hx("5a4a7a")
        spread = 0 if k == 0 else 5
        for side in (-1, 1):
            pts = [(24, 14), (24 + side * 22, 2 + spread), (24 + side * 23, 16 + spread // 2), (24 + side * 10, 22)]
            c.poly(pts, wing)
            pts2 = [(24, 22), (24 + side * 18, 26 + spread // 2), (24 + side * 14, 36 - spread // 2), (24 + side * 4, 30)]
            c.poly(pts2, wing_d)
            # eye spots
            ex = 24 + side * 14
            c.ellipse(ex, 11 + spread * 0.6, 3.5, 3.5, hx("f0d070"))
            c.ellipse(ex, 11 + spread * 0.6, 1.8, 1.8, hx("402040"))
        c.shaded(24, 21, 5, 11, hx("c8b8a0"))
        for y in range(14, 31, 3):
            c.line(20, y, 28, y, hx("9a8a70"))
        c.rect(21, 11, 2, 2, hx("ff4060"))
        c.rect(26, 11, 2, 2, hx("ff4060"))
        # antennae
        c.line(22, 10, 17, 2, hx("c8b8a0"))
        c.line(26, 10, 31, 2, hx("c8b8a0"))
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "boss_moth.png")


def gen_mycelord():
    frames = []
    for k in range(2):
        c = Canvas(48, 48)
        bob = k
        # stem body
        c.shaded(24, 34, 11, 13, hx("e8d8b8"), hx("b0a080"), hx("fff8e8"), shine=False)
        # face
        c.rect(18, 30 + bob, 3, 4, OUT)
        c.rect(27, 30 + bob, 3, 4, OUT)
        c.set(19, 31 + bob, hx("80ffe0"))
        c.set(28, 31 + bob, hx("80ffe0"))
        c.rect(20, 38 + bob, 8, 2, OUT)
        for x in range(21, 28, 2):
            c.set(x, 38 + bob, (255, 255, 255, 255))
        # arms
        c.line(13, 32, 5, 40 - bob * 2, hx("d8c8a8"), 3)
        c.line(34, 32, 42, 40 - bob * 2, hx("d8c8a8"), 3)
        # cap (drawn on its own canvas, bottom trimmed flat, then pasted over the body)
        cap = Canvas(48, 48)
        cap.shaded(24, 18 - bob, 23, 13, hx("7a3ac0"), hx("4a1a80"), hx("a868e8"))
        for sx, sy, r in ((12, 12, 3), (30, 9, 2.5), (38, 17, 2), (21, 18, 2), (6, 20, 1.5)):
            cap.ellipse(sx, sy - bob, r, r, hx("60f0d0"))
        for y in range(48):
            for x in range(48):
                p = cap.get(x, y)
                if p is not None and y <= 24 - bob:
                    c.set(x, y, darken(p, 0.75) if y == 24 - bob else p)
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "boss_mycelord.png")


def gen_magma_heart():
    frames = []
    for k in range(2):
        c = Canvas(48, 48)
        r = 14 + k
        c.shaded(24, 24, r + 3, r + 3, hx("3a2a2a"), hx("221818"), hx("5a4444"), shine=False)
        # cracks of lava
        rng = random.Random(7 + k)
        for _ in range(9):
            a = rng.random() * math.tau
            c.line(24, 24, 24 + math.cos(a) * (r + 2), 24 + math.sin(a) * (r + 2), hx("ff7020"))
        c.shaded(24, 24, 8 + k, 8 + k, hx("ff9030"), hx("e04010"), hx("ffe070"))
        c.ellipse(24, 24, 3, 4, hx("fff0a0"))
        c.rect(23, 22, 2, 4, OUT)
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "boss_magma.png")


# ---------------------------------------------------------------- projectiles & pickups
def gen_projectiles():
    # bolt 8x5
    c = Canvas(8, 5)
    c.rect(1, 1, 6, 3, hx("2fd5e0"))
    c.rect(4, 2, 3, 1, hx("e0ffff"))
    c.set(7, 2, (255, 255, 255, 255))
    c.outline(hx("0a4a6a"))
    save(c.image(), "sprites", "bolt.png")
    # pickaxe 12x12 (rotates in game)
    c = Canvas(12, 12)
    c.line(2, 10, 8, 4, hx("8a5a30"), 1)
    c.line(3, 10, 9, 4, hx("6a4020"), 1)
    pts = [(4, 1), (8, 2), (10, 4), (11, 8), (9, 6), (7, 4), (5, 3)]
    c.poly(pts, hx("b8c0d0"))
    c.set(5, 1, (255, 255, 255, 255))
    c.outline()
    save(c.image(), "sprites", "pick.png")
    # drill 10x10
    c = Canvas(10, 10)
    c.poly([(1, 2), (9, 5), (1, 8)], hx("c0c8d8"))
    c.line(3, 3, 3, 7, hx("808898"))
    c.line(6, 4, 6, 6, hx("808898"))
    c.rect(0, 3, 1, 4, hx("e0a040"))
    c.outline()
    save(c.image(), "sprites", "drill.png")
    # bomb 10x10
    c = Canvas(10, 10)
    c.shaded(5, 6, 3.6, 3.6, hx("3a3a4a"), hx("22222a"), hx("6a6a80"))
    c.set(6, 2, hx("c09060"))
    c.set(7, 1, hx("ffe060"))
    c.outline()
    save(c.image(), "sprites", "bomb.png")
    # flame 8x8 x3
    frames = []
    for k in range(3):
        c = Canvas(8, 8)
        h = 6 - k
        c.poly([(1, 7), (4, 7 - h - 1), (7, 7)], hx("e84a20"))
        c.poly([(2, 7), (4, 7 - h + 1), (6, 7)], hx("ffa030"))
        c.rect(3, 6, 2, 1, hx("fff0a0"))
        frames.append(c)
    save(sheet(frames), "sprites", "flame.png")
    # enemy bullet 7x7
    c = Canvas(7, 7)
    c.ellipse(3.5, 3.5, 3, 3, hx("ff5ad0"))
    c.ellipse(3, 3, 1.4, 1.4, hx("ffd0f8"))
    save(c.image(), "sprites", "ebullet.png")
    c = Canvas(8, 8)
    c.ellipse(4, 4, 3.6, 3.6, hx("ff6020"))
    c.ellipse(3.6, 3.6, 2, 2, hx("ffd040"))
    c.set(3, 3, (255, 255, 255, 255))
    save(c.image(), "sprites", "fireball.png")
    c = Canvas(7, 7)
    c.ellipse(3.5, 3.5, 3, 3, hx("b090e0"))
    c.ellipse(3, 3, 1.4, 1.4, hx("f0e0ff"))
    save(c.image(), "sprites", "dust.png")
    c = Canvas(7, 7)
    c.ellipse(3.5, 3.5, 3, 3, hx("60e0b0"))
    c.ellipse(3, 3, 1.4, 1.4, hx("d0fff0"))
    save(c.image(), "sprites", "spore.png")
    # rock 10x10 (magma boss orbiters)
    c = Canvas(10, 10)
    c.poly([(1, 4), (4, 1), (8, 2), (9, 6), (6, 9), (2, 8)], hx("5a4848"))
    c.line(3, 4, 6, 6, hx("ff7020"))
    c.outline()
    save(c.image(), "sprites", "rock.png")
    # explosion 32x32 x5
    frames = []
    for k in range(5):
        c = Canvas(32, 32)
        r = 5 + k * 3
        if k < 4:
            c.ellipse(16, 16, r, r, hx("e84a20") if k > 1 else hx("ffa030"))
            c.ellipse(16, 16, r * 0.65, r * 0.65, hx("ffa030") if k > 1 else hx("fff0a0"))
            if k < 2:
                c.ellipse(16, 16, r * 0.35, r * 0.35, (255, 255, 255, 255))
        else:
            rng = random.Random(3)
            for _ in range(14):
                a = rng.random() * math.tau
                d = rng.uniform(8, 15)
                c.ellipse(16 + math.cos(a) * d, 16 + math.sin(a) * d, 2, 2, hx("6a5a5a"))
        if 1 < k < 4:
            rng = random.Random(k)
            for _ in range(10):
                a = rng.random() * math.tau
                d = rng.uniform(r * 0.5, r)
                c.set(16 + math.cos(a) * d, 16 + math.sin(a) * d, None)
        frames.append(c)
    save(sheet(frames), "sprites", "explosion.png")


def gem(size, base):
    c = Canvas(size, size)
    m = size // 2
    pts = [(m, 0), (size - 1, m), (m, size - 1), (0, m)]
    c.poly([(p[0] + 0.5, p[1] + 0.5) for p in pts], base)
    c.ellipse(m, m, 1.5, 1.5, lighten(base, 0.4))
    c.set(m - 1, m - 1, (255, 255, 255, 255))
    c.outline(darken(base, 0.4))
    return c


def gen_pickups():
    save(gem(7, hx("40a0ff")).image(), "sprites", "gem_s.png")
    save(gem(9, hx("40e070")).image(), "sprites", "gem_m.png")
    save(gem(11, hx("ff4060")).image(), "sprites", "gem_l.png")
    # coin x4 spin
    frames = []
    for k, w in enumerate((3.4, 2.4, 1.2, 2.4)):
        c = Canvas(8, 8)
        c.ellipse(4, 4, w, 3.5, hx("f0c040"))
        if w > 2:
            c.ellipse(4, 4, w - 1.2, 2.3, hx("ffe080"))
            c.set(4, 3, hx("c08820"))
            c.set(4, 4, hx("c08820"))
        c.outline(hx("6a4a10"))
        frames.append(c)
    save(sheet(frames), "sprites", "coin.png")
    # nugget (ore drop) 6x6, tinted in game
    c = Canvas(7, 7)
    c.poly([(1, 3), (3, 1), (6, 2), (6, 5), (3, 6), (1, 5)], (230, 230, 230, 255))
    c.set(3, 2, (255, 255, 255, 255))
    c.set(4, 4, (180, 180, 180, 255))
    c.outline((40, 30, 40))
    save(c.image(), "sprites", "nugget.png")
    # heart 9x8
    c = Canvas(9, 8)
    c.ascii([
        ".RR..RR.",
        "RwRRRRRR",
        "RRRRRRRR",
        "RRRRRRRd",
        ".RRRRRd.",
        "..RRRd..",
        "...Rd...",
    ], {"R": hx("ff4060"), "w": (255, 255, 255, 255), "d": hx("b02040")}, 0, 0)
    c.outline()
    save(c.image(), "sprites", "heart.png")
    # magnet 9x9
    c = Canvas(9, 9)
    c.ascii([
        "RRR.BBB",
        "RRR.BBB",
        "RR...BB",
        "RR...BB",
        "RRR.BBB",
        ".RRRBB.",
        "..RBB..",
    ], {"R": hx("e03a3a"), "B": hx("3a6ae0")}, 1, 1)
    c.rect(1, 1, 3, 1, hx("e0e0e0"))
    c.rect(5, 1, 3, 1, hx("e0e0e0"))
    c.outline()
    save(c.image(), "sprites", "magnet.png")
    # dynamite crate 10x10
    c = Canvas(10, 10)
    c.rect(1, 3, 8, 6, hx("c03a2a"))
    c.rect(1, 3, 8, 1, hx("e86a50"))
    c.rect(3, 3, 1, 6, hx("8a2a1a"))
    c.rect(6, 3, 1, 6, hx("8a2a1a"))
    c.line(5, 2, 6, 0, hx("e0c080"))
    c.set(7, 0, hx("ffe060"))
    c.outline()
    save(c.image(), "sprites", "dynamite.png")
    # chest 14x12 x2
    frames = []
    for k in range(2):
        c = Canvas(14, 12)
        wood, wd, gold = hx("a8682c"), hx("6a3a18"), hx("f0c040")
        c.rect(1, 5, 12, 6, wood)
        c.rect(1, 10, 12, 1, wd)
        if k == 0:
            c.rect(1, 2, 12, 4, lighten(wood, 0.15))
            c.rect(2, 1, 10, 1, lighten(wood, 0.15))
        else:
            c.rect(2, 0, 10, 2, lighten(wood, 0.15))
            c.rect(2, 3, 10, 2, hx("fff0a0"))
        c.rect(1, 5, 12, 1, gold)
        c.rect(6, 4, 2, 3, gold)
        c.rect(1, 2 if k == 0 else 5, 1, 9 if k == 0 else 6, gold)
        c.rect(12, 2 if k == 0 else 5, 1, 9 if k == 0 else 6, gold)
        c.outline()
        frames.append(c)
    save(sheet(frames), "sprites", "chest.png")


# ---------------------------------------------------------------- tiles
TILE_DEFS = [
    # name, base, dark, light, kind
    ("dirt", "955a40", "6c3e2c", "b4765a", "dirt"),
    ("grass", "955a40", "6c3e2c", "b4765a", "grass"),
    ("stone", "77798c", "55566a", "9a9cb0", "stone"),
    ("copper", "77798c", "55566a", "9a9cb0", "ore:d27a3a:f5a868"),
    ("silver", "77798c", "55566a", "9a9cb0", "ore:c8d8e8:ffffff"),
    ("gold", "77798c", "55566a", "9a9cb0", "ore:f0c040:fff090"),
    ("crystal", "5a5470", "3e3a52", "7a7490", "ore:b060f0:f0c0ff"),
    ("bedrock", "2c2638", "1c1828", "3e3650", "bedrock"),
    ("planks", "a0703c", "6a4422", "c8925a", "planks"),
    ("moss", "3e5a56", "2a403e", "56766e", "moss"),
    ("glowshroom", "3a2a5a", "261a40", "4e3a76", "ore:50f0e0:d0fff8"),
    ("mud", "5a4048", "3e2a32", "765660", "dirt"),
    ("ash", "6e625e", "504644", "8c807a", "dirt"),
    ("basalt", "3c3c4a", "282834", "54546a", "stone"),
    ("obsidian", "241a30", "140e1e", "4a3468", "obsidian"),
    ("ember", "3c3c4a", "282834", "54546a", "ore:ff7a20:ffe060"),
    ("lava", "e84a14", "b02a0a", "ff9a30", "lava"),
    ("root", "955a40", "6c3e2c", "b4765a", "root"),  # atlas row 17: wood roots in soil
]


def tile_base(defn, variant):
    name, base, dark, light, kind = defn
    base, dark, light = hx(base), hx(dark), hx(light)
    rng = random.Random(hash((name, variant)) & 0xFFFF)
    rng = random.Random(sum(ord(ch) for ch in name) * 31 + variant)
    t = [[base] * 8 for _ in range(8)]
    if kind == "root":
        for _ in range(7):
            x, y = rng.randrange(8), rng.randrange(8)
            t[y][x] = dark if rng.random() < 0.6 else light
        # tangled root strands
        wood, wood_l = hx("7a4a26"), hx("c8925a")
        x = 1 + variant * 3
        for y in range(8):
            t[y][x % 8] = wood
            if y % 3 == 0:
                x += 1 if (y + variant) % 2 == 0 else -1
        for x2 in range(2, 7):
            t[4 + variant][x2] = wood
        t[4 + variant][3] = wood_l
        t[2][(x + 2) % 8] = wood_l
    elif kind in ("dirt", "grass"):
        for _ in range(9):
            x, y = rng.randrange(8), rng.randrange(8)
            t[y][x] = dark if rng.random() < 0.6 else light
        x, y = rng.randrange(1, 6), rng.randrange(1, 6)
        t[y][x] = light
        t[y][x + 1] = dark
        # soft strata band
        sy = 5 if variant == 0 else 2
        for x in range(8):
            if (x + variant) % 3 != 0:
                t[sy][x] = mix(base, dark, 0.55)
    elif kind == "stone" or kind.startswith("ore") or kind == "moss":
        for _ in range(6):
            x, y = rng.randrange(8), rng.randrange(8)
            t[y][x] = light
        if kind == "stone":
            # tiny crystal fleck
            fx, fy = rng.randrange(1, 7), rng.randrange(1, 7)
            t[fy][fx] = hx("a8e0f0")
        # crack lines
        x, y = rng.randrange(1, 7), rng.randrange(1, 7)
        for _ in range(3):
            t[y][x] = dark
            x = max(0, min(7, x + rng.choice((-1, 1))))
            y = max(0, min(7, y + rng.choice((0, 1))))
        if kind.startswith("ore"):
            _, oc, oh = kind.split(":")
            oc, oh = hx(oc), hx(oh)
            spots = [(1, 1), (4, 2), (2, 5), (5, 5)] if variant == 0 else [(2, 1), (5, 3), (1, 4), (4, 6)]
            for sx, sy in spots:
                t[sy][sx] = oc
                t[sy][min(7, sx + 1)] = oc
                t[min(7, sy + 1)][sx] = darken(oc, 0.7)
                if rng.random() < 0.6:
                    t[sy][sx] = oh
    elif kind == "bedrock":
        for y in range(8):
            for x in range(8):
                if (x + y * 3 + variant) % 5 == 0:
                    t[y][x] = light
                elif (x * 2 + y) % 7 == 0:
                    t[y][x] = dark
    elif kind == "planks":
        for y in range(8):
            for x in range(8):
                if y in (3, 7):
                    t[y][x] = dark
                elif y in (0, 4):
                    t[y][x] = light
        off = 2 if variant else 5
        t[1][off] = dark
        t[2][off] = dark
        t[5][(off + 3) % 8] = dark
        t[6][(off + 3) % 8] = dark
    elif kind == "obsidian":
        for _ in range(4):
            x, y = rng.randrange(7), rng.randrange(7)
            t[y][x] = light
            t[y + 1][x + 1] = mix(light, base, 0.5)
    elif kind == "lava":
        for y in range(8):
            for x in range(8):
                w = math.sin((x + variant * 3) * 0.9 + y * 0.6)
                if w > 0.55:
                    t[y][x] = light
                elif w < -0.6:
                    t[y][x] = dark
    return t, base, dark, light, kind


def gen_tiles():
    cols, rows = 32, len(TILE_DEFS)
    img = Image.new("RGBA", (cols * 8, rows * 8), (0, 0, 0, 0))
    for r, defn in enumerate(TILE_DEFS):
        for variant in range(2):
            t, base, dark, light, kind = tile_base(defn, variant)
            edge = darken(dark, 0.7)
            for mask in range(16):
                top, right, bottom, left = mask & 1, mask & 2, mask & 4, mask & 8
                tile = [row[:] for row in t]
                if kind == "lava":
                    if top:
                        for x in range(8):
                            tile[0][x] = hx("ffe070")
                            tile[1][x] = light
                else:
                    if kind in ("grass", "moss") and top:
                        g = (hx("44b896"), hx("2a7e6a"), hx("8ef0c4")) if kind == "grass" else (hx("5fa070"), hx("3e7a52"), hx("8ad0a0"))
                        rng = random.Random(mask * 7 + variant)
                        for x in range(8):
                            depth = 2 + (rng.random() < 0.5)
                            for y in range(depth):
                                tile[y][x] = g[0] if y > 0 else g[2]
                            tile[depth][x] = g[1]
                        if left:
                            for y in range(5):
                                tile[y][0] = g[1]
                        if right:
                            for y in range(5):
                                tile[y][7] = g[1]
                    for y in range(8):
                        for x in range(8):
                            if (top and y == 0) or (bottom and y == 7) or (left and x == 0) or (right and x == 7):
                                if kind in ("grass", "moss") and top and y == 0:
                                    tile[y][x] = darken(tile[1][x], 0.6)
                                else:
                                    tile[y][x] = edge
                            elif top and y == 1 and kind not in ("grass", "moss"):
                                tile[y][x] = lighten(tile[y][x], 0.18)
                    if top and left:
                        tile[0][0] = None
                    if top and right:
                        tile[0][7] = None
                    if bottom and left:
                        tile[7][0] = None
                    if bottom and right:
                        tile[7][7] = None
                cx = (mask + 16 * variant) * 8
                cy = r * 8
                for y in range(8):
                    for x in range(8):
                        if tile[y][x] is not None:
                            img.putpixel((cx + x, cy + y), tile[y][x])
    save(img, "tiles", "tiles.png")


WALL_DEFS = [
    ("dirt", "4a3022"), ("stone", "3c3c4c"), ("moss", "24363a"),
    ("mud", "38262e"), ("ash", "3e3634"), ("basalt", "222230"), ("planks", "5a3e22"),
]


def gen_walls():
    img = Image.new("RGBA", (16, len(WALL_DEFS) * 8), (0, 0, 0, 0))
    for r, (name, base) in enumerate(WALL_DEFS):
        b = hx(base)
        d, l = darken(b, 0.75), lighten(b, 0.1)
        for v in range(2):
            rng = random.Random(r * 13 + v)
            for y in range(8):
                for x in range(8):
                    c = b
                    if name == "planks":
                        c = d if y in (3, 7) else b
                    elif name in ("stone", "basalt"):
                        if y in (3, 7) or (x == (0 if y < 4 else 4)):
                            c = d
                    else:
                        if rng.random() < 0.22:
                            c = d if rng.random() < 0.6 else l
                    img.putpixel((v * 8 + x, r * 8 + y), c)
    save(img, "tiles", "walls.png")


def gen_cracks():
    frames = []
    rng = random.Random(42)
    segs = []
    x, y = 4, 4
    for i in range(16):
        segs.append((x, y))
        x = max(0, min(7, x + rng.choice((-1, 0, 1))))
        y = max(0, min(7, y + rng.choice((-1, 0, 1))))
    for k in range(4):
        c = Canvas(8, 8)
        for (sx, sy) in segs[: 4 + k * 4]:
            c.set(sx, sy, (10, 6, 14, 200))
        frames.append(c)
    save(sheet(frames), "tiles", "cracks.png")


def gen_decor():
    # 8x8 frames
    frames = []

    def f():
        c = Canvas(8, 8)
        frames.append(c)
        return c

    g, gd = hx("44b896"), hx("2a7e6a")
    c = f()  # 0 grass tuft
    for x, h in ((1, 3), (2, 5), (3, 2), (5, 4), (6, 2)):
        c.line(x, 7, x, 8 - h, g if h > 2 else gd)
    c = f()  # 1 grass tuft 2
    for x, h in ((0, 2), (2, 4), (4, 6), (5, 3), (7, 2)):
        c.line(x, 7, x, 8 - h, g if h > 3 else gd)
    c = f()  # 2 red flower
    c.line(3, 7, 3, 4, gd)
    c.ascii([".R.", "RYR", ".R."], {"R": hx("f04060"), "Y": hx("ffe060")}, 2, 1)
    c.set(4, 6, g)
    c = f()  # 3 yellow flower
    c.line(4, 7, 4, 3, gd)
    c.ascii([".Y.", "YwY", ".Y."], {"Y": hx("ffd040"), "w": (255, 255, 255, 255)}, 3, 0)
    c.set(3, 5, g)
    c = f()  # 4 pebble
    c.rect(2, 6, 4, 2, hx("8a8a9a"))
    c.rect(3, 5, 2, 1, hx("aaaabb"))
    c = f()  # 5 glow mushroom cyan
    c.rect(3, 4, 2, 4, hx("d0e8e0"))
    c.rect(1, 2, 6, 2, hx("50f0e0"))
    c.rect(2, 1, 4, 1, hx("a0fff4"))
    c = f()  # 6 glow mushroom pink
    c.rect(4, 5, 1, 3, hx("e0d0e0"))
    c.rect(2, 3, 5, 2, hx("f070c0"))
    c.rect(3, 2, 3, 1, hx("ffb0e8"))
    c = f()  # 7 hanging vine (attaches above)
    c.line(3, 0, 3, 6, hx("3a8a40"))
    c.line(5, 0, 5, 3, hx("5cb85c"))
    c.set(2, 4, hx("5cb85c"))
    c = f()  # 8 hanging glow vine
    c.line(4, 0, 4, 7, hx("3e7a52"))
    c.set(4, 7, hx("80fff0"))
    c.set(3, 3, hx("80fff0"))
    c = f()  # 9 ember flame
    c.poly([(2, 8), (4, 2), (6, 8)], hx("ff6020"))
    c.poly([(3, 8), (4, 5), (5, 8)], hx("ffd040"))
    c = f()  # 10 bone
    c.rect(1, 6, 6, 1, hx("e8e0d0"))
    c.rect(0, 5, 2, 1, hx("e8e0d0"))
    c.rect(6, 7, 2, 1, hx("e8e0d0"))
    c = f()  # 11 stalagmite
    c.poly([(1, 8), (4, 1), (7, 8)], hx("4a4a5e"))
    c.line(4, 2, 4, 7, hx("6a6a80"))
    c = f()  # 12 dead bush
    c.line(4, 7, 2, 3, hx("6a5040"))
    c.line(4, 7, 6, 2, hx("6a5040"))
    c.line(4, 7, 4, 4, hx("8a6a50"))
    save(sheet(frames), "tiles", "decor.png")


def gen_trees():
    # lantern tree 32x56: curved trunk, tiered teal canopy, glowing hanging fruit
    c = Canvas(32, 56)
    bark, bark_d = hx("6a4a3a"), hx("43301f")
    for y in range(20, 56):
        x = 15 + int(round(math.sin(y * 0.18) * 1.5))
        c.rect(x, y, 4, 1, bark)
        c.set(x, y, bark_d)
    c.line(17, 36, 23, 31, bark, 2)
    c.rect(11, 54, 10, 2, bark_d)
    leaf, leaf_d, leaf_l = hx("2f9a86"), hx("1e6a5e"), hx("6ad8b8")
    # flat, layered canopy (wide pads stacked off-centre)
    for (cx, cy, rx, ry) in ((16, 20, 15, 4), (12, 14, 11, 3.5), (20, 9, 9, 3), (15, 5, 6, 2.5), (25, 28, 6, 2.5)):
        c.ellipse(cx, cy, rx, ry, leaf_d)
        c.ellipse(cx, cy - 1, rx, ry - 0.8, leaf)
        for x in range(int(cx - rx) + 2, int(cx + rx) - 1):
            if c.get(x, int(cy - ry) + 1) == leaf:
                c.set(x, int(cy - ry) + 1, leaf_l)
    # lanterns hanging from the pads
    for (fx, top, length) in ((4, 22, 5), (27, 21, 3), (9, 16, 4), (22, 30, 4)):
        c.line(fx, top, fx, top + length, bark_d)
        c.ellipse(fx + 0.5, top + length + 2, 1.6, 2.0, hx("ffb040"))
        c.set(fx, top + length + 1, hx("fff0a0"))
    c.outline()
    save(c.image(), "sprites", "tree.png")
    # giant glow mushroom 32x40
    c = Canvas(32, 40)
    c.rect(13, 16, 6, 24, hx("c8c0d8"))
    c.rect(13, 16, 2, 24, hx("8a84a0"))
    c.shaded(16, 12, 15, 9, hx("3ab0c8"), hx("1e6a8a"), hx("70e8f0"), shine=False)
    for x in range(1, 31):
        for y in range(15, 22):
            if c.get(x, y) is not None and not (13 <= x < 19):
                c.set(x, y, None)
    for sx, sy in ((8, 8), (16, 5), (23, 9), (12, 12), (20, 13)):
        c.ellipse(sx, sy, 1.6, 1.6, hx("c0fff8"))
    c.outline()
    save(c.image(), "sprites", "giant_shroom.png")
    # obsidian spike 16x28
    c = Canvas(16, 28)
    c.poly([(2, 28), (8, 0), (14, 28)], hx("2a1e3a"))
    c.line(8, 2, 6, 27, hx("5a3a7a"))
    c.line(10, 14, 12, 27, hx("ff7020"))
    c.outline()
    save(c.image(), "sprites", "spike.png")


# ---------------------------------------------------------------- backgrounds
def ridge(w, h, base_y, amp, freq, seed, rough=0.0):
    rng = random.Random(seed)
    ph = [rng.random() * math.tau for _ in range(4)]
    ys = []
    for x in range(w):
        t = x / w * math.tau
        y = base_y
        y += math.sin(t * freq + ph[0]) * amp
        y += math.sin(t * freq * 2 + ph[1]) * amp * 0.45
        y += math.sin(t * freq * 5 + ph[2]) * amp * 0.15
        if rough:
            y += rng.uniform(-rough, rough)
        ys.append(int(y))
    return ys


def gen_backgrounds():
    W, H = 320, 180
    # sky gradients 4x180
    for name, top, bot in (("sky_1", "3a3a8a", "f0a890"), ("sky_2", "081018", "162a34"), ("sky_3", "120606", "3a1408")):
        img = Image.new("RGBA", (4, H))
        for y in range(H):
            t = y / (H - 1)
            # banding for a pixel look
            t = int(t * 10) / 10
            c = mix(hx(top), hx(bot), t)
            for x in range(4):
                img.putpixel((x, y), c)
        save(img, "bg", name + ".png")
    # stage 1 mountains
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ys = ridge(W, H, 92, 26, 2, 11)
    snow = hx("e8f0ff")
    for x in range(W):
        for y in range(ys[x], H):
            c = hx("7a6aa8") if y > ys[x] + 2 else hx("9a8ac8")
            if y < 76 and y < ys[x] + 5:
                c = snow
            img.putpixel((x, y), c)
    save(img, "bg", "far_1.png")
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ys = ridge(W, H, 128, 12, 3, 5)
    rng = random.Random(9)
    for x in range(W):
        for y in range(ys[x], H):
            img.putpixel((x, y), hx("2f6a6a") if y > ys[x] + 1 else hx("4a9a8a"))
    for _ in range(26):  # pine silhouettes
        tx = rng.randrange(W)
        th = rng.randrange(10, 22)
        by = ys[tx] + 3
        for k in range(th):
            half = int((k / th) * 4) + 1
            for dx in range(-half, half + 1):
                img.putpixel(((tx + dx) % W, max(0, by - th + k)), hx("234e52"))
    save(img, "bg", "near_1.png")
    # stage 2 caves (stalactites)
    for idx, (fc, nc, glow) in ((2, ("14242e", "0c1a22", "40d0c0")), (3, ("2a1210", "1c0a08", "ff6020"))):
        for layer, col, seed in (("far", fc, 21), ("near", nc, 33)):
            img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            top = ridge(W, H, 30 if layer == "far" else 18, 10, 4, seed, 1.5)
            bot = ridge(W, H, 150 if layer == "far" else 162, 10, 3, seed + 1, 1.5)
            rng = random.Random(seed)
            spikes = [(rng.randrange(W), rng.randrange(8, 40)) for _ in range(18)]
            for x in range(W):
                t = top[x]
                b = bot[x]
                for sx, sl in spikes:
                    d = abs(((x - sx + W // 2) % W) - W // 2)
                    if d < 5:
                        t = max(t, top[x] + sl - d * (sl // 5))
                        b = min(b, bot[x] - sl // 2 + d * (sl // 10 + 1))
                for y in range(0, t):
                    img.putpixel((x, y), hx(col))
                for y in range(b, H):
                    img.putpixel((x, y), hx(col))
            for _ in range(30 if layer == "near" else 12):
                gx, gy = rng.randrange(W), rng.randrange(H)
                if img.getpixel((gx, gy))[3] > 0:
                    img.putpixel((gx, gy), hx(glow))
            save(img, "bg", f"{layer}_{idx}.png")


def gen_clouds():
    c = Canvas(40, 14)
    for (x, y, r) in ((10, 8, 6), (19, 6, 7), (29, 8, 6), (20, 10, 6)):
        c.ellipse(x, y, r, r * 0.7, hx("ffffff"))
    for x in range(40):
        for y in range(10, 14):
            if c.get(x, y) is not None:
                c.set(x, y, hx("dce8f8"))
    save(c.image(), "bg", "cloud.png")


# ---------------------------------------------------------------- icons (16x16)
ICONS = {}


def icon(name):
    def deco(fn):
        ICONS[name] = fn
        return fn
    return deco


@icon("blaster")
def _(c):
    c.rect(3, 6, 10, 4, hx("8a93a6"))
    c.rect(3, 6, 10, 1, hx("c0c8d8"))
    c.rect(12, 7, 3, 2, hx("2fd5e0"))
    c.rect(6, 7, 4, 2, hx("2fd5e0"))
    c.rect(4, 10, 3, 4, hx("a4441c"))
    c.rect(1, 7, 2, 2, hx("5a6070"))


@icon("boomer_pick")
def _(c):
    c.line(3, 13, 11, 5, hx("8a5a30"), 2)
    c.poly([(5, 2), (10, 3), (13, 6), (14, 11), (11, 8), (8, 5), (5, 4)], hx("b8c0d0"))
    c.set(6, 2, (255, 255, 255, 255))


@icon("orbit_drills")
def _(c):
    c.ellipse(8, 8, 2.5, 2.5, hx("2fd5e0"))
    for a in (0, 2.1, 4.2):
        x, y = 8 + math.cos(a) * 5.5, 8 + math.sin(a) * 5.5
        c.ellipse(x, y, 2, 2, hx("c0c8d8"))
        c.set(int(x), int(y), hx("808898"))


@icon("tumble_bombs")
def _(c):
    c.shaded(7, 9, 5, 5, hx("3a3a4a"), hx("22222a"), hx("6a6a80"))
    c.line(10, 5, 12, 2, hx("c09060"))
    c.ellipse(13, 2, 1.5, 1.5, hx("ffe060"))


@icon("storm_rod")
def _(c):
    c.line(4, 14, 7, 7, hx("8a5a30"), 2)
    c.ellipse(8, 6, 2.5, 2.5, hx("4060ff"))
    c.poly([(11, 1), (14, 1), (11, 6), (14, 6), (8, 14), (10, 8), (8, 8)], hx("ffe040"))


@icon("prism_laser")
def _(c):
    c.poly([(2, 13), (7, 3), (12, 13)], hx("a0d8ff"))
    c.poly([(5, 12), (7, 7), (9, 12)], hx("e0f4ff"))
    c.line(9, 9, 15, 6, hx("ff3060"), 1)
    c.line(9, 10, 15, 8, hx("ffd040"), 1)


@icon("ember_trail")
def _(c):
    c.poly([(2, 14), (5, 4), (8, 9), (10, 2), (14, 14)], hx("e84a20"))
    c.poly([(4, 14), (6, 8), (8, 11), (10, 7), (12, 14)], hx("ffa030"))
    c.poly([(6, 14), (8, 11), (10, 14)], hx("fff0a0"))


@icon("pulse_core")
def _(c):
    c.ellipse(8, 8, 7, 7, hx("1a6a8a"))
    c.ellipse(8, 8, 5.5, 5.5, None)
    for y in range(16):
        for x in range(16):
            d = math.hypot(x + 0.5 - 8, y + 0.5 - 8)
            if 6 <= d <= 7.2:
                c.set(x, y, hx("2fd5e0"))
            elif 3.6 <= d <= 4.6:
                c.set(x, y, hx("80f0ff"))
    c.ellipse(8, 8, 2, 2, (255, 255, 255, 255))


@icon("iron_heart")
def _(c):
    c.ascii([
        ".RRR..RRR.",
        "RwRRRRRRRR",
        "RRRRRRRRRR",
        "RRRRRRRRRd",
        ".RRRRRRRd.",
        "..RRRRRd..",
        "...RRRd...",
        "....Rd....",
    ], {"R": hx("c0c8d8"), "w": (255, 255, 255, 255), "d": hx("6a7080")}, 3, 4)
    c.rect(7, 6, 2, 4, hx("ff4060"))
    c.rect(6, 7, 4, 2, hx("ff4060"))


@icon("spring_boots")
def _(c):
    c.rect(4, 2, 5, 7, hx("5a3a28"))
    c.rect(4, 7, 9, 3, hx("7a5038"))
    c.rect(4, 2, 5, 1, hx("8a6048"))
    for k in range(3):
        c.line(5, 11 + k, 11, 11 + k, hx("c0c8d8") if k % 2 == 0 else hx("808898"))
    c.rect(4, 14, 9, 1, hx("5a6070"))


@icon("fuel_cell")
def _(c):
    c.rect(4, 3, 8, 11, hx("3ab060"))
    c.rect(4, 3, 2, 11, hx("2a8048"))
    c.rect(6, 1, 4, 2, hx("8a93a6"))
    c.poly([(9, 5), (6, 9), (8, 9), (7, 12), (10, 8), (8, 8)], hx("ffe040"))


@icon("power_core")
def _(c):
    c.poly([(8, 1), (14, 8), (8, 15), (2, 8)], hx("e02a4a"))
    c.poly([(8, 4), (11, 8), (8, 12), (5, 8)], hx("ff7090"))
    c.set(7, 6, (255, 255, 255, 255))


@icon("magnet_coil")
def _(c):
    c.ascii([
        "RRR..BBB",
        "RRR..BBB",
        "RR....BB",
        "RR....BB",
        "RR....BB",
        "RRR..BBB",
        ".RRRBBB.",
        "..RRBB..",
    ], {"R": hx("e03a3a"), "B": hx("3a6ae0")}, 4, 4)
    c.rect(4, 3, 3, 2, hx("e0e0e0"))
    c.rect(9, 3, 3, 2, hx("e0e0e0"))


@icon("overclock_chip")
def _(c):
    c.rect(3, 3, 10, 10, hx("2a7a4a"))
    c.rect(5, 5, 6, 6, hx("1a3a2a"))
    for k in range(4):
        c.set(4 + k * 2 + 1, 1, hx("e0c060"))
        c.set(4 + k * 2 + 1, 2, hx("e0c060"))
        c.set(4 + k * 2 + 1, 13, hx("e0c060"))
        c.set(4 + k * 2 + 1, 14, hx("e0c060"))
    c.line(8, 8, 8, 6, hx("ffe040"))
    c.line(8, 8, 10, 8, hx("ffe040"))


@icon("wide_lens")
def _(c):
    c.ellipse(6.5, 6.5, 5, 5, hx("8a93a6"))
    c.ellipse(6.5, 6.5, 3.6, 3.6, hx("a0e0ff"))
    c.set(5, 4, (255, 255, 255, 255))
    c.line(10, 10, 14, 14, hx("8a5a30"), 2)


@icon("plated_armor")
def _(c):
    c.poly([(3, 3), (6, 2), (8, 4), (10, 2), (13, 3), (13, 9), (8, 14), (3, 9)], hx("a0a8c0"))
    c.line(8, 4, 8, 13, hx("6a7080"))
    c.rect(4, 4, 2, 2, hx("e0e8ff"))


@icon("lucky_clover")
def _(c):
    g = hx("40c050")
    for (x, y) in ((5.5, 5.5), (10.5, 5.5), (5.5, 10), (10.5, 10)):
        c.ellipse(x, y, 3, 3, g)
    c.ellipse(8, 8, 1.5, 1.5, hx("80f080"))
    c.line(8, 10, 11, 15, hx("2a8a30"))


@icon("scholar_lens")
def _(c):
    c.rect(2, 4, 12, 9, hx("f0e8d0"))
    c.rect(7, 4, 2, 9, hx("a08060"))
    c.rect(2, 12, 12, 1, hx("8a5a30"))
    for y in (6, 8, 10):
        c.line(3, y, 5, y, hx("8090a0"))
        c.line(10, y, 12, y, hx("8090a0"))
    c.ellipse(11, 4, 2.5, 2.5, hx("40a0ff"))


@icon("duplicator")
def _(c):
    c.rect(2, 2, 8, 8, hx("8060e0"))
    c.rect(6, 6, 8, 8, hx("b090ff"))
    c.rect(8, 8, 4, 4, hx("e0d0ff"))


@icon("regen_moss")
def _(c):
    c.poly([(3, 13), (5, 5), (12, 2), (11, 9)], hx("40b050"))
    c.line(3, 13, 10, 5, hx("2a7a34"))
    c.rect(10, 9, 2, 6, hx("ff5070"))
    c.rect(8, 11, 6, 2, hx("ff5070"))


# skill-only icons
@icon("core")
def _(c):
    c.poly([(8, 1), (10, 6), (15, 6), (11, 9), (13, 14), (8, 11), (3, 14), (5, 9), (1, 6), (6, 6)], hx("ffd040"))
    c.ellipse(8, 8, 2, 2, hx("fff0a0"))


@icon("might")
def _(c):
    c.line(3, 13, 12, 4, hx("d0d8e8"), 2)
    c.line(12, 3, 13, 3, (255, 255, 255, 255))
    c.line(2, 10, 6, 14, hx("e0b040"), 1)
    c.line(2, 14, 4, 12, hx("8a5a30"), 2)


@icon("haste")
def _(c):
    c.rect(4, 1, 8, 2, hx("8a5a30"))
    c.rect(4, 13, 8, 2, hx("8a5a30"))
    c.poly([(5, 3), (11, 3), (8, 8)], hx("c0e8ff"))
    c.poly([(8, 8), (11, 13), (5, 13)], hx("c0e8ff"))
    c.poly([(6, 4), (10, 4), (8, 7)], hx("ffd060"))
    c.poly([(8, 10), (10, 13), (6, 13)], hx("ffd060"))


@icon("area")
def _(c):
    for a in range(8):
        ang = a * math.tau / 8
        c.line(8, 8, 8 + math.cos(ang) * 7, 8 + math.sin(ang) * 7, hx("ffa030"))
    c.ellipse(8, 8, 3, 3, hx("fff0a0"))


@icon("crit")
def _(c):
    for y in range(16):
        for x in range(16):
            d = math.hypot(x + 0.5 - 8, y + 0.5 - 8)
            if 5.5 <= d <= 6.8 or d <= 1.6:
                c.set(x, y, hx("ff4060"))
    c.line(8, 0, 8, 4, hx("f0f0f0"))
    c.line(8, 12, 8, 15, hx("f0f0f0"))
    c.line(0, 8, 4, 8, hx("f0f0f0"))
    c.line(12, 8, 15, 8, hx("f0f0f0"))


@icon("multishot")
def _(c):
    for dy in (-4, 0, 4):
        c.line(2, 8 + dy, 11, 8 + dy, hx("c0c8d8"))
        c.poly([(11, 6 + dy), (14, 8 + dy), (11, 10 + dy)], hx("2fd5e0"))


@icon("vitality")
def _(c):
    c.ascii([
        ".RRR..RRR.",
        "RwRRRRRRRR",
        "RRRRRRRRRR",
        "RRRRRRRRRd",
        ".RRRRRRRd.",
        "..RRRRRd..",
        "...RRRd...",
        "....Rd....",
    ], {"R": hx("ff4060"), "w": (255, 255, 255, 255), "d": hx("b02040")}, 3, 4)


@icon("armor")
def _(c):
    c.poly([(3, 2), (13, 2), (13, 8), (8, 14), (3, 8)], hx("4a7ae0"))
    c.poly([(5, 4), (11, 4), (11, 8), (8, 11), (5, 8)], hx("8ab0ff"))
    c.line(8, 4, 8, 11, hx("e0e8ff"))


@icon("regen")
def _(c):
    c.rect(6, 2, 4, 12, hx("40d060"))
    c.rect(2, 6, 12, 4, hx("40d060"))
    c.rect(7, 3, 1, 4, hx("a0ffb0"))


@icon("second_wind")
def _(c):
    for side in (-1, 1):
        for k in range(4):
            c.line(8 + side * 1, 9 - k, 8 + side * (7 - k), 4 - k + k * 2, hx("f0f0ff") if k % 2 == 0 else hx("c0d0f0"))
    c.ellipse(8, 10, 2, 3, hx("ffd040"))


@icon("fuel_tank")
def _(c):
    c.rect(3, 3, 10, 11, hx("8a93a6"))
    c.rect(3, 3, 3, 11, hx("5a6070"))
    c.rect(5, 1, 6, 2, hx("c0c8d8"))
    c.rect(6, 6, 4, 6, hx("3ab060"))
    c.rect(6, 9, 4, 3, hx("60e090"))


@icon("thrusters")
def _(c):
    c.rect(5, 1, 6, 7, hx("8a93a6"))
    c.rect(4, 7, 8, 2, hx("3a3a46"))
    c.poly([(5, 9), (8, 15), (11, 9)], hx("ffa030"))
    c.poly([(6, 9), (8, 13), (10, 9)], hx("fff0a0"))


@icon("recharge")
def _(c):
    c.rect(3, 4, 10, 9, hx("3a3a46"))
    c.rect(13, 7, 2, 3, hx("3a3a46"))
    c.rect(4, 5, 6, 7, hx("40d060"))
    c.poly([(9, 3), (6, 9), (8, 9), (7, 14), (11, 7), (9, 7)], hx("ffe040"))


@icon("dash")
def _(c):
    c.poly([(7, 3), (14, 8), (7, 13)], hx("2fd5e0"))
    for k, y in enumerate((5, 8, 11)):
        c.line(1 + k, y, 6, y, hx("c0f0ff"))


@icon("dash_cd")
def _(c):
    c.ellipse(8, 8, 6.5, 6.5, hx("e0e8f0"))
    c.ellipse(8, 8, 5, 5, hx("2a3a5a"))
    c.line(8, 8, 8, 4, hx("2fd5e0"))
    c.line(8, 8, 11, 8, hx("2fd5e0"))


@icon("afterburn")
def _(c):
    c.poly([(1, 12), (6, 4), (8, 8), (14, 2), (12, 14)], hx("e84a20"))
    c.poly([(5, 13), (8, 9), (10, 11), (12, 7), (11, 14)], hx("ffd040"))
    c.poly([(9, 1), (15, 1), (15, 7)], hx("2fd5e0"))


@icon("dig_speed")
def _(c):
    c.line(3, 13, 11, 5, hx("8a5a30"), 2)
    c.poly([(5, 2), (10, 3), (13, 6), (14, 11), (11, 8), (8, 5), (5, 4)], hx("ffd040"))
    c.set(2, 3, (255, 255, 255, 255))
    c.set(1, 6, hx("fff0a0"))
    c.set(4, 1, hx("fff0a0"))


@icon("ore_yield")
def _(c):
    c.poly([(2, 10), (5, 4), (11, 3), (14, 8), (11, 14), (4, 13)], hx("77798c"))
    c.ellipse(6, 8, 2, 2, hx("f0c040"))
    c.ellipse(10, 6, 1.5, 1.5, hx("fff090"))
    c.ellipse(10, 11, 1.6, 1.6, hx("d27a3a"))


@icon("reach")
def _(c):
    c.line(2, 14, 12, 4, hx("e0e8f0"), 2)
    c.poly([(9, 2), (14, 2), (14, 7)], hx("e0e8f0"))
    c.rect(2, 12, 3, 3, hx("f0b890"))


@icon("gold_rush")
def _(c):
    for k in range(4):
        c.rect(3, 12 - k * 3, 8, 2, hx("f0c040"))
        c.rect(3, 12 - k * 3, 8, 1, hx("ffe080"))
    c.ellipse(12, 5, 3, 3, hx("f0c040"))
    c.ellipse(12, 5, 1.6, 1.6, hx("ffe080"))


@icon("scholar")
def _(c):
    c.rect(3, 2, 10, 12, hx("4060c0"))
    c.rect(3, 2, 2, 12, hx("2a3a80"))
    c.rect(6, 5, 5, 3, hx("f0e8d0"))
    c.rect(12, 3, 1, 10, hx("f0e8d0"))


@icon("reroll")
def _(c):
    c.rect(2, 2, 12, 12, hx("f0f0f0"))
    c.rect(2, 12, 12, 2, hx("b8b8c8"))
    for (x, y) in ((4, 4), (10, 4), (7, 7), (4, 10), (10, 10)):
        c.rect(x, y, 2, 2, hx("2a2a3a"))


@icon("extra_choice")
def _(c):
    for k, col in enumerate(("a04040", "4060c0", "40a060", "e0b040")):
        x = 2 + k * 3
        c.rect(x, 3 + (k % 2), 5, 9, hx(col))
        c.rect(x, 3 + (k % 2), 5, 1, lighten(hx(col), 0.4))


@icon("veteran")
def _(c):
    c.poly([(4, 1), (7, 1), (8, 6), (5, 6)], hx("c03030"))
    c.poly([(9, 1), (12, 1), (11, 6), (8, 6)], hx("3050c0"))
    c.ellipse(8, 10, 4.5, 4.5, hx("f0c040"))
    c.ellipse(8, 10, 2.5, 2.5, hx("ffe080"))
    c.set(8, 10, hx("c08820"))


@icon("lock")
def _(c):
    c.rect(4, 7, 8, 7, hx("c0a040"))
    c.rect(4, 7, 8, 1, hx("f0d060"))
    c.rect(5, 3, 1, 4, hx("a0a8b8"))
    c.rect(10, 3, 1, 4, hx("a0a8b8"))
    c.rect(6, 2, 4, 1, hx("a0a8b8"))
    c.rect(7, 9, 2, 3, hx("3a2a10"))


@icon("gold")
def _(c):
    c.ellipse(8, 8, 6, 6, hx("f0c040"))
    c.ellipse(8, 8, 4.4, 4.4, hx("ffe080"))
    c.rect(7, 5, 2, 6, hx("c08820"))


@icon("skull")
def _(c):
    c.ellipse(8, 7, 5.5, 5, hx("e8e0d0"))
    c.rect(5, 11, 6, 3, hx("e8e0d0"))
    c.rect(5, 6, 2, 3, OUT)
    c.rect(9, 6, 2, 3, OUT)
    c.set(8, 10, OUT)
    c.set(6, 13, OUT)
    c.set(9, 13, OUT)


@icon("clock")
def _(c):
    c.ellipse(8, 8, 6.5, 6.5, hx("e0e8f0"))
    c.ellipse(8, 8, 5, 5, hx("fff8e8"))
    c.line(8, 8, 8, 4, OUT)
    c.line(8, 8, 11, 9, OUT)


@icon("block")
def _(c):
    c.rect(2, 2, 12, 12, hx("a0703c"))
    c.rect(2, 2, 12, 1, hx("c8925a"))
    c.rect(2, 7, 12, 1, hx("6a4422"))
    c.rect(7, 2, 1, 5, hx("6a4422"))
    c.rect(4, 8, 1, 6, hx("6a4422"))


@icon("stage_1")
def _(c):
    c.rect(1, 1, 14, 9, hx("6ab0f0"))
    c.ellipse(11, 4, 2, 2, hx("fff080"))
    c.poly([(1, 10), (5, 5), (9, 10)], hx("7a9ad0"))
    c.rect(1, 10, 14, 2, hx("5cb85c"))
    c.rect(1, 12, 14, 3, hx("8b5a3c"))


@icon("stage_2")
def _(c):
    c.rect(1, 1, 14, 14, hx("14242e"))
    c.rect(4, 8, 2, 6, hx("c8c0d8"))
    c.ellipse(5, 7, 4, 2.5, hx("3ab0c8"))
    c.rect(10, 10, 1, 4, hx("e0d0e0"))
    c.ellipse(10.5, 9.5, 2.5, 1.6, hx("f070c0"))
    c.rect(1, 14, 14, 1, hx("3e5a56"))


@icon("stage_3")
def _(c):
    c.rect(1, 1, 14, 14, hx("2a1210"))
    c.rect(1, 11, 14, 4, hx("e84a14"))
    c.rect(1, 11, 14, 1, hx("ffe070"))
    c.poly([(3, 11), (6, 3), (9, 11)], hx("3c3c4a"))
    c.poly([(9, 11), (11, 6), (14, 11)], hx("241a30"))


# gear (equipment dropped by stage bosses)
@icon("gear_ring")
def _(c):
    for y in range(16):
        for x in range(16):
            d = math.hypot(x + 0.5 - 8, y + 0.5 - 9.5)
            if 3.0 <= d <= 5.2:
                c.set(x, y, hx("f0c040") if x + y < 17 else hx("b8862b"))
    c.poly([(8, 1), (11, 4), (8, 7), (5, 4)], hx("e02a4a"))
    c.set(7, 3, (255, 255, 255, 255))


@icon("gear_amulet")
def _(c):
    c.line(2, 1, 7, 9, hx("c0c8d8"))
    c.line(13, 1, 8, 9, hx("c0c8d8"))
    c.poly([(8, 7), (12, 11), (8, 15), (4, 11)], hx("2fd5e0"))
    c.poly([(8, 9), (10, 11), (8, 13), (6, 11)], hx("a0f8ff"))


@icon("gear_belt")
def _(c):
    c.rect(1, 6, 14, 5, hx("7a5030"))
    c.rect(1, 6, 14, 1, hx("a07048"))
    c.rect(1, 10, 14, 1, hx("54361e"))
    c.rect(6, 5, 5, 7, hx("f0c040"))
    c.rect(7, 7, 3, 3, hx("54361e"))


@icon("gear_helmet")
def _(c):
    c.shaded(8, 9, 6.5, 6, hx("a0a8c0"), hx("6a7080"), hx("e0e8ff"), shine=False)
    for x in range(16):
        for y in range(11, 16):
            c.set(x, y, None)
    c.rect(2, 10, 12, 2, hx("6a7080"))
    c.rect(5, 7, 6, 2, hx("1a1a2a"))
    c.rect(7, 1, 2, 3, hx("e04030"))


@icon("gear_chest")
def _(c):
    c.poly([(3, 2), (6, 2), (8, 4), (10, 2), (13, 2), (14, 6), (12, 7), (12, 14), (4, 14), (4, 7), (2, 6)], hx("8a93a6"))
    c.line(8, 5, 8, 13, hx("5a6070"))
    c.rect(5, 8, 2, 2, hx("c0c8d8"))
    c.rect(9, 8, 2, 2, hx("c0c8d8"))
    c.rect(4, 12, 8, 1, hx("f0c040"))


@icon("gear_boots")
def _(c):
    c.rect(4, 1, 6, 9, hx("6a4a8a"))
    c.rect(4, 8, 10, 5, hx("8a6aa8"))
    c.rect(4, 1, 6, 1, hx("b090d0"))
    c.rect(3, 13, 12, 2, hx("3a2a4a"))
    c.rect(4, 4, 6, 1, hx("f0c040"))


@icon("gear_gloves")
def _(c):
    c.rect(4, 8, 8, 7, hx("a07048"))
    c.rect(4, 13, 8, 2, hx("7a5030"))
    for k in range(4):
        c.rect(4 + k * 2, 2 + (k % 2), 2, 7, hx("c08a58"))
    c.rect(12, 6, 2, 4, hx("c08a58"))
    c.rect(4, 11, 8, 1, hx("f0c040"))


@icon("gear_shoulders")
def _(c):
    for cx in (4.5, 11.5):
        c.shaded(cx, 8, 4, 4, hx("c03a2a"), hx("801a10"), hx("f07050"), shine=False)
    for x in range(16):
        for y in range(9, 16):
            c.set(x, y, None)
    c.rect(1, 8, 14, 2, hx("f0c040"))
    c.rect(6, 9, 4, 5, hx("8a93a6"))


@icon("gear_offhand")
def _(c):
    c.shaded(8, 8, 6.5, 6.5, hx("3a6ae0"), hx("1a3a90"), hx("8ab0ff"), shine=False)
    c.ellipse(8, 8, 4.4, 4.4, hx("e0e8ff"))
    c.poly([(8, 4), (11, 8), (8, 12), (5, 8)], hx("f0c040"))


@icon("endless")
def _(c):
    for y in range(16):
        for x in range(16):
            for cx in (4.5, 11.5):
                d = math.hypot(x + 0.5 - cx, y + 0.5 - 8)
                if 2.0 <= d <= 3.6:
                    c.set(x, y, hx("b464ff"))
    c.line(6, 6, 10, 10, hx("e0c0ff"))
    c.line(6, 10, 10, 6, hx("e0c0ff"))


@icon("speed")
def _(c):
    c.poly([(1, 3), (8, 8), (1, 13)], hx("2fd5e0"))
    c.poly([(8, 3), (15, 8), (8, 13)], hx("2fd5e0"))


@icon("scrap")
def _(c):
    c.poly([(2, 10), (6, 4), (10, 6), (8, 12)], hx("8a93a6"))
    c.poly([(8, 9), (13, 5), (14, 11), (10, 14)], hx("c0c8d8"))
    c.set(5, 7, hx("e0e8ff"))
    c.rect(3, 12, 3, 2, hx("f0a040"))


## each gear type has 4 base items; variant 0 keeps the original colors, the others are tinted
GEAR_TINTS = [None, hx("d83a3a"), hx("3ac070"), hx("9a5af0")]


def gen_icons():
    for name, fn in ICONS.items():
        c = Canvas(16, 16)
        fn(c)
        c.outline()
        save(c.image(), "icons", name + ".png")
        if name.startswith("gear_"):
            for v, tint in enumerate(GEAR_TINTS):
                t = Canvas(16, 16)
                for y in range(16):
                    for x in range(16):
                        p = c.get(x, y)
                        if p is not None and tint is not None and p[:3] != OUT:
                            lum = (p[0] * 0.3 + p[1] * 0.59 + p[2] * 0.11) / 255.0
                            shade = mix((0, 0, 0, 255), tint, min(1.0, lum * 1.5))
                            p = mix(p, shade, 0.65)
                        t.set(x, y, p)
                save(t.image(), "icons", f"{name}_{v}.png")


def gen_cursor():
    # 2x scale cursor (OS cursor is not scaled by the viewport)
    c = Canvas(15, 15)
    w, d = (255, 255, 255, 255), OUT
    for k in range(4):
        c.set(7, k, w)
        c.set(7, 14 - k, w)
        c.set(k, 7, w)
        c.set(14 - k, 7, w)
    c.set(7, 7, hx("ffd040"))
    c.outline(d)
    img = c.image().resize((30, 30), Image.NEAREST)
    save(img, "ui", "cursor.png")


def gen_app_icon():
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, hx("1b1f3a"))
    c.rect(0, 22, 32, 10, hx("8b5a3c"))
    c.rect(0, 22, 32, 2, hx("5cb85c"))
    p = hero(PLAYER_PAL, ((-1, 2), (1, 3)), flame=4, scarf=FLY_A)
    for y in range(24):
        for x in range(16):
            px = p.get(x, y)
            if px:
                c.set(x + 8, y + 1, px)
    img = c.image().resize((128, 128), Image.NEAREST)
    img.save(os.path.join(ROOT, "icon.png"))


# ---------------------------------------------------------------- bitmap font (BMFont text format)
GLYPHS = {
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
    "C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
    "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
    "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
    "G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"],
    "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "I": ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"],
    "J": ["..###", "...#.", "...#.", "...#.", "#..#.", "#..#.", ".##.."],
    "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
    "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
    "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
    "N": ["#...#", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#"],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
    "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
    "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
    "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."],
    "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
    "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
    "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
    "1": [".#.", "##.", ".#.", ".#.", ".#.", ".#.", "###"],
    "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
    "3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
    "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
    "6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
    "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
    "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
    "9": [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
    ".": [".", ".", ".", ".", ".", ".", "#"],
    ",": [".", ".", ".", ".", ".", "#", "#"],
    ":": [".", ".", "#", ".", ".", "#", "."],
    ";": [".", ".", "#", ".", ".", "#", "#"],
    "!": ["#", "#", "#", "#", "#", ".", "#"],
    "?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
    "'": ["#", "#", ".", ".", ".", ".", "."],
    '"': ["#.#", "#.#", "...", "...", "...", "...", "..."],
    "-": ["....", "....", "....", "####", "....", "....", "...."],
    "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
    "=": ["....", "....", "####", "....", "####", "....", "...."],
    "_": [".....", ".....", ".....", ".....", ".....", ".....", "#####"],
    "/": ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."],
    "%": ["##..#", "##..#", "...#.", "..#..", ".#...", "#..##", "#..##"],
    "(": [".#", "#.", "#.", "#.", "#.", "#.", ".#"],
    ")": ["#.", ".#", ".#", ".#", ".#", ".#", "#."],
    "[": ["##", "#.", "#.", "#.", "#.", "#.", "##"],
    "]": ["##", ".#", ".#", ".#", ".#", ".#", "##"],
    "<": ["...#", "..#.", ".#..", "#...", ".#..", "..#.", "...#"],
    ">": ["#...", ".#..", "..#.", "...#", "..#.", ".#..", "#..."],
    "*": [".....", "#.#.#", ".###.", "#####", ".###.", "#.#.#", "....."],
    "#": [".#.#.", "#####", ".#.#.", ".#.#.", ".#.#.", "#####", ".#.#."],
    "&": [".##..", "#..#.", "#.#..", ".#...", "#.#.#", "#..#.", ".##.#"],
    "$": ["..#..", ".####", "#.#..", ".###.", "..#.#", "####.", "..#.."],
    "x": [".....", ".....", "#...#", ".#.#.", "..#..", ".#.#.", "#...#"],
}


def gen_font():
    cell_w, cell_h = 6, 9
    per_row = 16
    chars = list(GLYPHS.keys())
    rows_n = (len(chars) + per_row - 1) // per_row
    W = 128
    H = 64
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    entries = []
    for i, ch in enumerate(chars):
        g = GLYPHS[ch]
        gw = len(g[0])
        x0 = (i % per_row) * (cell_w + 2)
        y0 = (i // per_row) * (cell_h + 1)
        for y, row in enumerate(g):
            for x, p in enumerate(row):
                if p == "#":
                    img.putpixel((x0 + x, y0 + y), (255, 255, 255, 255))
        entries.append((ch, x0, y0, gw, 7))
    os.makedirs(os.path.join(A, "fonts"), exist_ok=True)
    img.save(os.path.join(A, "fonts", "pixel_0.png"))
    lines = [
        'info face="JetdelvePixel" size=8 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=0 padding=0,0,0,0 spacing=1,1 outline=0',
        f"common lineHeight=10 base=8 scaleW={W} scaleH={H} pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0",
        'page id=0 file="pixel_0.png"',
    ]
    out = []
    for ch, x0, y0, gw, gh in entries:
        codes = [ord(ch)]
        if "A" <= ch <= "Z":
            codes.append(ord(ch.lower()))
        if ch == "x":
            codes = [ord("x")]
        for code in codes:
            if code == ord("x") and ch == "X":
                continue
            out.append(f"char id={code} x={x0} y={y0} width={gw} height={gh} xoffset=0 yoffset=1 xadvance={gw + 1} page=0 chnl=15")
    # lowercase x uses the X glyph too (the special 'x' glyph is a multiply sign we keep as unicode 215)
    out = [o for o in out if not o.startswith("char id=120 ")]
    xi = chars.index("X")
    x0, y0 = (xi % per_row) * (cell_w + 2), (xi // per_row) * (cell_h + 1)
    out.append(f"char id=120 x={x0} y={y0} width=5 height=7 xoffset=0 yoffset=1 xadvance=6 page=0 chnl=15")
    mi = chars.index("x")
    x0, y0 = (mi % per_row) * (cell_w + 2), (mi // per_row) * (cell_h + 1)
    out.append(f"char id=215 x={x0} y={y0} width=5 height=7 xoffset=0 yoffset=1 xadvance=6 page=0 chnl=15")
    out.append("char id=32 x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=4 page=0 chnl=15")
    lines.append(f"chars count={len(out)}")
    lines += out
    with open(os.path.join(A, "fonts", "pixel.fnt"), "w", newline="\n") as fh:
        fh.write("\n".join(lines) + "\n")


def main():
    import art_original
    extras = art_original.install(globals())
    gen_player()
    gen_ghoul()
    gen_slimes()
    gen_bat()
    gen_eye()
    gen_spitter()
    gen_burrower()
    gen_sporeling()
    gen_shroom()
    gen_imp()
    gen_moth()
    gen_mycelord()
    gen_magma_heart()
    gen_projectiles()
    gen_pickups()
    gen_tiles()
    gen_walls()
    gen_cracks()
    gen_decor()
    gen_trees()
    gen_backgrounds()
    gen_clouds()
    gen_icons()
    gen_cursor()
    gen_app_icon()
    gen_font()
    for fn in extras:
        fn()
    print("art done:", len(ICONS), "icons")


if __name__ == "__main__":
    main()
