"""Draws VeltroxUI's holiday decorations (original artwork, MIT like the rest of the repo).

    python tools/make_seasonal.py

Writes assets/seasonal/: santa-hat.png, holly.png, snowflake.png, bulbs.png (eight lit glass
bulbs side by side), glow.png, sparkle.png, pumpkin.png, web.png, heart-bow.png, hearts.png,
heart.png, leaf.png and bat.png, then packs them all into one atlas file. Every shape is drawn at
4x size and scaled down, which gives clean anti-aliased edges.
"""
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "seasonal")
SS = 4  # supersampling factor


def bezier(p0, p1, p2, p3, steps=48):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        u = 1 - t
        x = u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0]
        y = u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1]
        pts.append((x, y))
    return pts


def mask_of(size, draw_fn):
    m = Image.new("L", size, 0)
    draw_fn(ImageDraw.Draw(m))
    return m


def fill(canvas, mask, color):
    layer = Image.new("RGBA", canvas.size, color)
    canvas.alpha_composite(Image.composite(layer, Image.new("RGBA", canvas.size, (0, 0, 0, 0)), mask))


def gradient(size, direction, a, b):
    """Linear gradient image (L) from a to b along a direction vector."""
    w, h = size
    dx, dy = direction
    n = math.hypot(dx, dy)
    dx, dy = dx / n, dy / n
    g = Image.new("L", size)
    px = g.load()
    lo = min(0, dx * w) + min(0, dy * h)
    hi = max(0, dx * w) + max(0, dy * h)
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            t = ((x * dx + y * dy) - lo) / (hi - lo)
            v = int(a + (b - a) * t)
            px[x, y] = v
            if x + 1 < w:
                px[x + 1, y] = v
            if y + 1 < h:
                px[x, y + 1] = v
                if x + 1 < w:
                    px[x + 1, y + 1] = v
    return g


def fluffy(draw, cx, cy, r, rng, bumps=18, jitter=0.16):
    """Soft, slightly bumpy circle (fur / pom-pom)."""
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    for i in range(bumps):
        a = i / bumps * math.tau + rng.uniform(-0.1, 0.1)
        br = r * rng.uniform(0.16, 0.26)
        d = r * (1 - jitter * rng.uniform(0.2, 1))
        x, y = cx + math.cos(a) * d, cy + math.sin(a) * d
        draw.ellipse((x - br, y - br, x + br, y + br), fill=255)


def with_shadow(img, offset=(0, 10), blur=14, alpha=0.38):
    a = img.split()[3]
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    sh.putalpha(a.point(lambda v: int(v * alpha)))
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(sh, offset)
    out.alpha_composite(img)
    return out


def stipple(canvas, mask, rng, count, rmin, rmax, colors, blur=0):
    """Scatter small soft dots inside mask (fur / fabric texture)."""
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    w, h = canvas.size
    for _ in range(count):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        r = rng.uniform(rmin, rmax)
        d.ellipse((x - r, y - r, x + r, y + r), fill=rng.choice(colors))
    if blur:
        layer = layer.filter(ImageFilter.GaussianBlur(blur))
    a = ImageChops.multiply(layer.split()[3], mask)
    layer.putalpha(a)
    canvas.alpha_composite(layer)


