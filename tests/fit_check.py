"""Fit of the phone in the game's cockpit (needs sim/su25_cockpit.npz, made by
tools/edm_mesh.py from Mods/aircraft/Su-25A/Cockpit/Shape/Cockpit_Su-25.EDM):
- the clamp ring of the model sits on the lens tube of the gun camera (the
  tube is found in the cockpit mesh: a 13 mm cylinder near the ring);
- no part of the cockpit lies inside the case, and the back of the case keeps
  a gap to the sight body;
- seen from the default eye (connector head_cpt), nothing of the cockpit
  covers the screen.
usage: python3 -I fit_check.py <Mods/tech/SU25A_PHONE> <su25_cockpit.npz>
"""
import math, os, re, sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import edm_io  # noqa: E402

EYE = np.array([0.0952, 0.0336, 0.0])          # head_cpt of Cockpit_Su-25.EDM (2026-12)
fails = 0


def check(name, ok, detail=""):
    global fails
    print(("PASS " if ok else "FAIL ") + name + (" (" + detail + ")" if detail else ""))
    fails += 0 if ok else 1


def main(mod, npz):
    geo = open(os.path.join(mod, "Cockpit/Scripts/Indicator/phone_geometry.lua"), encoding="utf-8").read()
    pose = {k: float(v) for k, v in re.findall(r"(\w+)=(-?[\d.]+)", geo[geo.rindex("return {"):])}
    a = math.radians(pose["pitch"])
    Rp = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    swap = np.array([[0, 0, 1], [0, 1, 0], [1, 0, 0.0]])
    anchor = np.array([pose["x"], pose["y"], pose["z"]])
    to_phone = lambda P: ((np.asarray(P) @ swap) - anchor) @ Rp * 1000.0
    m = edm_io.read(open(os.path.join(mod, "Shapes", "SU25A_PHONE_MODEL.edm"), "rb").read())
    parts = {n["name"]: np.array(n["vertices"]["data"]).reshape(n["vertices"]["count"], -1)[:, :3]
             for cat, ns in m["objects"] if cat == "RENDER_NODES" for n in ns}
    d = np.load(npz, allow_pickle=True)
    P, N, T, part, mats = d["pos"], d["nor"], d["tri"], d["part"], d["part_mats"]
    keep = np.array([not ("pilot" in mats[p] or "SHADOW" in mats[p] or "glass" in mats[p].lower()) for p in part])
    T = T[keep]
    # ring: the model's clamp ring is built on cfg.phone.tube (centre and axis in the phone frame)
    cfg = open(os.path.join(mod, "Cockpit/Scripts/config.lua"), encoding="utf-8").read()
    t = re.search(r"tube=\{x=([-\d.]+),y=([-\d.]+),z=([-\d.]+),r=([-\d.]+),dir=\{([-\d.]+),([-\d.]+),([-\d.]+)\}", cfg)
    c_ring = np.array([float(t.group(i)) for i in (1, 2, 3)])
    ring_axis = np.array([float(t.group(i)) for i in (5, 6, 7)]); ring_axis /= np.linalg.norm(ring_axis)
    # tube: cockpit vertices within 45 mm of the ring centre whose normals are square to one
    # direction; centre of the 13 mm circle by normal voting
    V = to_phone(P)
    Nn = (np.asarray(N) @ swap) @ Rp
    Nn /= np.linalg.norm(Nn, axis=1, keepdims=True) + 1e-12
    used = np.zeros(len(V), bool); used[T.ravel()] = True
    near = used & (np.linalg.norm(V - c_ring, axis=1) < 45)
    Q, n = V[near], Nn[near]
    best = None
    rng = np.random.default_rng(1)
    dirs = rng.normal(size=(3000, 3)); dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
    for dv in dirs:
        s = np.abs(n @ dv) < 0.05
        if s.sum() < 30:
            continue
        e1 = np.cross(dv, [0.3, 1, 0.2]); e1 /= np.linalg.norm(e1); e2 = np.cross(dv, e1)
        nin = np.c_[n[s] @ e1, n[s] @ e2]; nin /= np.linalg.norm(nin, axis=1, keepdims=True) + 1e-9
        C = np.c_[(Q[s] - c_ring) @ e1, (Q[s] - c_ring) @ e2] - 13.0 * nin
        H, xe, ye = np.histogram2d(C[:, 0], C[:, 1], bins=45, range=[[-45, 45], [-45, 45]])
        k = np.unravel_index(H.argmax(), H.shape)
        if best is None or H.max() > best[0]:
            best = (H.max(), dv, c_ring + (xe[k[0]] + 1) * e1 + (ye[k[1]] + 1) * e2)
    _, axis, point = best
    # distance of the ring centre from the tube axis, and the angle between ring and tube axes
    off = np.linalg.norm(np.cross(c_ring - point, axis))
    tilt = math.degrees(math.acos(min(1.0, abs(ring_axis @ axis))))
    check("clamp ring on the gun-camera lens tube", off < 4.0 and tilt < 12.0,
          "ring centre %.1f mm from the tube axis, axes %.1f deg apart" % (off, tilt))
    Cc = V[T].mean(1)
    inside = (np.abs(Cc[:, 0]) < 40) & (np.abs(Cc[:, 1]) < 82.5) & (Cc[:, 2] > -4) & (Cc[:, 2] < 12)
    behind = (np.abs(Cc[:, 0]) < 40) & (np.abs(Cc[:, 1]) < 82.5) & (Cc[:, 2] >= 12)
    gap = float(Cc[behind, 2].min() - 11.0) if behind.any() else float("inf")
    check("nothing of the cockpit inside the case, a gap behind it", inside.sum() == 0 and gap > 5.0,
          "%d triangles inside, sight body %.1f mm behind the case" % (inside.sum(), gap))
    e = to_phone([EYE])[0]
    between = (Cc[:, 2] < -1) & (Cc[:, 2] > e[2])
    s = e[2] / (e[2] - Cc[between, 2])
    X = e[0] + (Cc[between, 0] - e[0]) * s; Y = e[1] + (Cc[between, 1] - e[1]) * s
    hidden = int(((np.abs(X) < 34) & (np.abs(Y) < 75)).sum())
    ang = math.degrees(math.acos(-e[2] / np.linalg.norm(e)))
    check("screen seen whole from the default eye (head_cpt)", hidden == 0,
          "%d cockpit triangles in front of it; view %.1f deg off the screen normal" % (hidden, ang))
    print("fit checks: %d failed" % fails)
    return fails


if __name__ == "__main__":
    sys.exit(1 if main(sys.argv[1], sys.argv[2]) else 0)
