"""Render the phone inside the Su-25A cockpit model from a head position.

usage: python3 -I render3d.py elements.json params.json cockpit.npz out.png
           eye_x eye_y eye_z [look_x look_y look_z] [hfov] [width height] [title]

cockpit.npz: triangles of the cockpit model (tools/edm_mesh.py, built from
the game's Cockpit_SU-25.edm; not shipped). Coordinates: cockpit-model axes
(x forward, y up, z right); the indicator root (set_origin_to_cockpit_shape)
has x right, y up, z forward, i.e. indicator (x, y, z) = model (z, y, x).

As in the DCS GENERAL pass: the cockpit fills the depth buffer, indicator
elements are depth-tested against it without writing depth, in Add order.
Element transforms follow the page: init_pos, init_rot {roll, yaw, pitch}
(roll counter-clockwise, pitch leans +y towards +z), move/rotate
controllers, parameter_in_range. Everything that lies in the glass plane
(screen, map, text) comes from render.py in "plane" mode as one picture;
3D body slices (PH_3D_*) and the glass reflections (PH_GLASS_*) are drawn
here with their textures (material colour times texture).
"""
import json, math, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

SS = 2  # supersampling


def rot_roll(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.0]])


def rot_pitch(a):  # +y leans towards +z
    c, s = math.cos(a), math.sin(a)
    return np.array([[1.0, 0, 0], [0, c, -s], [0, s, c]])


def rot_yaw(a):    # +z towards +x (sign not verified in DCS; only used in pairs that cancel)
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1.0, 0], [-s, 0, c]])


class Tree:
    def __init__(self, elements, params):
        self.els = elements
        self.by = {e["name"]: e for e in elements}
        self.params = params
        self.cache = {}

    def p(self, e, i):
        v = self.params.get(e["element_params"][i], 0)
        return v if isinstance(v, (int, float)) else 0

    def local(self, e):
        pos = np.zeros(3)
        ip = e.get("init_pos")
        if ip:
            pos[:len(ip)] = ip
        R = np.eye(3)
        ir = e.get("init_rot")
        if ir:
            ir = list(ir) + [0, 0, 0]
            roll, yaw, pitch = (math.radians(ir[0]), math.radians(ir[1]), math.radians(ir[2]))
            R = rot_yaw(yaw) @ rot_pitch(pitch) @ rot_roll(roll)
        for c in e.get("controllers", []):
            k = c[0]
            if k == "parameter_in_range":
                v = self.params.get(e["element_params"][c[1]], 0)
                if not isinstance(v, (int, float)) or not (c[2] <= v <= c[3]):
                    return None
            elif k == "move_left_right_using_parameter":
                pos = pos + R @ np.array([self.p(e, c[1]) * c[2], 0, 0])
            elif k == "move_up_down_using_parameter":
                pos = pos + R @ np.array([0, self.p(e, c[1]) * c[2], 0])
            elif k == "rotate_using_parameter":
                R = R @ rot_roll(self.p(e, c[1]) * c[2])
        M = np.eye(4)
        M[:3, :3] = R
        M[:3, 3] = pos
        return M

    def world(self, e):
        n = e["name"]
        if n in self.cache:
            return self.cache[n]
        par = e.get("parent_element")
        lo = self.local(e)
        if lo is None:
            res = None
        elif par is None:
            res = lo
        else:
            pm = self.world(self.by[par])
            res = None if pm is None else pm @ lo
        self.cache[n] = res
        return res


def ind_to_model(P):
    """indicator (x right, y up, z forward) -> model (x forward, y up, z right)"""
    return np.stack([P[:, 2], P[:, 1], P[:, 0]], axis=1)


class Camera:
    def __init__(self, eye, look, hfov, w, h):
        self.eye = np.array(eye, float)
        f = np.array(look, float) - self.eye
        f /= np.linalg.norm(f)
        up = np.array([0, 1.0, 0])
        r = np.cross(f, up)
        r /= np.linalg.norm(r)
        u = np.cross(r, f)
        self.f, self.r, self.u = f, r, u
        self.w, self.h = w, h
        self.fpx = (w / 2) / math.tan(math.radians(hfov) / 2)

    def project(self, P):
        d = P - self.eye
        xc, yc, zc = d @ self.r, d @ self.u, d @ self.f
        with np.errstate(divide="ignore", invalid="ignore"):
            return self.w / 2 + self.fpx * xc / zc, self.h / 2 - self.fpx * yc / zc, zc