def finish(img, size, name):
    img = with_shadow(img, offset=(0, 3 * SS), blur=4 * SS)
    img = img.resize((size, size), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    img.save(path, optimize=True)
    print(name, img.size, os.path.getsize(path), "bytes")


def santa_hat():
    S = 256 * SS
    rng = random.Random(7)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    k = S / 1024

    def P(x, y):
        return (x * k, y * k)

    # body: a cone that flops over to the left
    outline = []
    outline += bezier(P(850, 790), P(860, 430), P(770, 160), P(575, 165))
    outline += bezier(P(575, 165), P(390, 170), P(240, 320), P(160, 455))
    outline += [P(250, 500)]
    outline += bezier(P(250, 500), P(330, 390), P(450, 330), P(478, 445))
    outline += bezier(P(478, 445), P(495, 560), P(330, 650), P(285, 790))
    body = mask_of(img.size, lambda d: d.polygon(outline, fill=255))
    fill(img, body, (214, 38, 58, 255))
    # shading: darker to the right, warm highlight on the left of the cone
    shade = ImageChops.multiply(body, gradient(img.size, (1, 0.25), 0, 150))
    fill(img, shade, (120, 10, 28, 255))
    glow = ImageChops.multiply(body, gradient(img.size, (-1, 0.1), 0, 90))
    glow = ImageChops.multiply(glow, mask_of(img.size, lambda d: d.ellipse((*P(300, 260), *P(620, 760)), fill=255)).filter(ImageFilter.GaussianBlur(40 * k)))
    fill(img, glow, (255, 120, 120, 255))
    # crease under the flop
    crease = mask_of(img.size, lambda d: d.line(bezier(P(300, 470), P(380, 380), P(450, 360), P(470, 450)), fill=255, width=int(14 * k)))
    fill(img, crease.filter(ImageFilter.GaussianBlur(8 * k)), (110, 8, 24, 255))
    # soft fabric folds running down the cone
    for a, b, c, dd in ((P(640, 230), P(700, 420), P(690, 600), P(640, 760)),
                        (P(760, 300), P(800, 470), P(800, 620), P(780, 760)),
                        (P(520, 470), P(540, 560), P(520, 660), P(470, 760))):
        fold = mask_of(img.size, lambda d: d.line(bezier(a, b, c, dd), fill=255, width=int(22 * k)))
        fill(img, ImageChops.multiply(body, fold.filter(ImageFilter.GaussianBlur(14 * k))).point(lambda v: int(v * 0.55)), (120, 8, 26, 255))
    # velvet: fine light and dark specks
    stipple(img, body, rng, 2600, 1.2 * k, 3.2 * k, [(255, 140, 150, 34), (90, 0, 16, 40)], blur=1.2 * k)

    # fur band
    def band(d):
        d.rounded_rectangle((*P(235, 715), *P(890, 880)), radius=int(82 * k), fill=255)
        for i in range(26):
            x = 250 + i * 25 + rng.uniform(-6, 6)
            for y in (722, 872):
                r = rng.uniform(22, 34)
                d.ellipse((*P(x - r, y - r), *P(x + r, y + r)), fill=255)
    fur = mask_of(img.size, band)
    fill(img, fur, (246, 246, 250, 255))
    fur_shade = ImageChops.multiply(fur, gradient(img.size, (0.2, 1), 0, 48))
    fill(img, fur_shade, (196, 202, 218, 255))
    stipple(img, fur, rng, 1500, 6 * k, 13 * k, [(255, 255, 255, 120), (226, 230, 240, 70)], blur=3 * k)
    # pom-pom at the tip
    pom = mask_of(img.size, lambda d: fluffy(d, 190 * k, 478 * k, 92 * k, rng))
    fill(img, pom, (250, 250, 253, 255))
    pom_shade = ImageChops.multiply(pom, gradient(img.size, (0.6, 1), 0, 90))
    fill(img, pom_shade, (190, 196, 214, 255))
    stipple(img, pom, rng, 600, 6 * k, 12 * k, [(255, 255, 255, 120), (226, 230, 240, 70)], blur=3 * k)
    finish(img, 256, "santa-hat.png")


def leaf_points(length, width, spikes, depth):
    """Holly leaf outline along +x, centred on the origin: scalloped edges with sharp points."""
    pts_top, pts_bot = [], []
    n = 240
    for i in range(n + 1):
        t = i / n
        w = width * math.sin(math.pi * t) ** 0.7
        scallop = abs(math.sin(spikes * math.pi * t)) ** 0.55
        e = max(0.0, w - depth * math.sin(math.pi * t) ** 0.5 * scallop)
        x = (t - 0.5) * length
        pts_top.append((x, -e))
        pts_bot.append((x, e))
    tip_front = (length / 2 + width * 0.22, 0)
    return pts_top + [tip_front] + list(reversed(pts_bot))


def transform(points, angle, cx, cy):
    c, s = math.cos(angle), math.sin(angle)
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in points]


def holly():
    S = 256 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    k = S / 1024
    leaves = [(-0.45, 360, 430), (0.62, 650, 440), (1.65, 520, 610)]
    for angle, cx, cy in leaves:
        pts = transform(leaf_points(560 * k, 150 * k, 4, 46 * k), angle, cx * k, cy * k)
        m = mask_of(img.size, lambda d: d.polygon(pts, fill=255))
        fill(img, m.filter(ImageFilter.MaxFilter(5)), (10, 52, 26, 255))  # thin dark outline
        fill(img, m, (44, 150, 78, 255))
        dark = ImageChops.multiply(m, gradient(img.size, (math.cos(angle + 1.2), math.sin(angle + 1.2)), 0, 150))
        fill(img, dark, (14, 78, 38, 255))
        vein = transform([(-230 * k, 0), (240 * k, 0)], angle, cx * k, cy * k)
        v = ImageChops.multiply(m, mask_of(img.size, lambda d: d.line(vein, fill=150, width=int(7 * k))))
        fill(img, v.filter(ImageFilter.GaussianBlur(1.5 * k)), (150, 215, 150, 255))
        gloss = transform([(-150 * k, -42 * k), (120 * k, -48 * k)], angle, cx * k, cy * k)
        g = ImageChops.multiply(m, mask_of(img.size, lambda d: d.line(gloss, fill=110, width=int(30 * k))).filter(ImageFilter.GaussianBlur(14 * k)))
        fill(img, g, (225, 255, 225, 255))
    for bx, by, r in ((470, 500, 70), (575, 545, 66), (500, 610, 64)):
        m = mask_of(img.size, lambda d: d.ellipse((bx * k - r * k, by * k - r * k, bx * k + r * k, by * k + r * k), fill=255))
        fill(img, m.filter(ImageFilter.MaxFilter(5)), (90, 4, 18, 255))
        fill(img, m, (214, 30, 50, 255))
        fill(img, ImageChops.multiply(m, gradient(img.size, (0.7, 1), 0, 150)), (110, 6, 22, 255))
        hl = mask_of(img.size, lambda d: d.ellipse(((bx - 34) * k, (by - 38) * k, (bx - 8) * k, (by - 14) * k), fill=255))
        fill(img, hl.filter(ImageFilter.GaussianBlur(4 * k)), (255, 225, 230, 255))
    finish(img, 256, "holly.png")


