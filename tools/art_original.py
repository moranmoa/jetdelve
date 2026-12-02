"""Jetdelve's own creature designs and world identity pieces (imported by gen_art.py).

Replaces the genre-stock creatures (slime, bat, eyeball, fire imp) with original ones:
Mossback, Glider Ray, Lantern Jelly, Ember Wisp and Cinder Mite. Also draws the ringed
planet in the sky and the title logo.
"""
import math

from PIL import Image


def install(g):
    """g = the gen_art module namespace (Canvas, hx, save, sheet, OUT, ...)."""
    Canvas, hx, save, sheet, OUT = g["Canvas"], g["hx"], g["save"], g["sheet"], g["OUT"]
    darken, lighten, mix = g["darken"], g["lighten"], g["mix"]

    # ------------------------------------------------------------ Mossback / Cinder Mite
    def mossback(pose, shell, cap, cap_hi, sprout, eye_col, glow=None):
        c = Canvas(16, 16)
        w, h, feet_y, lift = {"idle": (13, 8, 15, 0), "jump": (11, 9, 15, 2), "land": (15, 6, 15, 0)}[pose]
        cy = 14 - h / 2 - lift
        # little feet
        fx = [5, 9] if pose != "land" else [4, 10]
        for x in fx:
            c.rect(x, feet_y - (1 if pose == "jump" else 0), 2, 1 + (1 if pose == "jump" else 0), darken(shell, 0.45))
        c.shaded(8, cy, w / 2, h / 2, shell, darken(shell, 0.6), lighten(shell, 0.25), shine=False)
        # flat underside
        bottom = int(cy + h / 2) - 1
        for x in range(16):
            if c.get(x, bottom) is not None:
                c.set(x, bottom, darken(shell, 0.5))
        # moss / ember cap over the top half with a ragged edge
        edge = [0, 1, 0, 1, 1, 0, 1, 0, 0, 1, 0, 1, 1, 0, 1, 0]
        for y in range(16):
            for x in range(16):
                p = c.get(x, y)
                if p is None or p == darken(shell, 0.5):
                    continue
                if y < cy - 1 + edge[x]:
                    c.set(x, y, cap_hi if (x * 7 + y * 3) % 5 == 0 else cap)
        if glow:
            # glowing cracks for the cinder variant
            for (x, y) in ((5, int(cy) + 1), (6, int(cy) + 2), (10, int(cy) + 1), (11, int(cy) + 2)):
                c.set(x, y, glow)
        # eyes peeking from under the cap
        ey = int(cy) + 1
        for ex in (6, 10):
            c.set(ex, ey, (255, 255, 255, 255))
            c.set(ex, ey + 1, eye_col)
        # sprout
        top = int(cy - h / 2) - 1
        c.set(8, top, sprout)
        c.set(8, top - 1, sprout)
        c.set(7, top - 2, lighten(sprout, 0.2))
        c.set(9, top - 2, lighten(sprout, 0.2))
        c.outline()
        return c

    def gen_slimes():
        moss = dict(shell=hx("7d7f92"), cap=hx("4cc49a"), cap_hi=hx("8ef0c0"), sprout=hx("b0ff70"), eye_col=OUT)
        cinder = dict(shell=hx("3e3a48"), cap=hx("e8582a"), cap_hi=hx("ffb040"), sprout=hx("ffe070"), eye_col=hx("ff3010"),
                      glow=hx("ff9a30"))
        for name, pal in (("slime", moss), ("magma_slime", cinder)):
            save(sheet([mossback(p, **pal) for p in ("idle", "jump", "land")]), "sprites", name + ".png")

    # ------------------------------------------------------------ Glider Ray
    def gen_bat():
        frames = []
        for k in range(2):
            c = Canvas(16, 12)
            tip = 2 if k == 0 else 6
            body, belly, spot = hx("2f8fa0"), hx("1c5a6a"), hx("a0fff0")
            c.poly([(0, tip), (5, 3), (8, 1), (11, 3), (16, tip), (11, 7), (8, 8), (5, 7)], body)
            c.poly([(3, 5), (8, 4), (13, 5), (8, 7)], belly)
            c.line(8, 8, 8 + (1 if k else -1), 11, belly)
            for sx, sy in ((4, 4 + k), (12, 4 + k), (6, 5), (10, 5)):
                c.set(sx, sy, spot)
            c.set(7, 3, OUT)
            c.set(9, 3, OUT)
            c.set(8, 2, lighten(body, 0.4))
            c.outline()
            frames.append(c)
        save(sheet(frames), "sprites", "bat.png")

    # ------------------------------------------------------------ Lantern Jelly
    def gen_eye():
        frames = []
        for k in range(2):
            c = Canvas(16, 16)
            rx, ry = (6.0, 5.0) if k == 0 else (5.0, 5.8)
            bell, rim, core = hx("4ac8e8"), hx("b8f4ff"), hx("ffe680")
            for y in range(16):
                for x in range(16):
                    nx = (x + 0.5 - 8) / rx
                    ny = (y + 0.5 - 7.5) / ry
                    if nx * nx + ny * ny <= 1.0 and y <= 8:
                        c.set(x, y, rim if nx * nx + ny * ny > 0.65 else bell)
            # frilled lower edge
            for x in range(int(8 - rx) + 1, int(8 + rx)):
                if (x + k) % 2 == 0:
                    c.set(x, 9, rim)
            c.ellipse(8, 6, 2.2, 2.2, core)
            c.set(7, 5, (255, 255, 255, 255))
            # tentacles
            for i, tx in enumerate((5, 7, 9, 11)):
                for ty in range(10, 15):
                    sway = int(round(math.sin((ty + i * 2 + k * 3) * 0.9)))
                    c.set(tx + sway, ty, hx("7ad8f0") if ty < 13 else hx("3a98c0"))
            c.outline(hx("10304a"))
            frames.append(c)
        save(sheet(frames), "sprites", "eye.png")

    # ------------------------------------------------------------ Ember Wisp
    def gen_imp():
        frames = []
        for k in range(2):
            c = Canvas(16, 16)
            outer, mid, core = hx("e04a1a"), hx("ffa030"), hx("fff0a0")
            c.ellipse(8, 10.5, 5, 4.5, outer)
            tongues = [(4, 8, 3 + k), (8, 7 - k, 1), (12, 8, 4 - k)]
            for (x, y0, y1) in tongues:
                c.poly([(x - 2, y0 + 2), (x, y1), (x + 2, y0 + 2)], outer)
            c.ellipse(8, 11, 3.5, 3.2, mid)
            c.poly([(6, 10), (8, 5 + k), (10, 10)], mid)
            c.ellipse(8, 12, 1.8, 1.6, core)
            # mask face
            c.rect(5, 9, 2, 1, OUT)
            c.rect(9, 9, 2, 1, OUT)
            c.set(6, 10, OUT)
            c.set(9, 10, OUT)
            # orbiting rock bits
            a = k * 1.4
            for i in range(2):
                ang = a + i * math.pi
                c.set(8 + math.cos(ang) * 7, 10 + math.sin(ang) * 3, hx("5a4848"))
            c.outline()
            frames.append(c)
        save(sheet(frames), "sprites", "imp.png")

    # ------------------------------------------------------------ sky planet
    def gen_planet():
        c = Canvas(72, 40)
        cx, cy, r = 36, 20, 14
        ring_back, ring_front = hx("c89ae8"), hx("f0d0ff")
        for y in range(40):
            for x in range(72):
                nx = (x + 0.5 - cx) / 32.0
                ny = (y + 0.5 - cy) / 7.0
                d = nx * nx + ny * ny
                if 0.62 <= d <= 1.0 and y < cy:
                    c.set(x, y, ring_back)
        c.shaded(cx, cy, r, r, hx("e8907a"), hx("a8506a"), hx("ffd0a8"), shine=False)
        for y in range(40):
            for x in range(72):
                p = c.get(x, y)
                if p is not None and p != ring_back and (y - cy + 3 + x // 9) % 7 == 0:
                    c.set(x, y, darken(p, 0.88))
        for y in range(40):
            for x in range(72):
                nx = (x + 0.5 - cx) / 32.0
                ny = (y + 0.5 - cy) / 7.0
                d = nx * nx + ny * ny
                if 0.62 <= d <= 1.0 and y >= cy:
                    c.set(x, y, ring_front)
        save(c.image(), "bg", "planet.png")
        m = Canvas(12, 12)
        m.shaded(6, 6, 5, 5, hx("d8e0f0"), hx("8890a8"), hx("ffffff"), shine=False)
        m.set(4, 7, hx("a8b0c8"))
        m.set(7, 4, hx("a8b0c8"))
        save(m.image(), "bg", "moon.png")

    # ------------------------------------------------------------ logo
    def gen_logo():
        glyphs = g["GLYPHS"]
        text, scale = "JETDELVE", 5
        widths = [len(glyphs[ch][0]) for ch in text]
        W = (sum(widths) + len(text) - 1) * scale + 8
        H = 7 * scale + 8
        mask = [[False] * W for _ in range(H)]
        x0 = 4
        for ch, wdt in zip(text, widths):
            for gy, row in enumerate(glyphs[ch]):
                for gx, px in enumerate(row):
                    if px == "#":
                        for yy in range(scale):
                            for xx in range(scale):
                                mask[4 + gy * scale + yy][x0 + gx * scale + xx] = True
            x0 += (wdt + 1) * scale
        img = Image.new("RGBA", (W, H + 3), (0, 0, 0, 0))
        top, bot, outline, shadow = hx("fff0a0"), hx("e8602a"), hx("2a1408"), hx("6a2a10")
        for y in range(H):
            for x in range(W):
                if mask[y][x]:
                    img.putpixel((x, y + 3), shadow)
        for y in range(H):
            for x in range(W):
                if not mask[y][x]:
                    near = any(0 <= y + dy < H and 0 <= x + dx < W and mask[y + dy][x + dx]
                               for dy in (-2, -1, 0, 1, 2) for dx in (-2, -1, 0, 1, 2) if abs(dx) + abs(dy) <= 2)
                    if near:
                        img.putpixel((x, y), outline)
        for y in range(H):
            t = (y - 4) / (7 * scale)
            band = int(t * 6) / 6
            col = mix(top, bot, max(0.0, min(1.0, band)))
            for x in range(W):
                if mask[y][x]:
                    hl = y > 0 and not mask[y - 1][x]
                    img.putpixel((x, y), lighten(col, 0.5) if hl else col)
        save(img, "ui", "logo.png")

    # ------------------------------------------------------------ building: platforms & wood
    def gen_building():
        # one-way wooden platform: 3 variants (left end, middle, right end), plank on the top 3 px
        img = Image.new("RGBA", (24, 8), (0, 0, 0, 0))
        wood, wood_d, wood_l = hx("b07a48"), hx("6a4422"), hx("d8a070")
        for v in range(3):
            c = Canvas(8, 8)
            c.rect(0, 0, 8, 3, wood)
            c.rect(0, 0, 8, 1, wood_l)
            c.rect(0, 2, 8, 1, wood_d)
            c.set(3, 1, wood_d)
            if v == 0:
                c.rect(1, 3, 1, 4, wood_d)
            if v == 2:
                c.rect(6, 3, 1, 4, wood_d)
            if v == 1:
                c.rect(1, 3, 1, 2, wood_d)
                c.rect(6, 3, 1, 2, wood_d)
            img.paste(c.image(), (v * 8, 0))
        save(img, "tiles", "platform.png")

        # burnt tree (stage 3): charred trunk, bare branches, glowing embers
        c = Canvas(24, 48)
        bark, bark_d = hx("2e2228"), hx("1a1216")
        for y in range(10, 48):
            x = 10 + int(round(math.sin(y * 0.22) * 1.2))
            c.rect(x, y, 4, 1, bark)
            c.set(x + 3, y, bark_d)
        for (x0, y0, x1, y1) in ((11, 22, 3, 12), (13, 18, 21, 9), (12, 12, 8, 3), (13, 30, 20, 24), (11, 34, 5, 29)):
            c.line(x0, y0, x1, y1, bark, 2)
        for (ex, ey) in ((4, 13), (20, 10), (8, 4), (19, 25), (12, 26), (11, 40)):
            c.set(ex, ey, hx("ff7a20"))
        c.rect(7, 46, 10, 2, bark_d)
        c.outline()
        save(c.image(), "sprites", "burnt_tree.png")

        # icons
        w = Canvas(16, 16)
        for i, (x, y) in enumerate(((2, 8), (6, 4), (6, 10))):
            w.rect(x, y, 9, 4, hx("a0703c"))
            w.rect(x, y, 9, 1, hx("c8925a"))
            w.ellipse(x + 8.5, y + 2, 1.6, 2, hx("e8c890"))
            w.set(x + 8, y + 2, hx("8a5a30"))
        w.outline()
        save(w.image(), "icons", "wood.png")
        pl = Canvas(16, 16)
        pl.rect(1, 6, 14, 3, wood)
        pl.rect(1, 6, 14, 1, wood_l)
        pl.rect(1, 8, 14, 1, wood_d)
        for x in (3, 12):
            pl.rect(x, 9, 1, 5, wood_d)
        pl.poly([(8, 1), (11, 4), (5, 4)], hx("6ee06a"))
        pl.outline()
        save(pl.image(), "icons", "platform.png")

    # ------------------------------------------------------------ compact 3x5 font (dense stat lists)
    SMALL = {
        "A": [".#.", "#.#", "###", "#.#", "#.#"], "B": ["##.", "#.#", "##.", "#.#", "##."],
        "C": [".##", "#..", "#..", "#..", ".##"], "D": ["##.", "#.#", "#.#", "#.#", "##."],
        "E": ["###", "#..", "###", "#..", "###"], "F": ["###", "#..", "###", "#..", "#.."],
        "G": [".##", "#..", "#.#", "#.#", ".##"], "H": ["#.#", "#.#", "###", "#.#", "#.#"],
        "I": ["###", ".#.", ".#.", ".#.", "###"], "J": ["..#", "..#", "..#", "#.#", ".#."],
        "K": ["#.#", "#.#", "##.", "#.#", "#.#"], "L": ["#..", "#..", "#..", "#..", "###"],
        "M": ["#.#", "###", "###", "#.#", "#.#"], "N": ["##.", "#.#", "#.#", "#.#", "#.#"],
        "O": [".#.", "#.#", "#.#", "#.#", ".#."], "P": ["##.", "#.#", "##.", "#..", "#.."],
        "Q": [".#.", "#.#", "#.#", "##.", ".##"], "R": ["##.", "#.#", "##.", "#.#", "#.#"],
        "S": [".##", "#..", ".#.", "..#", "##."], "T": ["###", ".#.", ".#.", ".#.", ".#."],
        "U": ["#.#", "#.#", "#.#", "#.#", ".##"], "V": ["#.#", "#.#", "#.#", ".#.", ".#."],
        "W": ["#.#", "#.#", "###", "###", "#.#"], "X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
        "Y": ["#.#", "#.#", ".#.", ".#.", ".#."], "Z": ["###", "..#", ".#.", "#..", "###"],
        "0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"],
        "2": ["##.", "..#", ".#.", "#..", "###"], "3": ["##.", "..#", ".#.", "..#", "##."],
        "4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "##.", "..#", "##."],
        "6": [".##", "#..", "###", "#.#", "###"], "7": ["###", "..#", ".#.", ".#.", ".#."],
        "8": ["###", "#.#", "###", "#.#", "###"], "9": ["###", "#.#", "###", "..#", "##."],
        ".": [".", ".", ".", ".", "#"], ",": [".", ".", ".", "#", "#"], ":": [".", "#", ".", "#", "."],
        "%": ["#.#", "..#", ".#.", "#..", "#.#"], "+": ["...", ".#.", "###", ".#.", "..."],
        "-": ["...", "...", "###", "...", "..."], "/": ["..#", "..#", ".#.", "#..", "#.."],
        "(": [".#", "#.", "#.", "#.", ".#"], ")": ["#.", ".#", ".#", ".#", "#."],
        "'": ["#", "#", ".", ".", "."], "!": ["#", "#", "#", ".", "#"], "?": ["##.", "..#", ".#.", "...", ".#."],
        "=": ["...", "###", "...", "###", "..."], "*": ["#.#", ".#.", "#.#", "...", "..."],
        "<": ["..#", ".#.", "#..", ".#.", "..#"], ">": ["#..", ".#.", "..#", ".#.", "#.."],
        "_": ["...", "...", "...", "...", "###"], "x": ["...", "#.#", ".#.", "#.#", "..."],
    }

    def gen_small_font():
        chars = list(SMALL.keys())
        per_row = 16
        img = Image.new("RGBA", (96, 32), (0, 0, 0, 0))
        out = []
        for i, ch in enumerate(chars):
            gl = SMALL[ch]
            gw = len(gl[0])
            x0, y0 = (i % per_row) * 6, (i // per_row) * 7
            for y, row in enumerate(gl):
                for x, px in enumerate(row):
                    if px == "#":
                        img.putpixel((x0 + x, y0 + y), (255, 255, 255, 255))
            codes = [ord(ch)]
            if "A" <= ch <= "Z":
                codes.append(ord(ch.lower()))
            for code in codes:
                if code == ord("x") and ch == "X":
                    continue
                out.append(f"char id={code} x={x0} y={y0} width={gw} height=5 xoffset=0 yoffset=1 xadvance={gw + 1} page=0 chnl=15")
        out.append("char id=32 x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=3 page=0 chnl=15")
        import os
        fonts = os.path.join(g["A"], "fonts")
        img.save(os.path.join(fonts, "pixel_small_0.png"))
        lines = [
            'info face="JetdelveSmall" size=6 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=0 padding=0,0,0,0 spacing=1,1 outline=0',
            "common lineHeight=7 base=6 scaleW=96 scaleH=32 pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0",
            'page id=0 file="pixel_small_0.png"',
            f"chars count={len(out)}",
        ] + out
        with open(os.path.join(fonts, "pixel_small.fnt"), "w", newline="\n") as fh:
            fh.write("\n".join(lines) + "\n")

    g.update(gen_slimes=gen_slimes, gen_bat=gen_bat, gen_eye=gen_eye, gen_imp=gen_imp)
    return [gen_planet, gen_logo, gen_building, gen_small_font]
