"""Build the phone model (EDM + DDS textures) from the user's OBJ and
Substance Painter textures.

usage: python3 -I tools/build_phone_model.py <Phone_Model dir> <mod dir> <ref Cockpit_SU-25.edm> <ref BC5 .dds> [--model-only]
  <Phone_Model dir>: Phone_1.obj and Texture/lambert*SG_*.tga
  <mod dir>: src/SavedGames/Mods/tech/SU25A_PHONE (writes Shapes/ and Textures/Model/)

The OBJ (Maya, 1 unit = 200 mm, screen facing +Z) was made to the phone of
0.2.0 - 0.5.2: 80 x 165 x 11 mm case, jaws, spine, ball, arm and clamp ring.
Its screen centre maps to the centre of the front glass of the page (phone
frame: x right, y up, z away from the pilot, 0 = screen plane), then the
base pose of Indicator/phone_geometry.lua places it in the cockpit-model
axes of Cockpit_SU-25.edm (x forward, y up, z right) - the same axes as a
MainPanel shape (RedK0d's FC3 click boxes line up with the FC3 cockpit in
them).

The EDM follows ED's own files read with tools/edm_io.py:
  - structure as barrels_cargo_dam.EDM (one model::Node, render nodes
    parented to it, positions in model axes, empty maps, tail [0, 0]);
  - material as "Su-25_cockpit_K-36" of Cockpit_SU-25.edm: def_material,
    vertex format position 4 / normal 3 / tangent 3 / binormal 3 / uv 2,
    diffuse in slot 0 and normal map in slot 1, same flags and uniforms;
  - tangent = dP/du and binormal = dP/dv of the EDM uv (v down), measured
    on the K-36 seat; triangles wound so that their face normal agrees with
    the vertex normals, as there.
Textures as ED's K-36 set: diffuse DXT1, normal map BC5U (X, Y), and a
<diffuse>_RoughMet DXT5 (R = 1 - roughness as in ED's file, G = roughness,
B = metallic) that DCS picks up by name; all 2048 with full mip chains.
Normal maps in DirectX convention (green = down the image), as ED's K-36
map: the slopes it encodes are curl-free that way and not the other
(median |curl| 0.0002 against 0.0078 over its smooth texels). Substance's
"Normal" export is used when it has relief; the user's are flat
(127, 127, 255), the baked detail is in "Normal_OpenGL" (green up), which
is taken with its green channel flipped.
The screen and glass groups are left out: the page draws the live screen
and the reflections there.
"""
import math, os, re, struct, subprocess, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import edm_io

SCALE = 200.0                    # mm per OBJ unit
SCREEN_GROUP, GLASS_GROUP = "screen", "glass"
PARTS = {                        # OBJ material -> EDM render node / texture base name
    "lambert4SG": "su25phone_case",     # case, jaws, spine
    "lambert5SG": "su25phone_mount",    # ball, arm, clamp ring, knob
}
TEXSET = {"lambert4SG": "lambert4SG", "lambert5SG": "lambert5SG"}


# ---------------------------------------------------------------- OBJ
def load_obj(path):
    V, VT, VN, F = [], [], [], []
    g = m = None
    for line in open(path, encoding="utf-8", errors="replace"):
        t = line.split()
        if not t:
            continue
        if t[0] == "v": V.append([float(x) for x in t[1:4]])
        elif t[0] == "vt": VT.append([float(x) for x in t[1:3]])
        elif t[0] == "vn": VN.append([float(x) for x in t[1:4]])
        elif t[0] == "g": g = " ".join(t[1:])
        elif t[0] == "usemtl": m = t[1]
        elif t[0] == "f":
            c = []
            for s in t[1:]:
                p = s.split("/")
                c.append((int(p[0]) - 1, int(p[1]) - 1 if len(p) > 1 and p[1] else -1,
                          int(p[2]) - 1 if len(p) > 2 and p[2] else -1))
            for k in range(1, len(c) - 1):
                F.append((g, m, c[0], c[k], c[k + 1]))
    return np.array(V), np.array(VT), np.array(VN), F


# ---------------------------------------------------------------- frames
def read_pose(mod):
    src = open(os.path.join(mod, "Cockpit/Scripts/Indicator/phone_geometry.lua"), encoding="utf-8").read()
    body = src[src.rindex("return {"):]
    pose = {k: float(v) for k, v in re.findall(r"(\w+)=(-?[\d.]+)", body)}
    assert pose["roll"] == 0 and pose["yaw"] == 0 and pose["scale"] == 1.0, pose
    return pose