class Raster:
    def __init__(self, cam, bg=(36, 40, 46)):
        self.cam = cam
        self.z = np.full((cam.h, cam.w), np.inf)
        self.img = np.zeros((cam.h, cam.w, 3))
        self.img[:] = bg

    def tris(self, P, T, col, uv=None, tex=None, alpha=1.0, write=True, test=True, bias=0.0, tex_alpha=True):
        """col: (3,) colour or (m,3) per triangle (0..255). tex: (H,W,4) array; uv: (n,2)."""
        sx, sy, zc = self.cam.project(P)
        W, H = self.cam.w, self.cam.h
        per_tri = np.ndim(col) == 2
        for k, (a, b, c) in enumerate(T):
            if zc[a] < 0.02 or zc[b] < 0.02 or zc[c] < 0.02:
                continue
            x0, y0, x1, y1, x2, y2 = sx[a], sy[a], sx[b], sy[b], sx[c], sy[c]
            minx = max(int(math.floor(min(x0, x1, x2))), 0); maxx = min(int(math.ceil(max(x0, x1, x2))), W - 1)
            miny = max(int(math.floor(min(y0, y1, y2))), 0); maxy = min(int(math.ceil(max(y0, y1, y2))), H - 1)
            if minx > maxx or miny > maxy:
                continue
            den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
            if abs(den) < 1e-12:
                continue
            X, Y = np.meshgrid(np.arange(minx, maxx + 1) + 0.5, np.arange(miny, maxy + 1) + 0.5)
            w0 = ((y1 - y2) * (X - x2) + (x2 - x1) * (Y - y2)) / den
            w1 = ((y2 - y0) * (X - x2) + (x0 - x2) * (Y - y2)) / den
            w2 = 1 - w0 - w1
            m = (w0 >= -1e-7) & (w1 >= -1e-7) & (w2 >= -1e-7)
            if not m.any():
                continue
            iz = w0 / zc[a] + w1 / zc[b] + w2 / zc[c]
            z = 1.0 / iz
            sub = self.z[miny:maxy + 1, minx:maxx + 1]
            if test:
                m &= z - bias < sub
            if not m.any():
                continue
            colr = np.broadcast_to(np.asarray(col[k] if per_tri else col, float), m.shape + (3,))
            al = alpha
            if tex is not None:
                p0 = w0 / zc[a] / iz; p1 = w1 / zc[b] / iz; p2 = 1 - p0 - p1
                u = p0 * uv[a, 0] + p1 * uv[b, 0] + p2 * uv[c, 0]
                v = p0 * uv[a, 1] + p1 * uv[b, 1] + p2 * uv[c, 1]
                th, tw = tex.shape[:2]
                u = np.mod(u, 1.0); v = np.mod(v, 1.0)
                fu = np.clip(u * tw - 0.5, 0, tw - 1.001); fv = np.clip(v * th - 0.5, 0, th - 1.001)
                iu = fu.astype(int); iv = fv.astype(int); du = (fu - iu)[..., None]; dv = (fv - iv)[..., None]
                t = (tex[iv, iu].astype(float) * (1 - du) * (1 - dv) + tex[iv, iu + 1] * du * (1 - dv)
                     + tex[iv + 1, iu] * (1 - du) * dv + tex[iv + 1, iu + 1] * du * dv)
                colr = colr * t[..., :3] / 255.0
                if tex_alpha:
                    al = alpha * t[..., 3] / 255.0
            region = self.img[miny:maxy + 1, minx:maxx + 1]
            if np.ndim(al) == 0:
                if al >= 0.999:
                    region[m] = colr[m]
                else:
                    region[m] = region[m] * (1 - al) + colr[m] * al
            else:
                aa = al[m][..., None]
                region[m] = region[m] * (1 - aa) + colr[m] * aa
            if write:
                sub[m] = z[m]


import re
# parts not drawn: the pilot (new 2026-12 cockpit: pilot_SU25_FP_*), shadow-only
# meshes, and glass except the sight reflector (drawn faintly)
SKIP = re.compile(os.environ.get("PH_CPT_SKIP", r"pilot|_SHADOW|(?i:glass)|canopy-glass"))
REFLECTOR = {"su25-tex04_ILS_GLASS"}


def skipped(mat):
    return mat not in REFLECTOR and bool(SKIP.search(mat))


