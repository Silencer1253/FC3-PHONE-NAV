"""Minimal reader for DCS .EDM v10 cockpit models: node tree, transforms,
connectors and render-node geometry (positions only). Read-only; used to
place the phone from the game's own cockpit model (Cockpit_SU-25.edm).
File layout as documented by the open-source Blender_ioEDM project
(github.com/ndevenish/Blender_ioEDM), checked against the Su-25A model: v10
has no byte before the root bounding box, and multi-parent render nodes keep
the index of each vertex's control node in the 4th position component.
usage: python3 -I edm_read.py model.edm out.json
"""
import json, math, struct, sys


class R:
    def __init__(self, data):
        self.d, self.p = data, 0
        self.strings = None

    def take(self, fmt):
        v = struct.unpack_from(fmt, self.d, self.p)
        self.p += struct.calcsize(fmt)
        return v

    def u8(self): return self.take("<B")[0]
    def u16(self): return self.take("<H")[0]
    def u32(self): return self.take("<I")[0]
    def i32(self): return self.take("<i")[0]
    def f32(self): return self.take("<f")[0]
    def f64(self): return self.take("<d")[0]
    def f32s(self, n): return self.take("<%df" % n)
    def f64s(self, n): return self.take("<%dd" % n)
    def u32s(self, n): return self.take("<%dI" % n)

    def s(self, lookup=True):
        if lookup:
            i = self.u32()
            return self.strings[i]
        n = self.u32()
        assert n < 400, ("string too long", n, self.p)
        v = self.d[self.p:self.p + n].decode("cp1251")
        self.p += n
        return v

    def mat(self):
        m = self.f64s(16)
        # osg column-major storage: m[col*4+row]; return row-major 4x4
        return [[m[c * 4 + r] for c in range(4)] for r in range(4)]


def read_value(r, t):
    if t == "unsigned int": return r.u32()
    if t == "float": return r.f32()
    if t == "osg::Vec2f": return r.f32s(2)
    if t == "osg::Vec3f": return r.f32s(3)
    if t == "osg::Vec3d": return r.f64s(3)
    raise ValueError("value type " + t)


def read_named(r):
    t = r.s()
    if t.startswith("model::Property<"):
        name = r.s()
        return ("prop", name, read_value(r, t[len("model::Property<"):-1]))
    if t.startswith("model::AnimatedProperty<"):
        vt = t[len("model::AnimatedProperty<"):-1]
        name = r.s(); arg = r.u32(); n = r.u32()
        keys = [(r.f64(), read_value(r, vt)) for _ in range(n)]
        return ("aprop", name, (arg, keys))
    fn = READERS.get(t)
    if not fn:
        raise ValueError("no reader for %s at %d" % (t, r.p))
    node = fn(r)
    node["type"] = t
    return node


def props(r):
    out = {}
    for _ in range(r.u32()):
        kind, name, val = read_named(r)
        out[name] = val if kind == "prop" else ("anim", val)
    return out


def base(r):
    return {"name": r.s(lookup=False), "version": r.u32(), "props": props(r)}


def mat_texture(r):
    idx = r.u32(); r.i32(); name = r.s(); r.u32s(4); r.f32s(16)
    return name


MAT = {
    "BLENDING": lambda r: r.u8(), "CULLING": lambda r: r.u8(), "DEPTH_BIAS": lambda r: r.u32(),
    "TEXTURE_COORDINATES_CHANNELS": lambda r: [r.i32() for _ in range(r.u32())],
    "MATERIAL_NAME": lambda r: r.s(), "NAME": lambda r: r.s(), "SHADOWS": lambda r: r.u8(),
    "VERTEX_FORMAT": lambda r: list(r.take("<%dB" % r.u32())),
    "UNIFORMS": props, "ANIMATED_UNIFORMS": lambda r: [read_named(r) for _ in range(r.u32())],
    "TEXTURES": lambda r: [mat_texture(r) for _ in range(r.u32())],
}


def material(r):
    m = {}
    for _ in range(r.u32()):
        k = r.s()
        m[k] = MAT[k](r)
    return m