def frames(V, F, pose):
    """OBJ point -> phone mm; phone mm -> model metres; OBJ direction -> model direction."""
    scr = sorted({i[0] for f in F if f[0] == SCREEN_GROUP for i in f[2:]})
    S = V[scr]
    x0 = (S[:, 0].min() + S[:, 0].max()) / 2
    y0 = (S[:, 1].min() + S[:, 1].max()) / 2
    z0 = S[:, 2].mean()
    a = math.radians(pose["pitch"])
    c, s = math.cos(a), math.sin(a)
    Rp = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])            # page: +y leans towards +z
    swap = np.array([[0, 0, 1], [0, 1, 0], [1, 0, 0.0]])         # indicator (x,y,z) -> model (z,y,x)
    flip = np.diag([1.0, 1.0, -1.0])                              # OBJ +z (towards the pilot) -> phone +z (away)
    anchor = np.array([pose["x"], pose["y"], pose["z"]])

    def obj_to_phone(P):
        return (np.asarray(P) - [x0, y0, z0]) @ flip.T * SCALE

    def phone_to_model(Pmm):
        ind = anchor + (np.asarray(Pmm) / 1000.0) @ Rp.T
        return ind @ swap.T

    D = swap @ Rp @ flip                                           # directions OBJ -> model
    assert np.linalg.det(D) > 0.999, "OBJ -> model must be a rotation"
    return obj_to_phone, phone_to_model, D, (x0, y0, z0)


# ---------------------------------------------------------------- mesh
def dedupe(V, faces):
    """Drop triangles that repeat one already listed (same three points; the OBJ's arm is in it twice
    with two uv layouts painted alike - only one copy can ever be seen)."""
    weld, out, seen = {}, [], set()
    def w(i):
        return weld.setdefault(tuple(np.round(V[i], 6)), len(weld))
    for f in faces:
        k = (f[0],) + tuple(sorted(w(c[0]) for c in f[2:]))
        if k in seen:
            continue
        seen.add(k); out.append(f)
    return out, len(faces) - len(out)


def build_part(V, VT, VN, F, mat, obj_to_phone, phone_to_model, D):
    faces = [f for f in F if f[1] == mat and f[0] not in (SCREEN_GROUP, GLASS_GROUP)]
    faces, removed = dedupe(V, faces)
    key_index, keys = {}, []
    tris = []
    for g, m, *corners in faces:
        t = []
        for k in corners:
            if k not in key_index:
                key_index[k] = len(keys); keys.append(k)
            t.append(key_index[k])
        tris.append(t)
    tris = np.array(tris, dtype=np.int64)
    vi = np.array([k[0] for k in keys]); ti = np.array([k[1] for k in keys]); ni = np.array([k[2] for k in keys])
    assert (ti >= 0).all() and (ni >= 0).all(), "every corner needs uv and normal"
    P = phone_to_model(obj_to_phone(V[vi]))
    N = VN[ni] @ D.T
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    UV = np.stack([VT[ti, 0], 1.0 - VT[ti, 1]], axis=1)          # EDM / DirectX: v grows downwards
    # winding: face normal along the vertex normals (as in ED's K-36 seat)
    a, b, c = P[tris[:, 0]], P[tris[:, 1]], P[tris[:, 2]]
    fn = np.cross(b - a, c - a)
    agree = np.einsum("ij,ij->i", fn, N[tris].mean(axis=1)) > 0
    flipped = int((~agree).sum())
    tris[~agree] = tris[~agree][:, [0, 2, 1]]
    # tangent frame: T = dP/du, B = dP/dv, accumulated per corner, then orthonormal to N
    a, b, c = P[tris[:, 0]], P[tris[:, 1]], P[tris[:, 2]]
    e1, e2 = b - a, c - a
    d1, d2 = UV[tris[:, 1]] - UV[tris[:, 0]], UV[tris[:, 2]] - UV[tris[:, 0]]
    det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1), 0)
    dPdu = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * inv[:, None]
    dPdv = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) * inv[:, None]
    area = np.linalg.norm(np.cross(e1, e2), axis=1)[:, None]
    def unit(x):
        n = np.linalg.norm(x, axis=1, keepdims=True)
        return np.where(n > 1e-20, x / np.maximum(n, 1e-20), 0)
    Tacc = np.zeros_like(P); Bacc = np.zeros_like(P)
    for k in range(3):
        np.add.at(Tacc, tris[:, k], unit(dPdu) * area)
        np.add.at(Bacc, tris[:, k], unit(dPdv) * area)
    T = Tacc - N * np.einsum("ij,ij->i", Tacc, N)[:, None]
    T = unit(T)
    bad = np.linalg.norm(T, axis=1) < 0.5
    if bad.any():                                                  # no usable uv gradient: any perpendicular
        helper = np.where(np.abs(N[:, 0:1]) < 0.9, [[1.0, 0, 0]], [[0, 1.0, 0]])
        T[bad] = unit(np.cross(N[bad], helper[bad]))
    B = Bacc - N * np.einsum("ij,ij->i", Bacc, N)[:, None] - T * np.einsum("ij,ij->i", Bacc, T)[:, None]
    B = unit(B)
    badb = np.linalg.norm(B, axis=1) < 0.5
    B[badb] = np.cross(N[badb], T[badb])
    data = np.concatenate([P, np.zeros((len(P), 1)), N, T, B, UV], axis=1).astype(np.float32)
    info = {"faces": len(tris), "verts": len(P), "flipped": flipped, "no_uv_gradient": int(bad.sum()), "duplicates_removed": removed}
    return data, tris.astype(np.int64), info