def cockpit_textured(R, d, texdir):
    """Diffuse textures of the cockpit (DDS from the game's texture archive), lit
    softly from above; used when PH_CPT_TEX points to the extracted textures."""
    P, T, part, UV, N = d["pos"], d["tri"], d["part"], d["uv"], d["nor"]
    mats, texs = d["part_mats"], d["part_tex"]
    files = {f.lower(): os.path.join(texdir, f) for f in os.listdir(texdir)}
    cache = {}

    def tex(name):
        if name not in cache:
            f = files.get(name.lower() + ".dds")
            cache[name] = np.asarray(Image.open(f).convert("RGBA")) if f else None
        return cache[name]
    a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    fn = np.cross(b - a, c - a)
    fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12
    cen = (a + b + c) / 3
    zc = (cen - R.cam.eye) @ R.cam.f
    L1 = np.array([0.25, 0.92, -0.2]); L1 /= np.linalg.norm(L1)
    view = R.cam.eye - cen
    view /= np.linalg.norm(view, axis=1, keepdims=True)
    lum = 0.42 + 0.40 * np.abs(fn @ L1) + 0.18 * np.abs(np.sum(fn * view, axis=1))
    glass = {"su25-canopy-glass", "su25-tex04_ILS_GLASS"}
    order = sorted(set(part.tolist()), key=lambda p: mats[p] in glass)
    for p in order:
        if skipped(mats[p]):
            continue
        sel = (part == p) & (zc > 0.02)
        if not sel.any():
            continue
        tname = texs[p].split(",")[0] if texs[p] else ""
        t = tex(tname) if tname else None
        col = np.repeat((lum[sel] * 255)[:, None], 3, axis=1)
        if mats[p] == "su25-tex04_ILS_GLASS":
            R.tris(P, T[sel], np.array([170, 190, 180.0]), alpha=0.07, write=False)
        elif t is not None:
            # cockpit diffuse maps keep other data in alpha: draw them opaque
            R.tris(P, T[sel], col, uv=UV, tex=t, tex_alpha=False)
        else:
            R.tris(P, T[sel], col * 0.45)


def cockpit(R, path):
    d = np.load(path)
    texdir = os.environ.get("PH_CPT_TEX")
    if texdir and os.path.isdir(texdir):
        return cockpit_textured(R, d, texdir)
    P, T, part = d["pos"], d["tri"], d["part"]
    mats = d["part_mats"]
    skip = {"pilot_Ka50_body"}
    glass = {"su25-canopy-glass", "su25-tex04_ILS_GLASS"}
    keep = np.array([not skipped(mats[p]) for p in part])
    T, part = T[keep], part[keep]
    a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    fn = np.cross(b - a, c - a)
    fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12
    cen = (a + b + c) / 3
    zc = (cen - R.cam.eye) @ R.cam.f
    # soft light from above (canopy) and from the head
    L1 = np.array([0.15, 0.95, -0.1]); L1 /= np.linalg.norm(L1)
    view = R.cam.eye - cen
    view /= np.linalg.norm(view, axis=1, keepdims=True)
    lum = 0.30 + 0.45 * np.abs(fn @ L1) + 0.25 * np.abs(np.sum(fn * view, axis=1))
    tint = {}
    palette = [(112, 120, 116), (104, 112, 110), (96, 104, 108), (118, 122, 118)]
    for i, m in enumerate(sorted(set(mats))):
        tint[m] = np.array(palette[i % len(palette)], float)
    tint["su25-tex04_ILS_GLASS"] = np.array([150, 205, 170.0])
    col = np.array([tint[mats[p]] for p in part]) * lum[:, None]
    solid = np.array([mats[p] not in glass for p in part])
    sel = (zc > 0.02) & solid
    R.tris(P, T[sel], col[sel])
    sel = (zc > 0.02) & ~solid & np.array([mats[p] == "su25-tex04_ILS_GLASS" for p in part])
    R.tris(P, T[sel], col[sel], alpha=0.25, write=False)


def phone_model(R, path, texdir):
    """The 3D phone model (Shapes/SU25A_PHONE_MODEL.edm, read with tools/edm_io.py) with its
    diffuse textures, lit like the cockpit; it writes depth, as the main panel shape does in DCS."""
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))
    import edm_io
    m = edm_io.read(open(path, "rb").read())
    mats = m["root"]["materials"]
    L1 = np.array([0.25, 0.92, -0.2]); L1 /= np.linalg.norm(L1)
    for cat, objs in m["objects"]:
        for n in objs:
            if n["type"] != "model::RenderNode":
                continue
            v = np.array(n["vertices"]["data"], float).reshape(-1, n["vertices"]["stride"])
            P, N, UV = v[:, 0:3], v[:, 4:7], v[:, 13:15]
            T = np.array(n["indices"]["data"]).reshape(-1, 3)
            tex_name = [t["name"] for t in dict(mats[n["material"]])["TEXTURES"] if t["index"] == 0][0]
            tex = np.asarray(Image.open(os.path.join(texdir, tex_name + ".dds")).convert("RGBA"))
            fn = N[T].mean(axis=1)
            fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12
            cen = P[T].mean(axis=1)
            view = R.cam.eye - cen
            view /= np.linalg.norm(view, axis=1, keepdims=True)
            facing = np.sum(fn * view, axis=1) > 0                     # back faces culled
            lum = 0.40 + 0.45 * np.clip(fn @ L1, 0, 1) + 0.20 * np.clip(np.sum(fn * view, axis=1), 0, 1)
            col = np.repeat((lum * 255)[:, None], 3, axis=1)
            R.tris(P, T[facing], col[facing], uv=UV, tex=tex, tex_alpha=False)