def root(r):
    n = base(r)
    n["bbmin"] = r.f64s(3); n["bbmax"] = r.f64s(3)   # v10: no leading byte
    for _ in range(4): r.f64s(3)
    n["materials"] = [material(r) for _ in range(r.u32())]
    r.u32s(2)
    return n


def node(r): return base(r)


def transform(r):
    n = base(r); n["matrix"] = r.mat(); return n


def bone(r):
    n = base(r); n["matrix"] = r.mat(); r.mat(); return n


def arganim(r):
    n = base(r)
    n["matrix"] = r.mat()
    n["position"] = r.f64s(3)
    q1 = r.f64s(4); q2 = r.f64s(4)
    n["q1"], n["q2"] = q1, q2            # x, y, z, w
    n["scale"] = r.f64s(3)
    n["pos"] = []
    for _ in range(r.u32()):
        arg = r.u32(); cnt = r.u32()
        n["pos"].append((arg, [(r.f64(), r.f64s(3)) for _ in range(cnt)]))
    n["rot"] = []
    for _ in range(r.u32()):
        arg = r.u32(); cnt = r.u32()
        n["rot"].append((arg, [(r.f64(), r.f64s(4)) for _ in range(cnt)]))
    n["scl"] = []
    for _ in range(r.u32()):
        arg = r.u32(); cnt = r.u32()
        k1 = [(r.f64(), r.f64s(4)) for _ in range(cnt)]
        cnt2 = r.u32()
        k2 = [(r.f64(), r.f64s(3)) for _ in range(cnt2)]
        n["scl"].append((arg, k1, k2))
    return n


def argbone(r):
    n = arganim(r); n["bone"] = r.mat(); return n


def argvis(r):
    n = base(r)
    n["vis"] = []
    for _ in range(r.u32()):
        arg = r.u32(); cnt = r.u32()
        n["vis"].append((arg, [r.f64s(2) for _ in range(cnt)]))
    return n


def connector(r):
    n = base(r); n["parent"] = r.u32(); n["data"] = r.u32(); return n


def light(r):
    n = base(r); n["parent"] = r.u32(); r.u8(); n["lprops"] = props(r); r.u8(); return n


def parent_data(r):
    c = r.u32()
    if c == 1:
        return [(r.u32(), r.i32())]
    return [(r.u32(), r.i32(), r.i32()) for _ in range(c)]


def vertices(r):
    count = r.u32(); stride = r.u32()
    data = r.f32s(count * stride)
    return count, stride, data


def indices(r):
    t = r.u8(); n = r.u32(); r.u32()
    fmt = {0: "<%dB", 1: "<%dH", 2: "<%dI"}[t] % n
    return r.take(fmt)


def render(r):
    n = base(r)
    r.u32(); n["material"] = r.u32()
    n["parents"] = parent_data(r)
    n["count"], n["stride"], n["v"] = vertices(r)
    n["i"] = indices(r)
    return n


def skin(r):
    n = base(r)
    r.u32(); n["material"] = r.u32()
    n["bones"] = r.u32s(r.u32()); r.u32()
    n["count"], n["stride"], n["v"] = vertices(r)
    n["i"] = indices(r)
    return n


READERS = {
    "model::RootNode": root, "model::Node": node, "model::TransformNode": transform,
    "model::Bone": bone, "model::ArgAnimationNode": arganim, "model::ArgRotationNode": arganim,
    "model::ArgPositionNode": arganim, "model::ArgScaleNode": arganim, "model::ArgAnimatedBone": argbone,
    "model::ArgVisibilityNode": argvis, "model::Connector": connector, "model::LightNode": light,
    "model::RenderNode": render, "model::SkinNode": skin,
}


# ---- 4x4 helpers (row-major, column vectors)
def mmul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def ident():
    return [[1.0 if i == j else 0.0 for j in range(4)] for i in range(4)]


def trans(v):
    m = ident(); m[0][3], m[1][3], m[2][3] = v; return m


def quat(q):
    x, y, z, w = q
    return [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 0],
            [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 0],
            [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y), 0],
            [0, 0, 0, 1]]


