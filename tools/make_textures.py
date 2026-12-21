"""Generate the phone textures (32-bit TGA) used by the cockpit page.

usage: python3 -I tools/make_textures.py <out_dir> [width]

su25phone_shell.tga  (1024 x 2048)  case / holder plastic: dark soft-touch
    black, lit from above, worn: edges and corners rubbed through to grey,
    scratches (more near the edges), grime where the jaws grip the case,
    sun-faded patches, paint chips and scratches on the arm, ball and clamp
    ring. Mapped planar on the phone: u = (x + 48) / 96, v = (146 - y) / 246
    (mm, phone plane, y up). Every slice samples the same picture, so the
    band within ~3.6 mm of the case outline is what shows on the sides.
su25phone_glass.tga  (1024 x 2048)  glass over the screen, white with low
    alpha: canopy reflection and glare as before, plus hairline scratches,
    wiping swirls, fingerprints and dust along the edge. Mapped on
    x -37.5..37.5, y -80..80 mm. Alpha stays <= 0.28 so the map stays readable.
Everything is drawn in millimetres, so the texture size can change (default
1024 x 2048, always 1:2). Details are at least ~0.15 mm wide: DCS shrinks
the phone a lot and thinner lines would only shimmer.
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw

RNG = np.random.default_rng(20261129)


def value_noise(h, w, cells_y, cells_x):
    """Smooth noise ~N(0,1): random grid of about cells_y x cells_x values, bicubic up to h x w."""
    g = RNG.standard_normal((max(2, int(round(cells_y))) + 1, max(2, int(round(cells_x))) + 1)).astype(np.float32)
    a = np.asarray(Image.fromarray(g, mode="F").resize((w, h), Image.BICUBIC))
    return (a - a.mean()) / (a.std() + 1e-6)


class Canvas:
    """Pixel grid over a rectangle of the phone plane, in mm."""
    def __init__(self, w, h, x0, ytop, width, height):
        self.w, self.h, self.x0, self.ytop, self.width, self.height = w, h, x0, ytop, width, height
        u = (np.arange(w) + 0.5) / w
        v = (np.arange(h) + 0.5) / h
        self.Y, self.X = np.meshgrid(ytop - v * height, x0 + u * width, indexing="ij")
        self.sx, self.sy = w / width, h / height       # px per mm

    def noise(self, mm):
        """Smooth noise with features about `mm` millimetres across."""
        return value_noise(self.h, self.w, self.height / mm, self.width / mm)

    def px(self, x, y, ss=1):
        return ((x - self.x0) * self.sx * ss, (self.ytop - y) * self.sy * ss)

    def lines(self, segs, ss=3):
        """Anti-aliased strokes: segs = [(x0, y0, x1, y1, width_mm, value 0..1)] -> float layer (max)."""
        img = Image.new("L", (self.w * ss, self.h * ss), 0)
        d = ImageDraw.Draw(img)
        for x0, y0, x1, y1, wmm, val in segs:
            wpx = max(1, int(round(wmm * (self.sx + self.sy) / 2 * ss)))
            d.line([self.px(x0, y0, ss), self.px(x1, y1, ss)], fill=int(255 * val), width=wpx)
        img = img.resize((self.w, self.h), Image.LANCZOS)
        return np.asarray(img, np.float32) / 255

    def arcs(self, arcs, ss=3):
        """arcs = [(cx, cy, r_mm, start_deg, end_deg, width_mm, value)] -> float layer."""
        img = Image.new("L", (self.w * ss, self.h * ss), 0)
        d = ImageDraw.Draw(img)
        for cx, cy, r, a0, a1, wmm, val in arcs:
            x0, y1 = self.px(cx - r, cy - r, ss)
            x1, y0 = self.px(cx + r, cy + r, ss)
            wpx = max(1, int(round(wmm * (self.sx + self.sy) / 2 * ss)))
            d.arc([x0, y0, x1, y1], a0, a1, fill=int(255 * val), width=wpx)
        img = img.resize((self.w, self.h), Image.LANCZOS)
        return np.asarray(img, np.float32) / 255


def sdf_rrect(X, Y, cx, cy, w, h, r):
    """Signed distance (mm) to a rounded rectangle, negative inside."""
    qx = np.abs(X - cx) - (w / 2 - r)
    qy = np.abs(Y - cy) - (h / 2 - r)
    out = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0))
    return out + np.minimum(np.maximum(qx, qy), 0) - r


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def save_tga(path, rgba):
    img = Image.fromarray(np.clip(np.round(rgba), 0, 255).astype(np.uint8), "RGBA")
    img.save(path, compression=None)


# Phone geometry (mm, phone plane), as in config.lua.
CASE = dict(w=80, h=165, r=11)
LIP = dict(w=73, h=158, r=8.6)
JAW = dict(w=32, h=8.8, lip=3.0)
BALL = (6.0, 95.6, 5.6)
TUBE = (37.5, 124.2)            # clamp ring centre (x, y)
RING = dict(w=12, r_out=17.0)
TUBE_DY = -0.146 / 0.988        # slope of the tube axis in the phone plane


def outline_point(f):
    """Point and unit tangent at fraction f of the case outline (counter-clockwise)."""
    hx, hy, R = CASE["w"] / 2 - CASE["r"], CASE["h"] / 2 - CASE["r"], CASE["r"]
    parts = [(2 * hy, "R"), (math.pi * R / 2, "TR"), (2 * hx, "T"), (math.pi * R / 2, "TL"),
             (2 * hy, "L"), (math.pi * R / 2, "BL"), (2 * hx, "B"), (math.pi * R / 2, "BR")]
    total = sum(p[0] for p in parts)
    s = (f % 1) * total
    for length, name in parts:
        if s <= length:
            t = s / length
            break
        s -= length
    if name == "R": return hx + R, -hy + 2 * hy * t, 0.0, 1.0
    if name == "T": return hx - 2 * hx * t, hy + R, -1.0, 0.0
    if name == "L": return -hx - R, hy - 2 * hy * t, 0.0, -1.0
    if name == "B": return -hx + 2 * hx * t, -hy - R, 1.0, 0.0
    a0 = {"TR": 0, "TL": math.pi / 2, "BL": math.pi, "BR": 1.5 * math.pi}[name] + t * math.pi / 2
    cx = hx if name in ("TR", "BR") else -hx
    cy = hy if name in ("TR", "TL") else -hy
    return cx + R * math.cos(a0), cy + R * math.sin(a0), -math.sin(a0), math.cos(a0)


def corner_bias(u):
    """Fraction of the outline near one of the four corner arcs."""
    hx, hy, R = CASE["w"] / 2 - CASE["r"], CASE["h"] / 2 - CASE["r"], CASE["r"]
    total = 4 * hy + 4 * hx + 2 * math.pi * R
    k = int(u * 4) % 4
    starts = [2 * hy, 2 * hy + math.pi * R / 2 + 2 * hx, 4 * hy + math.pi * R + 2 * hx,
              4 * hy + 1.5 * math.pi * R + 4 * hx]
    return (starts[k] + (u * 4 % 1) * math.pi * R / 2 + (RNG.random() - 0.5) * 6) / total


def random_segment_near(c, kind):
    """One scratch: position, direction, length by region."""
    r = RNG.random
    if kind == "edge":
        # a point on the case outline (uniform along it, a little more at the
        # corners), moved inwards 0..3.5 mm, mostly along the edge
        x, y, tx, ty = outline_point(r() if r() > 0.3 else corner_bias(r()))
        inward = r() ** 1.8 * 3.5
        x -= ty * inward          # inward normal of a counter-clockwise outline is (-ty, tx)
        y += tx * inward
        along = math.atan2(ty, tx)
        ang = along + (r() - 0.5) * 1.0 if r() < 0.75 else r() * math.pi
        length = 0.5 + r() ** 2.2 * 7
    elif kind == "jaw":
        side = 1 if r() < 0.5 else -1
        x = (r() - 0.5) * JAW["w"]
        y = side * (CASE["h"] / 2 - JAW["lip"] + r() * (JAW["h"] + JAW["lip"]))
        ang = (r() - 0.5) * 1.2 if r() < 0.7 else r() * math.pi
        length = 0.6 + r() ** 2 * 5
    elif kind == "arm":
        t = r()
        x = BALL[0] + (TUBE[0] - BALL[0]) * t + (r() - 0.5) * 6
        y = BALL[1] + (TUBE[1] - BALL[1]) * t + (r() - 0.5) * 6
        ang = math.atan2(TUBE[1] - BALL[1], TUBE[0] - BALL[0]) + (r() - 0.5) * 0.5
        length = 1 + r() * 6
    else:  # ring: around the tube = across the strip (vertical in the picture)
        x = TUBE[0] + (r() - 0.5) * RING["w"]
        y = TUBE[1] + (x - TUBE[0]) * TUBE_DY + (r() - 0.5) * 2 * RING["r_out"]
        ang = math.pi / 2 + (r() - 0.5) * 0.4
        length = 1 + r() * 7
    dx, dy = math.cos(ang) * length / 2, math.sin(ang) * length / 2
    return x - dx, y - dy, x + dx, y + dy


def shell(w=1024, h=2048):
    c = Canvas(w, h, -48, 146, 96, 246)
    X, Y = c.X, c.Y
    # light from above and a little from the left (as in 0.2.0 - 0.5.1)
    t = np.clip((Y + 88) / 178.0, 0, 1)
    lum = 0.62 + 0.38 * t ** 0.9
    lum += 0.04 * np.clip(-X / 48, -1, 1)
    lum += 0.10 * np.exp(-((Y - 76) / 9.0) ** 2) * (0.6 + 0.4 * np.clip(-X / 40, -1, 1))
    lum = np.where(Y > 92, 0.92 + 0.08 * np.exp(-((Y - 92) / 30.0) ** 2), lum)
    # surface: soft-touch grain, mottling, sun-faded patches (lighter, a little brown)
    lum = lum * (1 + 0.025 * c.noise(0.35) + 0.03 * c.noise(2.5) + 0.035 * c.noise(12))
    fade = np.clip(0.5 + 0.5 * c.noise(18), 0, 1) ** 2 * (0.4 + 0.6 * t)
    base = np.array([47, 49, 53], np.float32)
    faded = np.array([62, 60, 58], np.float32)
    col = (base[None, None] * (1 - 0.45 * fade[..., None]) + faded[None, None] * 0.45 * fade[..., None])
    col = col * lum[..., None]

    # edges and corners rubbed through: the band that shows on the sides
    d = sdf_rrect(X, Y, 0, 0, CASE["w"], CASE["h"], CASE["r"])
    edge = np.clip(1 - np.abs(d + 0.2) / 2.2, 0, 1)
    qx = np.abs(X) - (CASE["w"] / 2 - CASE["r"])
    qy = np.abs(Y) - (CASE["h"] / 2 - CASE["r"])
    corner = np.clip((np.minimum(qx, qy) + 7) / 7, 0, 1)
    raw = edge * (0.30 + 0.70 * corner) + 0.22 * c.noise(3) * edge + 0.14 * c.noise(0.7) * edge
    wear = 0.85 * smoothstep(0.40, 0.95, raw)
    # inner edge of the raised lip around the glass: lighter rubbing
    d2 = sdf_rrect(X, Y, 0, 0, LIP["w"], LIP["h"], LIP["r"])
    lip = np.clip(1 - np.abs(d2 - 0.35) / 0.9, 0, 1) * (d < 0)
    wear = np.maximum(wear, 0.45 * smoothstep(0.35, 0.95, lip * (0.55 + 0.45 * c.noise(2.5))))
    # jaws: tips and lips rubbed where the phone is pushed in and out
    for side in (1, -1):
        cy = side * (CASE["h"] / 2 - JAW["lip"] + (JAW["h"] + JAW["lip"]) / 2)
        dj = sdf_rrect(X, Y, 0, cy, JAW["w"], JAW["h"] + JAW["lip"], 2.2)
        tip = np.clip(1 - np.abs(dj + 0.15) / 1.2, 0, 1)
        lipside = np.clip(1 - np.abs(Y - side * (CASE["h"] / 2 - JAW["lip"])) / 1.0, 0, 1) * (np.abs(X) < JAW["w"] / 2)
        wear = np.maximum(wear, 0.8 * smoothstep(0.45, 0.95, np.maximum(tip, lipside) * (0.55 + 0.45 * c.noise(2))))
    worn = np.array([80, 80, 83], np.float32) * (0.85 + 0.15 * t)[..., None]
    col = col * (1 - 0.75 * wear[..., None]) + worn * 0.75 * wear[..., None]

    # grime: dark brown in the corners where the jaws grip the case, and in the lip corners
    grime = np.zeros_like(X)
    for side in (1, -1):
        yy = side * (CASE["h"] / 2 - JAW["lip"])
        for sx in (1, -1):
            gx, gy = sx * JAW["w"] / 2, yy
            grime += np.exp(-(((X - gx) / 1.6) ** 2 + ((Y - gy) / 1.6) ** 2))
        grime += 0.5 * np.exp(-((Y - yy) / 0.6) ** 2) * (np.abs(X) < JAW["w"] / 2)
    lipc = np.clip(1 - np.abs(d2 + 0.0) / 1.2, 0, 1) * np.clip((np.minimum(np.abs(X) - (LIP["w"] / 2 - LIP["r"]),
                                                                np.abs(Y) - (LIP["h"] / 2 - LIP["r"])) + 3) / 3, 0, 1)
    grime += 0.6 * lipc
    grime = np.clip(grime * (0.6 + 0.6 * c.noise(0.8)), 0, 1) * 0.55
    dirt = np.array([24, 21, 17], np.float32)
    col = col * (1 - grime[..., None]) + dirt * grime[..., None]

    # holder hardware above the case: paint chips on the arm, ball and clamp ring
    hw = smoothstep(91, 94, Y)
    chips = smoothstep(2.5, 3.0, c.noise(0.7) + 0.5 * c.noise(4)) * hw
    ball = np.hypot(X - BALL[0], Y - BALL[1])
    chips = np.maximum(chips, 0.6 * smoothstep(0.6, 1.0, (1 - ball / BALL[2]) * (Y > BALL[1] + 1) * (0.6 + 0.5 * c.noise(1.5))))
    metal = np.array([104, 103, 101], np.float32)
    col = col * (1 - 0.7 * chips[..., None]) + metal * 0.7 * chips[..., None]

    # scratches: light, more near the edges and on the hardware
    segs = []
    for kind, n in (("edge", 380), ("jaw", 90), ("arm", 70), ("ring", 60)):
        for _ in range(n):
            x0, y0, x1, y1 = random_segment_near(c, kind)
            segs.append((x0, y0, x1, y1, 0.13 + RNG.random() * 0.15, 0.2 + RNG.random() ** 1.5 * 0.8))
    # a few long ones across the front rim
    for _ in range(12):
        x = (RNG.random() - 0.5) * CASE["w"]
        y = (RNG.random() - 0.5) * CASE["h"]
        a = RNG.random() * math.pi
        L = 6 + RNG.random() * 14
        segs.append((x, y, x + math.cos(a) * L, y + math.sin(a) * L, 0.14, 0.2 + RNG.random() * 0.25))
    s = c.lines(segs) * (0.7 + 0.3 * np.clip(c.noise(0.6), -1, 1))
    scratch = np.array([112, 112, 116], np.float32)
    k = (0.5 * s)[..., None]
    col = col * (1 - k) + scratch * k

    # dust specks (light, sparse), mostly on the rim and the jaws
    dots = []
    for _ in range(500):
        x = (RNG.random() - 0.5) * 96
        y = 146 - RNG.random() * 246
        r = 0.06 + RNG.random() ** 3 * 0.18
        dots.append((x - r, y, x + r, y, 2 * r, 0.4 + 0.6 * RNG.random()))
    dust = c.lines(dots) * np.clip(0.4 + edge + 0.5 * hw, 0, 1)
    col = col * (1 - 0.25 * dust[..., None]) + np.array([110, 106, 100], np.float32) * 0.35 * dust[..., None]

    a = np.full((h, w, 1), 255, np.float32)
    return np.concatenate([col, a], axis=2)


def glass(w=1024, h=2048):
    c = Canvas(w, h, -37.5, 80, 75, 160)
    XX, YY = c.X, c.Y
    a = np.zeros((h, w), np.float32)
    # canopy reflected in the upper part, a soft diagonal glare band (as before)
    a += 0.07 * np.clip((YY - 5) / 74, 0, 1) ** 1.6
    dd = (XX * 0.55 + YY * 0.84 - 32) / 7.5
    a += 0.075 * np.exp(-dd * dd) * np.clip((YY + 40) / 60, 0, 1)
    d2 = (XX * 0.55 + YY * 0.84 - 50) / 2.2
    a += 0.035 * np.exp(-d2 * d2) * np.clip((YY + 10) / 50, 0, 1)
    a *= np.clip(1 + 0.25 * c.noise(6), 0.5, 1.5)
    # greasy smudges and fingerprints (ridges ~0.5 mm apart)
    for cx, cy, r, s in ((16, -42, 9, 0.055), (-14, -58, 7, 0.045), (9, 18, 7, 0.035),
                         (-20, 46, 6, 0.035), (24, 64, 5, 0.03), (-26, -8, 6, 0.03)):
        rr = np.sqrt(((XX - cx) / r) ** 2 + ((YY - cy) / (r * 1.3)) ** 2)
        blob = np.exp(-rr ** 2 * 1.6)
        ridges = 0.55 + 0.45 * np.sin(rr * r * 2 * math.pi / 0.5 + 3.0 * c.noise(2) + 1.5 * c.noise(0.8))
        a += s * blob * ridges
    a += 0.018 * np.clip(c.noise(9), 0, None) * np.clip(-YY / 80 + 0.3, 0, 1)      # haze, lower half
    # wiping swirls (wide shallow arcs) and hairline scratches
    arcs = []
    for _ in range(45):
        r = 8 + RNG.random() * 30
        cx = (RNG.random() - 0.5) * 75
        cy = (RNG.random() - 0.5) * 160
        a0 = RNG.random() * 360
        arcs.append((cx, cy, r, a0, a0 + 15 + RNG.random() * 45, 0.12, 0.5 + 0.5 * RNG.random()))
    a += 0.05 * c.arcs(arcs)
    segs = []
    for i in range(90):
        x = (RNG.random() - 0.5) * 75
        y = (RNG.random() - 0.5) * 160
        ang = RNG.random() * math.pi
        L = (8 + RNG.random() * 22) if i < 4 else (0.8 + RNG.random() ** 2.5 * 7)
        segs.append((x, y, x + math.cos(ang) * L, y + math.sin(ang) * L, 0.1 + RNG.random() * 0.06,
                     (0.35 if i < 4 else 0.4 + 0.6 * RNG.random())))
    a += 0.12 * c.lines(segs)
    # dust and grime along the border of the glass (corners most)
    dg = sdf_rrect(XX, YY, 0, 0, 75, 160, 9.5)
    border = np.clip(1 - np.abs(dg) / 2.0, 0, 1) ** 2
    a += 0.10 * border * np.clip(0.5 + 0.6 * c.noise(1.0), 0, 1)
    a = np.clip(a, 0, 0.28)
    rgb = np.full((h, w, 3), 255, np.float32)
    rgb[..., 2] = 250
    return np.concatenate([rgb, (a * 255)[..., None]], axis=2)


def main(out, w=1024):
    os.makedirs(out, exist_ok=True)
    save_tga(os.path.join(out, "su25phone_shell.tga"), shell(w, 2 * w))
    save_tga(os.path.join(out, "su25phone_glass.tga"), glass(w, 2 * w))
    for name in ("su25phone_shell.tga", "su25phone_glass.tga"):
        p = os.path.join(out, name)
        hdr = open(p, "rb").read(18)
        print(name, os.path.getsize(p), "bytes, type", hdr[2], "bpp", hdr[16], "desc 0x%02x" % hdr[17],
              "size", hdr[12] | hdr[13] << 8, "x", hdr[14] | hdr[15] << 8)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "build/textures", int(sys.argv[2]) if len(sys.argv) > 2 else 1024)