def load_tex(path, cache={}):
    if path not in cache:
        cache[path] = np.asarray(Image.open(path).convert("RGBA"), float)
    return cache[path]


def main(elements_path, params_path, npz, out, ex, ey, ez, lx=None, ly=None, lz=None, hfov="50", w="1000", h="760", title=""):
    elements = json.load(open(elements_path, encoding="utf-8"))
    params = json.load(open(params_path, encoding="utf-8"))
    tree = Tree(elements, params)
    plane = tree.world(tree.by["PH_PLANE"])
    if lx in (None, "auto"):
        centre = ind_to_model((plane @ np.array([0, 0, 0, 1.0]))[None, :3])[0]
        lx, ly, lz = centre
    W, H = int(w) * SS, int(h) * SS
    cam = Camera((float(ex), float(ey), float(ez)), (float(lx), float(ly), float(lz)), float(hfov), W, H)
    R = Raster(cam)
    if npz and os.path.exists(npz):
        cockpit(R, npz)
    edm = os.environ.get("PH_MODEL_EDM")
    if edm and os.path.exists(edm):
        phone_model(R, edm, os.environ.get("PH_MODEL_TEX", os.path.join(os.path.dirname(os.path.dirname(edm)), "Textures", "Model")))
    # picture of the glass plane (screen, map, text) from render.py
    here = os.path.dirname(os.path.abspath(__file__))
    plane_png = out + ".plane.png"
    px_mm = 14
    subprocess.run([sys.executable, "-I", os.path.join(here, "render.py"), elements_path, params_path, plane_png,
                    str(px_mm), "", "plane"], check=True, stdout=subprocess.DEVNULL)
    ptex = np.asarray(Image.open(plane_png).convert("RGBA"), float)
    os.remove(plane_png)
    plane_drawn = False
    under = set()
    drawn = 0
    for e in elements:
        n = e["name"]
        par = e.get("parent_element")
        if n == "PH_PLANE" or par in under:
            under.add(n)
        if n not in under or e["kind"] == "ceSimple":
            continue
        is3d = n.startswith("PH_3D_") or n.startswith("PH_GLASS_")
        if not is3d:
            if not plane_drawn and tree.world(e) is not None:
                # the whole glass-plane picture, once, at the first plane element
                q = np.array([[-0.040, 0.084, 0, 1], [0.040, 0.084, 0, 1], [0.040, -0.084, 0, 1], [-0.040, -0.084, 0, 1.0]])
                Pm = ind_to_model((plane @ q.T).T[:, :3])
                uv = np.array([[0, 0], [1, 0], [1, 1], [0, 1.0]])
                R.tris(Pm, np.array([[0, 1, 2], [0, 2, 3]]), (255, 255, 255), uv=uv, tex=ptex, write=False, bias=0.0005)
                plane_drawn = True
            continue
        M = tree.world(e)
        if M is None:
            continue
        V = np.array([[v[0], v[1], 0, 1.0] for v in e["vertices"]])
        Pm = ind_to_model((M @ V.T).T[:, :3])
        Tri = np.array(e["indices"]).reshape(-1, 3)
        col = np.array(e["color"][:3], float)
        alpha = e["color"][3] / 255.0
        if e["kind"] == "ceTexPoly":
            tex = load_tex(e["texture"])
            R.tris(Pm, Tri, col, uv=np.array(e["tex_coords"], float), tex=tex, alpha=alpha, write=False, bias=0.0005)
        else:
            R.tris(Pm, Tri, col, alpha=alpha, write=False, bias=0.0005)
        drawn += 1
    img = Image.fromarray(np.clip(R.img, 0, 255).astype(np.uint8)).resize((W // SS, H // SS), Image.LANCZOS)
    if title:
        f = ImageFont.truetype("/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf", 20)
        d = ImageDraw.Draw(img)
        d.rectangle([0, 0, img.width, 32], fill=(0, 0, 0))
        d.text((10, 6), title, font=f, fill=(235, 235, 235))
    img.save(out)
    print(f"{out}: {drawn} body pieces, eye {ex} {ey} {ez}")


if __name__ == "__main__":
    a = sys.argv[1:]
    main(*a)