def scale(s):
    m = ident(); m[0][0], m[1][1], m[2][2] = s; return m


def apply(m, p):
    return [m[i][0] * p[0] + m[i][1] * p[1] + m[i][2] * p[2] + m[i][3] for i in range(3)]


def main(path, out):
    data = open(path, "rb").read()
    r = R(data)
    assert data[:3] == b"EDM"
    r.p = 3
    version = r.u16()
    assert version == 10, version
    n = r.u32()
    r.strings = [x.decode("cp1251") for x in data[r.p:r.p + n].split(b"\0")]
    r.p += n
    for _ in range(2):
        for _ in range(r.u32()):
            r.s(); r.u32()
    rootnode = read_named(r)
    nodes = [read_named(r) for _ in range(r.u32())]
    parents = r.take("<%di" % len(nodes))
    objects = {}
    for _ in range(r.u32()):
        cat = r.s()
        objects[cat] = [read_named(r) for _ in range(r.u32())]
    print("parsed to", r.p, "of", len(data), "nodes", len(nodes), {k: len(v) for k, v in objects.items()})
    # node transforms (static, argument animations at their base pose)
    local = []
    for nd in nodes:
        t = nd["type"]
        if "matrix" in nd and t == "model::TransformNode":
            local.append(nd["matrix"])
        elif "q1" in nd:
            m = mmul(nd["matrix"], trans(nd["position"]))
            m = mmul(m, quat(nd["q1"]))
            m = mmul(m, scale(nd["scale"]))
            local.append(m)
        else:
            local.append(ident())
    world = [None] * len(nodes)
    for i in range(len(nodes)):
        chain, j = [], i
        while j is not None and j >= 0:
            chain.append(j)
            j = parents[j] if parents[j] != -1 and parents[j] != j else None
        m = ident()
        for k in reversed(chain):
            m = mmul(m, local[k])
        world[i] = m
    result = {"version": version, "bb": [rootnode["bbmin"], rootnode["bbmax"]], "nodes": [], "connectors": [], "render": []}
    for i, nd in enumerate(nodes):
        result["nodes"].append({"i": i, "name": nd["name"], "type": nd["type"], "parent": parents[i],
                                "origin": apply(world[i], (0, 0, 0))})
    for c in objects.get("CONNECTORS", []):
        m = world[c["parent"]]
        result["connectors"].append({"name": c["name"], "parent": c["parent"], "pos": apply(m, (0, 0, 0)),
                                     "x": apply(m, (1, 0, 0)), "y": apply(m, (0, 1, 0)), "z": apply(m, (0, 0, 1))})
    mats = rootnode["materials"]
    for rn in objects.get("RENDER_NODES", []):
        stride, v, idx = rn["stride"], rn["v"], rn["i"]
        pdata = rn.get("parents", [(0, -1)])
        start = 0
        for k, pd in enumerate(pdata):
            par = pd[0]
            end = pd[1] if len(pd) == 3 else len(idx)
            used = sorted(set(idx[start:end]))
            m = world[par] if par < len(world) else ident()
            pts = [apply(m, v[q * stride:q * stride + 3]) for q in used]
            tris = [idx[t] for t in range(start, end)]
            start = end
            if not pts:
                continue
            lo = [min(p[a] for p in pts) for a in range(3)]
            hi = [max(p[a] for p in pts) for a in range(3)]
            mat = mats[rn["material"]] if rn["material"] < len(mats) else {}
            result["render"].append({"name": rn["name"], "part": k, "parent": par, "parent_name": nodes[par]["name"] if par < len(nodes) else "?",
                                     "material": mat.get("NAME", "?"), "verts": len(pts), "min": lo, "max": hi,
                                     "pts": [p for p in pts] if len(pts) <= 4000 else None,
                                     "tris": tris if len(pts) <= 4000 else None, "index": used if len(pts) <= 4000 else None})
    json.dump(result, open(out, "w"))
    print("render parts", len(result["render"]), "connectors", len(result["connectors"]))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