def snowflake():
    S = 64 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    arm = S * 0.44
    w = max(2, int(S * 0.055))
    col = (255, 255, 255, 255)

    def seg(a, b):
        d.line((a, b), fill=col, width=w)
        for p in (a, b):
            d.ellipse((p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2), fill=col)

    for i in range(6):
        a = i * math.pi / 3 - math.pi / 2
        tip = (c + math.cos(a) * arm, c + math.sin(a) * arm)
        seg((c, c), tip)
        for f, l in ((0.55, 0.32), (0.8, 0.2)):
            base = (c + math.cos(a) * arm * f, c + math.sin(a) * arm * f)
            for side in (-1, 1):
                b = a + side * math.pi / 4
                seg(base, (base[0] + math.cos(b) * arm * l, base[1] + math.sin(b) * arm * l))
    img = img.resize((64, 64), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, "snowflake.png"), optimize=True)
    print("snowflake.png", img.size)


# lit glass colour, hot centre colour, glow tint (matches Seasonal.BulbColors order)
BULBS = [
    ((255, 186, 36), (255, 250, 205)),   # yellow
    ((226, 28, 44), (255, 160, 120)),    # red
    ((28, 184, 78), (200, 255, 196)),    # green
    ((36, 112, 250), (176, 224, 255)),   # blue
    ((255, 116, 22), (255, 222, 150)),   # orange
    ((150, 56, 235), (226, 196, 255)),   # purple (Halloween)
    ((255, 70, 160), (255, 204, 232)),   # pink (Valentine's)
    ((236, 230, 214), (255, 255, 248)),  # warm white
]
BULB_W, BULB_H = 40, 64


def bulbs():
    """C9 bulbs (socket + lit glass) in one strip, 40 x 64 each, in the order of BULBS."""
    W, H = BULB_W * SS, BULB_H * SS
    sheet = Image.new("RGBA", (W * len(BULBS), H), (0, 0, 0, 0))
    cx = W / 2
    top, tip = 17 * SS, 62 * SS          # glass from the neck to the tip
    wmax = 12.5 * SS                     # half width at the widest point

    def half(v):                          # glass profile, v = 0 at the neck .. 1 at the tip
        return wmax * (math.sin(math.pi * (0.12 + 0.88 * v)) ** 0.6) * (1 - 0.35 * v) / 0.87

    for n, (base, hot) in enumerate(BULBS):
        cell = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = cell.load()
        for y in range(top, tip):
            v = (y - top) / (tip - top)
            hw = half(v)
            for x in range(int(cx - hw) - 1, int(cx + hw) + 2):
                u = (x + 0.5 - cx) / max(hw, 0.01)
                if abs(u) > 1:
                    continue
                shade = 1 - 0.5 * abs(u) ** 2.2 - 0.18 * v
                r, g, b = (c * shade for c in base)
                core = math.exp(-((u / 0.55) ** 2 + ((v - 0.42) / 0.3) ** 2)) * 0.8
                r, g, b = (c + (h - c) * core for c, h in zip((r, g, b), hot))
                spec = math.exp(-(((u + 0.5) / 0.14) ** 2 + ((v - 0.34) / 0.2) ** 2)) * 0.85
                spec += math.exp(-(((u - 0.42) / 0.12) ** 2 + ((v - 0.74) / 0.07) ** 2)) * 0.35
                spec = min(spec, 1)
                r, g, b = (c + (255 - c) * spec for c in (r, g, b))
                px[x, y] = (int(min(r, 255)), int(min(g, 255)), int(min(b, 255)), 255)
        # socket: dark green plastic cylinder with ridges
        d = ImageDraw.Draw(cell)
        sw = 7 * SS
        d.rounded_rectangle((cx - sw, 3 * SS, cx + sw, 21 * SS), radius=2 * SS, fill=(26, 64, 38, 255))
        sock = mask_of(cell.size, lambda dd: dd.rounded_rectangle((cx - sw, 3 * SS, cx + sw, 21 * SS), radius=2 * SS, fill=255))
        hl = ImageChops.multiply(sock, gradient(cell.size, (1, 0), 140, 0))
        hl = ImageChops.multiply(hl, mask_of(cell.size, lambda dd: dd.rectangle((cx - sw, 0, cx - sw * 0.1, H), fill=255)))
        fill(cell, hl.filter(ImageFilter.GaussianBlur(1.5 * SS)), (120, 190, 130, 255))
        for ry in range(6, 21, 3):
            d.line((cx - sw + SS, ry * SS, cx + sw - SS, ry * SS), fill=(12, 34, 20, 255), width=max(1, SS // 2))
        d.rounded_rectangle((cx - 3 * SS, 0, cx + 3 * SS, 4 * SS), radius=SS, fill=(18, 44, 26, 255))
        sheet.alpha_composite(cell, (n * W, 0))
    sheet = sheet.resize((BULB_W * len(BULBS), BULB_H), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "bulbs.png"), optimize=True)
    print("bulbs.png", sheet.size)


def sparkle():
    """Small four-point star with a soft halo (white, tinted in Roblox)."""
    S = 64 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    c = S / 2
    halo = Image.new("L", (S, S), 0)
    ImageDraw.Draw(halo).ellipse((c - S * 0.2, c - S * 0.2, c + S * 0.2, c + S * 0.2), fill=150)
    halo = halo.filter(ImageFilter.GaussianBlur(S * 0.08))
    star = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(star)
    for ang, ln, wd in ((0, 0.48, 0.07), (math.pi / 2, 0.48, 0.07), (math.pi / 4, 0.24, 0.045), (-math.pi / 4, 0.24, 0.045)):
        L, Wd = S * ln, S * wd
        pts = [(L, 0), (0, Wd), (-L, 0), (0, -Wd)]
        d.polygon(transform(pts, ang, c, c), fill=255)
    a = ImageChops.lighter(halo, star.filter(ImageFilter.GaussianBlur(SS * 0.6)))
    img.putalpha(a)
    img = Image.composite(Image.new("RGBA", (S, S), (255, 255, 255, 255)), img, a)
    img.putalpha(a)
    img = img.resize((64, 64), Image.LANCZOS)
    img.save(os.path.join(OUT, "sparkle.png"), optimize=True)
    print("sparkle.png", img.size)


def glow():
    """Soft round light used behind each bulb (tinted in Roblox)."""
    S = 64
    img = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    px = img.load()
    c = (S - 1) / 2
    for y in range(S):
        for x in range(S):
            r = math.hypot(x - c, y - c) / c
            a = max(0.0, 1 - r) ** 1.9
            px[x, y] = (255, 255, 255, int(255 * a))
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, "glow.png"), optimize=True)
    print("glow.png", img.size)