# ---------------------------------------------------------------- EDM
def material(ref, name, tex):
    """Copy of the reference material (key order, flags, uniforms) with our name and textures."""
    out = []
    for k, v in ref:
        if k == "NAME":
            v = name
        elif k == "TEXTURES":
            names = {0: tex, 1: tex + "_nrm"}
            v = [dict(t, name=names[t["index"]]) for t in v]
        out.append((k, v))
    return out


def read_click_grid(mod):
    """C.click of config.lua: column edges, top, cell, rows, depth (phone mm)."""
    src = open(os.path.join(mod, "Cockpit/Scripts/config.lua"), encoding="utf-8").read()
    m = re.search(r"C\.click=\{x=\{([^}]*)\},top=([-\d.]+),cell=([-\d.]+),rows=(\d+),depth=([-\d.]+),", src)
    xs = [float(v) for v in m.group(1).split(",")]
    return {"x": xs, "top": float(m.group(2)), "cell": float(m.group(3)), "rows": int(m.group(4)), "depth": float(m.group(5))}


def click_boxes(grid, pose):
    """Connector transforms of the click grid: box [-1, 1]^3 scaled to half a cell
    (as the FC3 cockpit's MFD button boxes that F-15C DL copies), its centre
    depth mm in front of the glass; cells numbered row by row from the top left."""
    a = math.radians(pose["pitch"])
    c, s = math.cos(a), math.sin(a)
    Rp = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    swap = np.array([[0, 0, 1], [0, 1, 0], [1, 0, 0.0]])
    anchor = np.array([pose["x"], pose["y"], pose["z"]])
    M = swap @ Rp                                                   # phone direction -> model
    ex, ey, ez = M[:, 0], M[:, 1], -M[:, 2]                         # ez towards the pilot: right-handed
    assert np.linalg.det(np.c_[ex, ey, ez]) > 0.999
    out = []
    xs, cols = grid["x"], len(grid["x"]) - 1
    for row in range(grid["rows"]):
        for col in range(cols):
            hx = (xs[col + 1] - xs[col]) / 2000.0
            hy = grid["cell"] / 2000.0
            hz = 1.0 / 1000.0
            cx = (xs[col] + xs[col + 1]) / 2
            cy = grid["top"] - (row + 0.5) * grid["cell"]
            ctr = (anchor + (np.array([cx, cy, -grid["depth"]]) / 1000.0) @ Rp.T) @ swap.T
            mat = np.eye(4)
            mat[:3, 0], mat[:3, 1], mat[:3, 2], mat[:3, 3] = ex * hx, ey * hy, ez * hz, ctr
            out.append(mat.T.ravel().tolist())                   # column-major, as EDM stores it
    return out


def edm_model(parts, ref_material, boxes=()):
    P = np.concatenate([d[:, 0:3] for _, d, _ in parts])
    lo, hi = P.min(0).tolist(), P.max(0).tolist()
    big = 3.4028234663852886e+38
    root = {"type": "model::RootNode", "name": "Scene Root", "version": 0,
            "props": [{"type": "model::Property<unsigned int>", "name": "__VERSION__", "value": 3}],
            "boxes": [lo, hi, lo, hi, [big] * 3, [-big] * 3],
            "materials": [material(ref_material, name, name) for name, _, _ in parts],
            "tail": [0, 0]}
    renders = []
    for i, (name, d, tris) in enumerate(parts):
        assert len(d) < 65536
        renders.append({"type": "model::RenderNode", "name": name, "version": 0, "props": [],
                        "unknown": 0, "material": i, "parents": [[0, -1]],
                        "vertices": {"count": len(d), "stride": d.shape[1], "data": d.ravel().tolist()},
                        "indices": {"kind": 1, "extra": 5, "data": tris.ravel().tolist()}})
    nodes = [{"type": "model::Node", "name": "", "version": 0, "props": []}]
    parents = [-1]
    connectors = []
    for n, mat in enumerate(boxes, 1):
        nodes.append({"type": "model::TransformNode", "name": "Connector Transform", "version": 0, "props": [],
                      "matrix": mat})
        parents.append(0)
        connectors.append({"type": "model::Connector", "name": "SU25PHONE-CLICK-%d" % n, "version": 0,
                           "props": [], "parent": len(nodes) - 1, "data": 0})
    objects = ([("CONNECTORS", connectors)] if connectors else []) + [("RENDER_NODES", renders)]
    return {"version": 10, "maps": [[], []], "root": root, "nodes": nodes, "parents": parents, "objects": objects}


