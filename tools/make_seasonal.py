"""Draws VeltroxUI's holiday decorations (original artwork, MIT like the rest of the repo).

    python tools/make_seasonal.py

Writes assets/seasonal/: santa-hat.png, holly.png, snowflake.png, bulbs.png (five lit glass
bulbs side by side), glow.png and sparkle.png. Every shape is drawn at 4x size and scaled down,
which gives clean anti-aliased edges.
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
]
BULB_W, BULB_H = 40, 64


def bulbs():
    """Five C9 Christmas bulbs (socket + lit glass) in one strip, 40 x 64 each."""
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


if __name__ == "__main__":
    santa_hat()
    holly()
    snowflake()
    bulbs()
    sparkle()
    glow()