# Halloween and Valentine's ---------------------------------------------------------------------
def heart_points(cx, cy, size, steps=160):
    """Classic heart curve, `size` = half its width."""
    pts = []
    for i in range(steps):
        t = i / steps * math.tau
        x = 16 * math.sin(t) ** 3
        y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        pts.append((cx + x / 16 * size, cy + y / 16 * size))
    return pts


def glossy_heart(img, cx, cy, size, base, dark, angle=0.0):
    """A shaded, glossy heart drawn onto img (4x canvas)."""
    pts = transform([(x - cx, y - cy) for x, y in heart_points(cx, cy, size)], angle, cx, cy)
    m = mask_of(img.size, lambda d: d.polygon(pts, fill=255))
    fill(img, m.filter(ImageFilter.MaxFilter(5)), tuple(int(c * 0.45) for c in dark[:3]) + (255,))
    fill(img, m, base)
    fill(img, ImageChops.multiply(m, gradient(img.size, (0.6, 1), 0, 170)), dark)
    hx, hy = transform([(-size * 0.45, -size * 0.38)], angle, cx, cy)[0]
    r = size * 0.2
    hl = mask_of(img.size, lambda d: d.ellipse((hx - r, hy - r * 0.7, hx + r, hy + r * 0.7), fill=230))
    fill(img, ImageChops.multiply(m, hl.filter(ImageFilter.GaussianBlur(size * 0.08))), (255, 240, 244, 255))
    return m


