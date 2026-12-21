"""Checks of the 3D phone model in a package (0.6.0):
- Shapes/SU25A_PHONE_MODEL.edm reads and writes back byte for byte (tools/edm_io.py)
  and the independent reader (tools/edm_read.py) parses all of it to the same box;
- render nodes: stride 15 (position, normal, tangent, binormal, uv), unit normals,
  indices in range, every face wound the way its vertex normals point, all inside
  the box;
- every texture it names ships in Textures/Model as a 2048 DDS with a full mip
  chain and the right size (DXT1 colour, BC5 normal map), each colour map with
  its _RoughMet;
- the screen stays free: over the screen no face lies in front of the screen
  plane or within 0.3 mm behind it (the page is drawn depth-tested against the
  model and does not write depth).
usage: python3 -I model_check.py <Mods/tech/SU25A_PHONE>
"""
import json, math, os, re, struct, subprocess, sys, tempfile

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import edm_io  # noqa: E402

fails = 0


def check(name, ok, detail=""):
    global fails
    print(("PASS " if ok else "FAIL ") + name + (" (" + detail + ")" if detail else ""))
    fails += 0 if ok else 1


def dds(path):
    d = open(path, "rb").read()
    h, w, mips = struct.unpack_from("<I", d, 12)[0], struct.unpack_from("<I", d, 16)[0], struct.unpack_from("<I", d, 28)[0]
    fourcc = d[84:88].decode("ascii", "replace")
    per_block = {"DXT1": 8, "BC5U": 16, "ATI2": 16, "DXT5": 16}.get(fourcc)
    want = 128 + sum(max(1, (w >> i) // 4) * max(1, (h >> i) // 4) * per_block for i in range(mips)) if per_block else -1
    return {"magic": d[:4], "w": w, "h": h, "mips": mips, "fourcc": fourcc, "size": len(d), "want": want}


def main(mod):
    path = os.path.join(mod, "Shapes", "SU25A_PHONE_MODEL.edm")
    data = open(path, "rb").read()
    m = edm_io.read(data)
    check("EDM v10 reads to its end and writes back byte for byte",
          m["version"] == 10 and m["end"] == len(data) and edm_io.write(m, strings=m["strings"]) == data, "%d bytes" % len(data))
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "m.json")
        r = subprocess.run([sys.executable, "-I", os.path.join(ROOT, "tools", "edm_read.py"), path, out], capture_output=True, text=True)
        ok = r.returncode == 0 and ("parsed to %d of %d" % (len(data), len(data))) in r.stdout
        other = json.load(open(out)) if ok else {}
    box = m["root"]["boxes"][:2]
    check("independent reader parses all of it to the same box",
          ok and np.allclose(other["bb"], box) and len(other["render"]) == 2, r.stdout.strip().splitlines()[0] if r.stdout else r.stderr[-200:])
    mats = [dict(x) for x in m["root"]["materials"]]
    nodes = [n for cat, ns in m["objects"] if cat == "RENDER_NODES" for n in ns]
    check("two render nodes (case, mount) with their own def_material",
          [n["name"] for n in nodes] == ["su25phone_case", "su25phone_mount"]
          and [mats[n["material"]]["NAME"] for n in nodes] == ["su25phone_case", "su25phone_mount"]
          and all(x["MATERIAL_NAME"] == "def_material" and x["VERTEX_FORMAT"][:5] == [4, 3, 3, 3, 2] for x in mats))
    lo, hi = np.array(box[0]), np.array(box[1])
    bad = []
    allP, allT = [], []
    for n in nodes:
        v, ix = n["vertices"], n["indices"]
        A = np.array(v["data"], dtype=np.float64).reshape(v["count"], v["stride"])
        P, N, T, B = A[:, 0:3], A[:, 4:7], A[:, 7:10], A[:, 10:13]
        I = np.array(ix["data"]).reshape(-1, 3)
        if v["stride"] != 15: bad.append(n["name"] + " stride")
        if np.abs(np.linalg.norm(N, axis=1) - 1).max() > 1e-3: bad.append(n["name"] + " normals")
        if not np.isfinite(A).all(): bad.append(n["name"] + " not finite")
        if I.max() >= v["count"] or I.min() < 0: bad.append(n["name"] + " indices")
        if (P < lo - 1e-6).any() or (P > hi + 1e-6).any(): bad.append(n["name"] + " outside the box")
        fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
        vn = N[I].sum(axis=1)
        flipped = int(((fn * vn).sum(axis=1) < 0).sum())
        if flipped: bad.append("%s %d faces wound against their normals" % (n["name"], flipped))
        allP.append(P[I])
    check("geometry: stride 15, unit normals, indices in range, faces wound with their normals, inside the box",
          not bad, "; ".join(bad) or "%d faces" % sum(len(t) for t in allP))
    texdir = os.path.join(mod, "Textures", "Model")
    bad = []
    for x in mats:
        for t in x["TEXTURES"]:
            want = "BC5U" if t["index"] == 1 else "DXT1"
            names = [t["name"]] + ([t["name"] + "_RoughMet"] if t["index"] == 0 else [])
            for nm in names:
                f = os.path.join(texdir, nm + ".dds")
                if not os.path.isfile(f):
                    bad.append(nm + " missing"); continue
                i = dds(f)
                if i["magic"] != b"DDS " or (i["w"], i["h"], i["mips"]) != (2048, 2048, 12) or i["size"] != i["want"] \
                        or i["fourcc"] not in ((want,) if nm == t["name"] else ("DXT1", "DXT5")):
                    bad.append("%s %s" % (nm, i))
    check("textures: every name ships as a 2048 DDS, full mip chain, right size and format", not bad, "; ".join(bad) or
          ", ".join(sorted(os.listdir(texdir))))
    # screen: phone frame (mm, x right, y up, z away from the pilot, 0 = screen plane)
    geo = open(os.path.join(mod, "Cockpit/Scripts/Indicator/phone_geometry.lua"), encoding="utf-8").read()
    pose = {k: float(v) for k, v in re.findall(r"(\w+)=(-?[\d.]+)", geo[geo.rindex("return {"):])}
    cfg = open(os.path.join(mod, "Cockpit/Scripts/config.lua"), encoding="utf-8").read()
    sw, sh, sr = (float(v) for v in re.search(r"C\.screen=\{w=([\d.]+),h=([\d.]+),r=([\d.]+)\}", cfg).groups())
    a = math.radians(pose["pitch"])
    Rp = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    swap = np.array([[0, 0, 1], [0, 1, 0], [1, 0, 0.0]])
    anchor = np.array([pose["x"], pose["y"], pose["z"]])
    tris = np.concatenate(allP) @ swap                                      # model -> indicator
    tris = (tris - anchor) @ Rp * 1000.0                                     # indicator -> phone mm
    step, inset = 0.25, 0.3
    xs = np.arange(-sw / 2 + inset, sw / 2 - inset + 1e-9, step)
    ys = np.arange(-sh / 2 + inset, sh / 2 - inset + 1e-9, step)
    gx, gy = np.meshgrid(xs, ys)
    rr = sr - inset
    cx, cy = np.clip(np.abs(gx), 0, sw / 2 - sr) , np.clip(np.abs(gy), 0, sh / 2 - sr)
    inside = np.hypot(np.abs(gx) - cx, np.abs(gy) - cy) <= rr
    zmin = np.full(gx.shape, np.inf)
    for t in tris:
        x0, x1 = t[:, 0].min(), t[:, 0].max()
        y0, y1 = t[:, 1].min(), t[:, 1].max()
        if x1 < xs[0] or x0 > xs[-1] or y1 < ys[0] or y0 > ys[-1]:
            continue
        i0, i1 = np.searchsorted(xs, x0), np.searchsorted(xs, x1, side="right")
        j0, j1 = np.searchsorted(ys, y0), np.searchsorted(ys, y1, side="right")
        if i0 >= i1 or j0 >= j1:
            continue
        px, py = gx[j0:j1, i0:i1], gy[j0:j1, i0:i1]
        (ax, ay, az), (bx, by, bz), (qx, qy, qz) = t
        d = (by - qy) * (ax - qx) + (qx - bx) * (ay - qy)
        if abs(d) < 1e-12:
            continue
        l1 = ((by - qy) * (px - qx) + (qx - bx) * (py - qy)) / d
        l2 = ((qy - ay) * (px - qx) + (ax - qx) * (py - qy)) / d
        l3 = 1 - l1 - l2
        hit = (l1 >= -1e-9) & (l2 >= -1e-9) & (l3 >= -1e-9)
        z = l1 * az + l2 * bz + l3 * qz
        sub = zmin[j0:j1, i0:i1]
        sub[hit] = np.minimum(sub[hit], z[hit])
    over = zmin[inside]
    nearest = float(over[np.isfinite(over)].min()) if np.isfinite(over).any() else float("inf")
    check("screen free: no face in front of the screen or within 0.3 mm behind it", nearest > 0.3,
          "nearest face behind the screen %.2f mm; faces behind %.0f%% of %d sample points"
          % (nearest, 100.0 * np.isfinite(over).mean(), int(inside.sum())))
    # click boxes: connectors SU25PHONE-CLICK-n on the cells of cfg.click
    g = re.search(r"C\.click=\{x=\{([^}]*)\},top=([-\d.]+),cell=([-\d.]+),rows=(\d+),depth=([-\d.]+),", cfg)
    xs = [float(v) for v in g.group(1).split(",")]
    top, cell, rows, depth = float(g.group(2)), float(g.group(3)), int(g.group(4)), float(g.group(5))
    cols = len(xs) - 1
    conns = [n for cat, ns in m["objects"] if cat == "CONNECTORS" for n in ns]
    bad = []
    if len(conns) != cols * rows:
        bad.append("%d connectors" % len(conns))
    for c in conns:
        k = int(re.match(r"SU25PHONE-CLICK-(\d+)$", c["name"]).group(1))
        col, row = (k - 1) % cols, (k - 1) // cols
        node = m["nodes"][c["parent"]]
        A = np.array(node["matrix"]).reshape(4, 4).T                      # column-major
        ctr = ((A[:3, 3] @ swap) - anchor) @ Rp * 1000.0
        axes = np.array([((A[:3, i] @ swap) @ Rp) * 1000.0 for i in range(3)])
        want = [(xs[col] + xs[col + 1]) / 2, top - (row + 0.5) * cell, -depth]
        half = [(xs[col + 1] - xs[col]) / 2, cell / 2, 1.0]
        if node["type"] != "model::TransformNode" or m["parents"][c["parent"]] != 0 or not np.allclose(ctr, want, atol=1e-3) \
                or not np.allclose(np.abs(axes), np.diag(half), atol=1e-3) or np.linalg.det(A[:3, :3]) <= 0:
            bad.append(c["name"])
    check("click boxes: %d connectors SU25PHONE-CLICK-n on the cells of cfg.click, %.1f mm in front of the glass" % (cols * rows, depth),
          not bad, "; ".join(bad[:5]) or "x %s, rows %d x %.1f mm from y %.1f" % (xs, rows, cell, top))
    print("model checks: %d failed" % fails)
    return fails


if __name__ == "__main__":
    sys.exit(1 if main(sys.argv[1]) else 0)