# ---------------------------------------------------------------- textures
def bc4_blocks(ch):
    """ch: HxW uint8 (H, W multiples of 4) -> (H/4*W/4, 8) uint8 BC4 blocks."""
    h, w = ch.shape
    b = ch.reshape(h // 4, 4, w // 4, 4).transpose(0, 2, 1, 3).reshape(-1, 16).astype(np.int32)
    e0 = b.max(1); e1 = b.min(1)
    k = np.arange(8)
    w0 = np.array([7, 0, 6, 5, 4, 3, 2, 1]); w1 = np.array([0, 7, 1, 2, 3, 4, 5, 6])
    pal = (e0[:, None] * w0 + e1[:, None] * w1 + 3) // 7                 # palette for e0 > e1
    idx = np.abs(b[:, :, None] - pal[:, None, :]).argmin(2)              # (n, 16)
    idx[e0 == e1] = 0
    bits = np.zeros(len(b), dtype=np.uint64)
    for p in range(16):
        bits |= idx[:, p].astype(np.uint64) << np.uint64(3 * p)
    out = np.zeros((len(b), 8), np.uint8)
    out[:, 0] = e0; out[:, 1] = e1
    for j in range(6):
        out[:, 2 + j] = ((bits >> np.uint64(8 * j)) & np.uint64(255)).astype(np.uint8)
    return out


def mip_chain(img):
    """img: HxWxC float; box-filtered chain down to 1x1."""
    out = [img]
    while img.shape[0] > 1 or img.shape[1] > 1:
        h, w = img.shape[:2]
        img = img.reshape(max(1, h // 2), 2 if h > 1 else 1, max(1, w // 2), 2 if w > 1 else 1, -1).mean((1, 3))
        out.append(img)
    return out


def write_bc5(path, normal_rgb, ref_header):
    """normal_rgb: HxWx3 uint8 tangent-space normals; BC5U with mips, header as ED's 2048 normal maps."""
    n = normal_rgb.astype(np.float64) / 127.5 - 1.0
    chain = mip_chain(n)
    blobs = []
    for lv in chain:
        v = lv / np.maximum(np.linalg.norm(lv, axis=2, keepdims=True), 1e-6)   # renormalise each level
        q = np.clip(np.round((v[:, :, :2] + 1.0) * 127.5), 0, 255).astype(np.uint8)
        h, w = q.shape[:2]
        H, W = max(4, (h + 3) // 4 * 4), max(4, (w + 3) // 4 * 4)
        pad = np.zeros((H, W, 2), np.uint8); pad[:h, :w] = q
        if h < H: pad[h:, :w] = q[-1:, :, :]
        if w < W: pad[:, w:] = pad[:, w - 1:w]
        r, g = bc4_blocks(pad[:, :, 0]), bc4_blocks(pad[:, :, 1])
        blobs.append(np.concatenate([r, g], axis=1).tobytes())
    hdr = bytearray(ref_header)
    h, w = normal_rgb.shape[:2]
    struct.pack_into("<I", hdr, 12, h); struct.pack_into("<I", hdr, 16, w)
    struct.pack_into("<I", hdr, 20, len(blobs[0])); struct.pack_into("<I", hdr, 28, len(blobs))
    with open(path, "wb") as f:
        f.write(bytes(hdr)); f.write(b"".join(blobs))


def write_dxt(path, rgb_image, kind):
    tmp = path + ".png"
    rgb_image.save(tmp)
    subprocess.run(["convert", tmp, "-define", "dds:compression=" + kind, "-define", "dds:mipmaps=11",
                    "-define", "dds:cluster-fit=true", path], check=True)
    os.remove(tmp)


def dds_info(path):
    d = open(path, "rb").read(128)
    return {"h": struct.unpack_from("<I", d, 12)[0], "w": struct.unpack_from("<I", d, 16)[0],
            "mips": struct.unpack_from("<I", d, 28)[0], "fourcc": d[84:88].decode("latin1")}


def normal_map(prefix):
    """Tangent-space normal map in DCS's (DirectX) convention, and where it came from."""
    dx, gl = prefix + "Normal.tga", prefix + "Normal_OpenGL.tga"
    if os.path.exists(dx):
        d = np.asarray(Image.open(dx).convert("RGB"))
        if (d.reshape(-1, 3).std(axis=0) > 0.5).any() or not os.path.exists(gl):
            return d, "Normal"
    g = np.asarray(Image.open(gl).convert("RGB")).copy()
    g[:, :, 1] = 255 - g[:, :, 1]
    return g, "Normal_OpenGL, green flipped"


def textures(srcdir, outdir, ref_nrm_header):
    os.makedirs(outdir, exist_ok=True)
    report = {}
    for mat, base in PARTS.items():
        s = os.path.join(srcdir, TEXSET[mat] + "_")
        col = np.asarray(Image.open(s + "Base_color.tga").convert("RGB"), np.float64)
        ao = np.asarray(Image.open(s + "Mixed_AO.tga").convert("L"), np.float64) / 255.0
        dif = np.clip(col * ao[:, :, None], 0, 255).astype(np.uint8)
        write_dxt(os.path.join(outdir, base + ".dds"), Image.fromarray(dif, "RGB"), "dxt1")
        nrm, nsrc = normal_map(s)
        write_bc5(os.path.join(outdir, base + "_nrm.dds"), nrm, ref_nrm_header)
        rough = np.asarray(Image.open(s + "Roughness.tga").convert("L"))
        metal = np.asarray(Image.open(s + "Metallic.tga").convert("L"))
        rm = np.stack([255 - rough, rough, metal], axis=2).astype(np.uint8)
        write_dxt(os.path.join(outdir, base + "_RoughMet.dds"), Image.fromarray(rm, "RGB"), "dxt5")
        report[base] = {f: dds_info(os.path.join(outdir, base + f + ".dds")) for f in ("", "_nrm", "_RoughMet")}
        report[base]["normal source"] = nsrc
    return report


def main(src, mod, ref_edm, ref_nrm):
    V, VT, VN, F = load_obj(os.path.join(src, "Phone_1.obj"))
    pose = read_pose(mod)
    obj_to_phone, phone_to_model, D, origin = frames(V, F, pose)
    parts, infos = [], {}
    for mat, name in PARTS.items():
        d, tris, info = build_part(V, VT, VN, F, mat, obj_to_phone, phone_to_model, D)
        parts.append((name, d, tris)); infos[name] = info
    ref = edm_io.read(open(ref_edm, "rb").read())
    ref_mat = [m for m in ref["root"]["materials"] if dict(m)["NAME"] == "Su-25_cockpit_K-36"][0]
    boxes = click_boxes(read_click_grid(mod), pose)
    model = edm_model(parts, ref_mat, boxes)
    data = edm_io.write(model, strings=edm_io.new_strings(model))
    os.makedirs(os.path.join(mod, "Shapes"), exist_ok=True)
    out = os.path.join(mod, "Shapes", "SU25A_PHONE_MODEL.edm")
    open(out, "wb").write(data)
    back = edm_io.read(data)
    assert edm_io.write(back, strings=back["strings"]) == data and back["end"] == len(data)
    hdr = open(ref_nrm, "rb").read(128)
    # --model-only: keep the DDS textures (ImageMagick's DXT1 encoder is not bit-reproducible)
    tex = {} if "--model-only" in sys.argv else textures(os.path.join(src, "Texture"), os.path.join(mod, "Textures", "Model"), hdr)
    P = obj_to_phone(V)
    print("origin (OBJ units)", [round(x, 5) for x in origin], "screen plane z", round(origin[2], 5))
    print("phone frame mm: x %.1f..%.1f y %.1f..%.1f z %.1f..%.1f" % (P[:, 0].min(), P[:, 0].max(), P[:, 1].min(),
                                                                       P[:, 1].max(), P[:, 2].min(), P[:, 2].max()))
    for k, v in infos.items(): print(k, v)
    print(len(boxes), "click boxes (connectors SU25PHONE-CLICK-n)")
    print(out, len(data), "bytes; box", [round(x, 4) for x in model["root"]["boxes"][0]], [round(x, 4) for x in model["root"]["boxes"][1]])
    for k, v in tex.items(): print(k, v)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4])