def pumpkin():
    """A carved jack-o'-lantern with a glowing face (sits on the top-left corner)."""
    S = 256 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    k = S / 1024
    cx, cy = 512 * k, 600 * k
    body = Image.new("L", img.size, 0)
    ribs = [(-250, 205), (-130, 250), (0, 270), (130, 250), (250, 205)]
    for dx, rw in ribs:
        ImageDraw.Draw(body).ellipse((cx + (dx - rw) * k, cy - 300 * k, cx + (dx + rw) * k, cy + 290 * k), fill=255)
    fill(img, body.filter(ImageFilter.MaxFilter(7)), (110, 40, 4, 255))
    fill(img, body, (246, 128, 28, 255))
    # ribs: darker grooves between the lobes and a rounded shade
    for dx, rw in ribs[1:-1]:
        for side in (-1, 1):
            gx = cx + (dx + side * rw * 0.86) * k
            groove = mask_of(img.size, lambda d: d.ellipse((gx - 26 * k, cy - 280 * k, gx + 26 * k, cy + 270 * k), fill=120))
            fill(img, ImageChops.multiply(body, groove.filter(ImageFilter.GaussianBlur(18 * k))), (150, 58, 6, 255))
    fill(img, ImageChops.multiply(body, gradient(img.size, (0.4, 1), 0, 160)), (140, 50, 4, 255))
    hl = mask_of(img.size, lambda d: d.ellipse((cx - 330 * k, cy - 250 * k, cx - 170 * k, cy - 40 * k), fill=120))
    fill(img, ImageChops.multiply(body, hl.filter(ImageFilter.GaussianBlur(40 * k))), (255, 214, 150, 255))
    # carved face, glowing from inside
    face = Image.new("L", img.size, 0)
    fd = ImageDraw.Draw(face)
    for ex in (-150, 150):
        fd.polygon([(cx + (ex - 80) * k, cy - 40 * k), (cx + (ex + 80) * k, cy - 40 * k), (cx + ex * k, cy - 170 * k)], fill=255)
    fd.polygon([(cx - 40 * k, cy + 30 * k), (cx + 40 * k, cy + 30 * k), (cx, cy - 40 * k)], fill=255)
    mouth = [(cx - 250 * k, cy + 80 * k)]
    for i, (mx, my) in enumerate([(-170, 130), (-120, 90), (-60, 150), (0, 100), (60, 150), (120, 90), (170, 130), (250, 80)]):
        mouth.append((cx + mx * k, cy + my * k))
    mouth += [(cx + 200 * k, cy + 200 * k), (cx + 90 * k, cy + 250 * k), (cx - 90 * k, cy + 250 * k), (cx - 200 * k, cy + 200 * k)]
    fd.polygon(mouth, fill=255)
    glow_mask = face.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(30 * k))
    fill(img, ImageChops.multiply(body, glow_mask), (255, 200, 60, 255))
    fill(img, face, (255, 214, 64, 255))
    fill(img, ImageChops.multiply(face, gradient(img.size, (0, 1), 160, 0)), (255, 250, 200, 255))
    # stem
    stem = [(cx - 40 * k, cy - 280 * k), (cx + 40 * k, cy - 280 * k), (cx + 90 * k, cy - 410 * k), (cx + 40 * k, cy - 430 * k)]
    sm = mask_of(img.size, lambda d: d.polygon(stem, fill=255))
    fill(img, sm.filter(ImageFilter.MaxFilter(5)), (30, 40, 10, 255))
    fill(img, sm, (96, 120, 40, 255))
    fill(img, ImageChops.multiply(sm, gradient(img.size, (1, 0), 0, 150)), (50, 66, 18, 255))
    curl = bezier((cx + 60 * k, cy - 380 * k), (cx + 200 * k, cy - 470 * k), (cx + 290 * k, cy - 330 * k), (cx + 200 * k, cy - 300 * k))
    ImageDraw.Draw(img).line(curl, fill=(70, 110, 34, 255), width=int(14 * k))
    finish(img, 256, "pumpkin.png")


def web():
    """A spider web in the top-right corner of the picture, with a small spider."""
    S = 256 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    k = S / 1024
    ox, oy = S - 20 * k, 20 * k                 # the corner the web hangs from
    angles = [math.pi / 2 + i * (math.pi / 2) / 6 for i in range(7)]   # straight down .. straight left
    lines = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(lines)
    w = int(7 * k)
    for a in angles:
        d.line((ox, oy, ox + math.cos(a) * 980 * k, oy + math.sin(a) * 980 * k), fill=235, width=w)
    for r in (170, 320, 470, 620, 770, 900):
        for a0, a1 in zip(angles, angles[1:]):
            p0 = (ox + math.cos(a0) * r * k, oy + math.sin(a0) * r * k)
            p1 = (ox + math.cos(a1) * r * k, oy + math.sin(a1) * r * k)
            mid_a = (a0 + a1) / 2
            sag = r * 0.82
            pm = (ox + math.cos(mid_a) * sag * k, oy + math.sin(mid_a) * sag * k)
            d.line(bezier(p0, pm, pm, p1, 20), fill=200, width=max(2, int(5 * k)))
    # spider on a thread from the third ring
    sx, sy = ox + math.cos(angles[3]) * 470 * k, oy + math.sin(angles[3]) * 470 * k
    d.line((sx, sy, sx, sy + 230 * k), fill=220, width=max(2, int(4 * k)))
    lines = lines.filter(ImageFilter.GaussianBlur(1.2 * k))
    img.alpha_composite(Image.merge("RGBA", (Image.new("L", img.size, 236), Image.new("L", img.size, 238), Image.new("L", img.size, 245), lines)))
    by = sy + 280 * k
    spider = Image.new("RGBA", img.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(spider)
    for side in (-1, 1):
        for j, (lx, ly) in enumerate([(70, -50), (85, -10), (85, 30), (70, 70)]):
            knee = (sx + side * lx * 0.6 * k, by + (ly - 40) * k)
            foot = (sx + side * lx * 1.15 * k, by + (ly + 25) * k)
            sd.line((sx, by, knee[0], knee[1], foot[0], foot[1]), fill=(26, 18, 30, 255), width=int(9 * k), joint="curve")
    sd.ellipse((sx - 46 * k, by - 40 * k, sx + 46 * k, by + 60 * k), fill=(30, 20, 36, 255))
    sd.ellipse((sx - 28 * k, by - 80 * k, sx + 28 * k, by - 24 * k), fill=(30, 20, 36, 255))
    for ex in (-11, 11):
        sd.ellipse((sx + (ex - 6) * k, by - 62 * k, sx + (ex + 6) * k, by - 50 * k), fill=(255, 90, 60, 255))
    img.alpha_composite(spider)
    finish(img, 256, "web.png")


def heart_bow():
    """A glossy red heart with a pink ribbon bow (sits on the top-left corner)."""
    S = 256 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    k = S / 1024
    glossy_heart(img, 520 * k, 560 * k, 380 * k, (226, 34, 72, 255), (120, 8, 34, 255), angle=-0.12)
    bx, by = 300 * k, 300 * k
    for dx, dy, a in ((-120, -40, -0.5), (110, -70, 0.5)):
        loop = [(x, y) for x, y in transform([(math.cos(t) * 120 * k, math.sin(t) * 60 * k) for t in [i / 40 * math.tau for i in range(40)]], a, bx + dx * k, by + dy * k)]
        lm = mask_of(img.size, lambda d: d.polygon(loop, fill=255))
        fill(img, lm.filter(ImageFilter.MaxFilter(5)), (140, 30, 80, 255))
        fill(img, lm, (255, 120, 180, 255))
        fill(img, ImageChops.multiply(lm, gradient(img.size, (0.3, 1), 0, 140)), (190, 50, 120, 255))
    for tx, a in ((-60, 0.35), (70, -0.25)):
        tail = transform([(-24 * k, 0), (24 * k, 0), (34 * k, 210 * k), (0, 180 * k), (-30 * k, 215 * k)], a, bx + tx * k, by + 10 * k)
        tm = mask_of(img.size, lambda d: d.polygon(tail, fill=255))
        fill(img, tm.filter(ImageFilter.MaxFilter(5)), (140, 30, 80, 255))
        fill(img, tm, (242, 96, 160, 255))
    km = mask_of(img.size, lambda d: d.ellipse((bx - 50 * k, by - 80 * k, bx + 50 * k, by + 20 * k), fill=255))
    fill(img, km.filter(ImageFilter.MaxFilter(5)), (140, 30, 80, 255))
    fill(img, km, (255, 140, 196, 255))
    finish(img, 256, "heart-bow.png")


def hearts():
    """Three small hearts together (sits on the top-right corner)."""
    S = 256 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    k = S / 1024
    glossy_heart(img, 600 * k, 380 * k, 230 * k, (255, 110, 170, 255), (170, 40, 100, 255), angle=0.35)
    glossy_heart(img, 360 * k, 560 * k, 260 * k, (226, 34, 72, 255), (120, 8, 34, 255), angle=-0.2)
    glossy_heart(img, 640 * k, 700 * k, 170 * k, (255, 196, 214, 255), (200, 110, 140, 255), angle=0.15)
    finish(img, 256, "hearts.png")


def tintable(img, name, size):
    """Save a white picture (tinted in Roblox with ImageColor3)."""
    img = img.resize(size, Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name), optimize=True)
    print(name, img.size)


def heart_small():
    S = 64 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    glossy_heart(img, S / 2, S * 0.52, S * 0.42, (255, 255, 255, 255), (196, 196, 196, 255))
    tintable(img, "heart.png", (64, 64))


def leaf():
    """An autumn leaf, white with grey veins (tinted orange, red or brown)."""
    S = 64 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    c = S / 2
    pts = []
    for i in range(121):
        t = i / 120 * math.pi
        r = S * 0.4 * math.sin(t) ** 0.9 * (1 + 0.06 * math.sin(t * 14))
        pts.append((c + math.cos(t) * S * 0.44, c - r * 0.55))
    for i in range(121):
        t = math.pi - i / 120 * math.pi
        r = S * 0.4 * math.sin(t) ** 0.9 * (1 + 0.06 * math.sin(t * 14 + 1))
        pts.append((c + math.cos(t) * S * 0.44, c + r * 0.55))
    pts = transform([(x - c, y - c) for x, y in pts], -0.6, c, c)
    m = mask_of(img.size, lambda d: d.polygon(pts, fill=255))
    fill(img, m, (255, 255, 255, 255))
    fill(img, ImageChops.multiply(m, gradient(img.size, (0.5, 1), 0, 90)), (150, 150, 150, 255))
    vein = transform([(-S * 0.5, 0), (S * 0.42, 0)], -0.6, c, c)
    d = ImageDraw.Draw(img)
    d.line(vein, fill=(170, 170, 170, 255), width=max(2, SS))
    for f in (-0.2, 0.05, 0.25):
        for side in (-1, 1):
            a = transform([(S * f, 0), (S * (f + 0.12), side * S * 0.13)], -0.6, c, c)
            d.line(a, fill=(185, 185, 185, 255), width=max(1, SS // 2))
    tintable(img, "leaf.png", (64, 64))


def bat():
    """A bat with its wings spread (64 x 40)."""
    W, H = 64 * SS, 40 * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    c = W / 2
    col = 255
    sil = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(sil)
    for side in (-1, 1):
        wing = [(c, H * 0.42), (c + side * W * 0.18, H * 0.12), (c + side * W * 0.34, H * 0.18), (c + side * W * 0.49, H * 0.3)]
        tips = [(0.49, 0.3), (0.42, 0.62), (0.33, 0.5), (0.25, 0.72), (0.15, 0.56), (0.06, 0.66)]
        wing += [(c + side * W * x, H * y) for x, y in tips]
        d.polygon(wing, fill=col)
    d.ellipse((c - W * 0.07, H * 0.3, c + W * 0.07, H * 0.8), fill=col)
    d.ellipse((c - W * 0.06, H * 0.16, c + W * 0.06, H * 0.42), fill=col)
    for side in (-1, 1):
        d.polygon([(c + side * W * 0.02, H * 0.2), (c + side * W * 0.055, H * 0.04), (c + side * W * 0.06, H * 0.24)], fill=col)
    # a faint purple rim keeps the bat visible on dark windows
    fill(img, sil.filter(ImageFilter.MaxFilter(7)).point(lambda v: v * 235 // 255), (168, 128, 214, 255))
    fill(img, sil, (34, 22, 46, 255))
    fill(img, ImageChops.multiply(sil, gradient((W, H), (0, 1), 110, 0)), (110, 80, 150, 255))
    ed = ImageDraw.Draw(img)
    for side in (-1, 1):
        ed.ellipse((c + side * W * 0.025 - SS, H * 0.26 - SS, c + side * W * 0.025 + SS, H * 0.26 + SS), fill=(255, 120, 60, 255))
    img = img.resize((64, 40), Image.LANCZOS)
    img.save(os.path.join(OUT, "bat.png"), optimize=True)
    print("bat.png", img.size)


# Snow cap ---------------------------------------------------------------------------------------
CAP_H = 48          # height of the cap pictures
CAP_EDGE = 34       # row that sits on the window's top edge
CAP_END = 52        # width of each end piece (follows the window's rounded corner)
CAP_MID = 360       # width of the middle piece, which tiles
PAD = 4             # pixels of continuation around each piece (clean edges when scaled)


def cap_thickness(u):
    """Snow depth above the edge for the middle piece; periodic over CAP_MID."""
    t = u / CAP_MID * math.tau
    return 23 + 4.0 * math.sin(2 * t + 0.6) + 2.4 * math.sin(5 * t + 2.1) + 1.2 * math.sin(11 * t + 4.0)


def cap_render(width, top_fn, bottom_fn, drips, seed):
    """Render a cap piece at 4x: top_fn/bottom_fn give the snow's top and bottom rows per column."""
    W, H = width * SS, CAP_H * SS
    rng = random.Random(seed)
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    tops = []
    for X in range(W):
        x = (X + 0.5) / SS
        top, bot = top_fn(x), bottom_fn(x)
        tops.append(top)
        if bot > top:
            d.line((X, top * SS, X, bot * SS), fill=255)
    for (dx, w, ln) in drips:
        edge = bottom_fn(dx)
        d.ellipse(((dx - w / 2) * SS, (edge - 2) * SS, (dx + w / 2) * SS, (edge + ln) * SS), fill=255)
        d.polygon([((dx - w / 2) * SS, (edge - 1) * SS), ((dx + w / 2) * SS, (edge - 1) * SS), (dx * SS, (edge + ln * 0.6) * SS)], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(SS * 0.35))
    # snow colour: white on top, cool blue-grey shade underneath, faint glints
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    for Y in range(H):
        y = (Y + 0.5) / SS
        for X in range(W):
            top = tops[X]
            k = max(0.0, min(1.0, (y - top) / 28.0)) ** 1.4
            r, g, b = 251 - 58 * k, 253 - 42 * k, 255 - 20 * k
            if y - top < 2.2:
                r, g, b = 255, 255, 255
            px[X, Y] = (int(r), int(g), int(b), 255)
    glints = Image.new("L", (W, H), 0)
    gd = ImageDraw.Draw(glints)
    for _ in range(width // 3):
        x, y = rng.uniform(0, W), rng.uniform(0, H)
        r = rng.uniform(0.4, 0.9) * SS
        gd.ellipse((x - r, y - r, x + r, y + r), fill=rng.randint(120, 255))
    img = Image.composite(Image.new("RGBA", (W, H), (255, 255, 255, 255)), img, ImageChops.multiply(glints, mask))
    img.putalpha(mask)
    # soft shadow the snow casts on the window
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sh.putalpha(mask.point(lambda v: v * 70 // 255))
    sh = sh.filter(ImageFilter.GaussianBlur(SS * 1.6))
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.alpha_composite(sh, (0, int(2.5 * SS)))
    out.alpha_composite(img)
    return out.resize((width, CAP_H), Image.LANCZOS)


def snow_cap():
    """Pieces of a snow drift for the top edge: a left end, a middle that tiles, a right end."""
    r = 51.0  # the window's corner radius in cap pixels (18 px shown at 0.35 px per cap pixel)

    def edge(x):  # window edge row at column x of the left end (x = 0 is the outer side)
        if x >= r:
            return CAP_EDGE
        return CAP_EDGE + r - math.sqrt(max(0.0, r * r - (r - x) ** 2))

    t0 = cap_thickness(0)
    # middle piece with PAD columns of continuation on both sides
    mid_w = CAP_MID + 2 * PAD
    mid = cap_render(
        mid_w,
        lambda x: CAP_EDGE - cap_thickness((x - PAD) % CAP_MID),
        lambda x: CAP_EDGE + 2.2,
        [(PAD + 40, 7, 9), (PAD + 118, 5, 6), (PAD + 205, 8, 11), (PAD + 290, 6, 7)],
        seed=11,
    )

    # left end piece plus PAD columns of the middle's start
    def end_top(x):
        if x >= CAP_END:
            return CAP_EDGE - cap_thickness(x - CAP_END)
        if x < 18:
            return CAP_H + 10  # no snow where the corner drops away
        f = max(0.0, min(1.0, (x - 18) / (CAP_END - 18))) ** 0.55
        return edge(x) - (2.0 + (t0 - 2.0) * f)

    def end_bottom(x):
        if x >= CAP_END:
            return CAP_EDGE + 2.2
        return edge(x) + 2.2

    left = cap_render(CAP_END + PAD, end_top, end_bottom, [(CAP_END - 10, 5, 6)], seed=12)
    right = left.transpose(Image.FLIP_LEFT_RIGHT)
    return left, mid, right


# Atlas: every picture in one file, so a hub downloads one small image ----------------------------
# Keep in step with ATLAS and AtlasFile in src/Core/Seasonal.lua.
ATLAS_FILE = "atlas-3.png"
ATLAS = {
    "santa-hat": (4, 4, 128, 128),
    "holly": (140, 4, 128, 128),
    "pumpkin": (276, 4, 128, 128),
    "glow": (412, 4, 64, 64),
    "sparkle": (412, 72, 32, 32),
    "snowflake": (448, 72, 32, 32),
    "leaf": (412, 108, 32, 32),
    "heart": (448, 108, 32, 32),
    "web": (4, 140, 128, 128),
    "heart-bow": (140, 140, 128, 128),
    "hearts": (276, 140, 128, 128),
    "bat": (412, 144, 64, 40),
    "bulbs": (4, 276, BULB_W * 8, BULB_H),
    "cap-left": (4, 348, CAP_END, CAP_H),
    "cap-middle": (68 + PAD, 348, CAP_MID, CAP_H),
    "cap-right": (440 + PAD, 348, CAP_END, CAP_H),
}


def atlas():
    sheet = Image.new("RGBA", (512, 400), (0, 0, 0, 0))

    def put(name, img):
        x, y, w, h = ATLAS[name]
        sheet.alpha_composite(img.resize((w, h), Image.LANCZOS) if img.size != (w, h) else img, (x, y))

    for name in ("santa-hat", "holly", "bulbs", "glow", "sparkle", "snowflake", "pumpkin", "web",
                 "heart-bow", "hearts", "heart", "leaf", "bat"):
        put(name, Image.open(os.path.join(OUT, name + ".png")).convert("RGBA"))
    left, mid, right = snow_cap()
    sheet.alpha_composite(left, (ATLAS["cap-left"][0], ATLAS["cap-left"][1]))
    sheet.alpha_composite(mid, (ATLAS["cap-middle"][0] - PAD, ATLAS["cap-middle"][1]))
    sheet.alpha_composite(right, (ATLAS["cap-right"][0] - PAD, ATLAS["cap-right"][1]))
    # a new name whenever the art changes: players keep a cached copy of the old file
    sheet.save(os.path.join(OUT, ATLAS_FILE), optimize=True)
    print(ATLAS_FILE, sheet.size, os.path.getsize(os.path.join(OUT, ATLAS_FILE)), "bytes")


if __name__ == "__main__":
    santa_hat()
    holly()
    snowflake()
    bulbs()
    sparkle()
    glow()
    pumpkin()
    web()
    heart_bow()
    hearts()
    heart_small()
    leaf()
    bat()
    atlas()
