"""Lossless reader and writer for DCS .EDM v10 files (static and animated
nodes, render/skin nodes, connectors, lights, materials).

Layout as in tools/edm_read.py (from the open-source Blender_ioEDM notes,
checked against Cockpit_SU-25.edm). Every field is kept, so
write(read(data)) == data; tests/check_edm.py verifies that on reference
files before any model of ours is written with the same code.

A model is a dict:
  version, strings (list, table order), maps (two lists of (str, u32)),
  root (node), nodes (list), parents (list of int), objects (list of
  (category, [node...])).
A node is a dict with "type" and the fields of that type.
usage: python3 -I edm_io.py check <file.edm>...
"""
import struct, sys


class Reader:
    def __init__(self, data):
        self.d, self.p = data, 0
        self.strings = []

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

    def sref(self): return self.strings[self.u32()]

    def sinline(self):
        n = self.u32()
        v = self.d[self.p:self.p + n]
        self.p += n
        return v.decode("cp1251")


class Writer:
    def __init__(self, strings):
        self.out = []
        self.index = {s: i for i, s in enumerate(strings)}

    def put(self, fmt, *v): self.out.append(struct.pack(fmt, *v))
    def u8(self, v): self.put("<B", v)
    def u16(self, v): self.put("<H", v)
    def u32(self, v): self.put("<I", v)
    def i32(self, v): self.put("<i", v)
    def f32(self, v): self.put("<f", v)
    def f64(self, v): self.put("<d", v)
    def sref(self, s): self.u32(self.index[s])

    def sinline(self, s):
        b = s.encode("cp1251")
        self.u32(len(b))
        self.out.append(b)

    def data(self): return b"".join(self.out)


# ---- values of properties
VALUE = {
    "unsigned int": ("<I", 1), "float": ("<f", 1), "osg::Vec2f": ("<2f", 2),
    "osg::Vec3f": ("<3f", 3), "osg::Vec3d": ("<3d", 3), "osg::Vec4f": ("<4f", 4),
}


def r_value(r, t):
    fmt, n = VALUE[t]
    v = r.take(fmt)
    return v[0] if n == 1 else list(v)


def w_value(w, t, v):
    fmt, n = VALUE[t]
    if n == 1: w.put(fmt, v)
    else: w.put(fmt, *v)


# ---- generic named objects
def r_named(r):
    t = r.sref()
    if t.startswith("model::Property<"):
        vt = t[len("model::Property<"):-1]
        return {"type": t, "name": r.sref(), "value": r_value(r, vt)}
    if t.startswith("model::AnimatedProperty<"):
        vt = t[len("model::AnimatedProperty<"):-1]
        name = r.sref(); arg = r.u32(); n = r.u32()
        keys = [(r.f64(), r_value(r, vt)) for _ in range(n)]
        return {"type": t, "name": name, "arg": arg, "keys": keys}
    fn = R_NODES.get(t)
    if not fn:
        raise ValueError("no reader for %s at %d" % (t, r.p))
    n = {"type": t}
    fn(r, n)
    return n


def w_named(w, n):
    t = n["type"]
    w.sref(t)
    if t.startswith("model::Property<"):
        w.sref(n["name"]); w_value(w, t[len("model::Property<"):-1], n["value"]); return
    if t.startswith("model::AnimatedProperty<"):
        vt = t[len("model::AnimatedProperty<"):-1]
        w.sref(n["name"]); w.u32(n["arg"]); w.u32(len(n["keys"]))
        for f, v in n["keys"]:
            w.f64(f); w_value(w, vt, v)
        return
    W_NODES[t](w, n)


def r_props(r): return [r_named(r) for _ in range(r.u32())]


def w_props(w, props):
    w.u32(len(props))
    for p in props: w_named(w, p)


def r_base(r, n):
    n["name"] = r.sinline(); n["version"] = r.u32(); n["props"] = r_props(r)


def w_base(w, n):
    w.sinline(n["name"]); w.u32(n["version"]); w_props(w, n["props"])


def r_mat44(r): return list(r.take("<16d"))
def w_mat44(w, m): w.put("<16d", *m)


# ---- materials
def r_texture(r):
    return {"index": r.u32(), "unknown": r.i32(), "name": r.sref(), "flags": list(r.take("<4I")),
            "matrix": list(r.take("<16f"))}


def w_texture(w, t):
    w.u32(t["index"]); w.i32(t["unknown"]); w.sref(t["name"]); w.put("<4I", *t["flags"]); w.put("<16f", *t["matrix"])


MAT_R = {
    "BLENDING": lambda r: r.u8(), "CULLING": lambda r: r.u8(), "DEPTH_BIAS": lambda r: r.u32(),
    "TEXTURE_COORDINATES_CHANNELS": lambda r: [r.i32() for _ in range(r.u32())],
    "MATERIAL_NAME": lambda r: r.sref(), "NAME": lambda r: r.sref(), "SHADOWS": lambda r: r.u8(),
    "VERTEX_FORMAT": lambda r: list(r.take("<%dB" % r.u32())),
    "UNIFORMS": r_props, "ANIMATED_UNIFORMS": r_props,
    "TEXTURES": lambda r: [r_texture(r) for _ in range(r.u32())],
}


def _w_list_i32(w, v):
    w.u32(len(v))
    for x in v: w.i32(x)


def _w_vf(w, v):
    w.u32(len(v)); w.put("<%dB" % len(v), *v)


def _w_textures(w, v):
    w.u32(len(v))
    for t in v: w_texture(w, t)


MAT_W = {
    "BLENDING": lambda w, v: w.u8(v), "CULLING": lambda w, v: w.u8(v), "DEPTH_BIAS": lambda w, v: w.u32(v),
    "TEXTURE_COORDINATES_CHANNELS": _w_list_i32, "MATERIAL_NAME": lambda w, v: w.sref(v),
    "NAME": lambda w, v: w.sref(v), "SHADOWS": lambda w, v: w.u8(v), "VERTEX_FORMAT": _w_vf,
    "UNIFORMS": w_props, "ANIMATED_UNIFORMS": w_props, "TEXTURES": _w_textures,
}


def r_material(r):
    m = []
    for _ in range(r.u32()):
        k = r.sref()
        m.append((k, MAT_R[k](r)))
    return m


def w_material(w, m):
    w.u32(len(m))
    for k, v in m:
        w.sref(k); MAT_W[k](w, v)


# ---- node types
def r_root(r, n):
    r_base(r, n)
    n["boxes"] = [list(r.take("<3d")) for _ in range(6)]   # bbox min, max, then two more boxes
    n["materials"] = [r_material(r) for _ in range(r.u32())]
    n["tail"] = list(r.take("<2I"))


def w_root(w, n):
    w_base(w, n)
    for b in n["boxes"]: w.put("<3d", *b)
    w.u32(len(n["materials"]))
    for m in n["materials"]: w_material(w, m)
    w.put("<2I", *n["tail"])


def r_node(r, n): r_base(r, n)
def w_node(w, n): w_base(w, n)


def r_transform(r, n): r_base(r, n); n["matrix"] = r_mat44(r)
def w_transform(w, n): w_base(w, n); w_mat44(w, n["matrix"])


def r_bone(r, n): r_base(r, n); n["matrix"] = r_mat44(r); n["inverse"] = r_mat44(r)
def w_bone(w, n): w_base(w, n); w_mat44(w, n["matrix"]); w_mat44(w, n["inverse"])


def r_arganim(r, n):
    r_base(r, n)
    n["matrix"] = r_mat44(r)
    n["position"] = list(r.take("<3d"))
    n["q1"] = list(r.take("<4d")); n["q2"] = list(r.take("<4d"))
    n["scale"] = list(r.take("<3d"))
    n["pos"] = []
    for _ in range(r.u32()):
        arg = r.u32(); cnt = r.u32()
        n["pos"].append((arg, [(r.f64(), list(r.take("<3d"))) for _ in range(cnt)]))
    n["rot"] = []
    for _ in range(r.u32()):
        arg = r.u32(); cnt = r.u32()
        n["rot"].append((arg, [(r.f64(), list(r.take("<4d"))) for _ in range(cnt)]))
    n["scl"] = []
    for _ in range(r.u32()):
        arg = r.u32(); cnt = r.u32()
        k1 = [(r.f64(), list(r.take("<4d"))) for _ in range(cnt)]
        cnt2 = r.u32()
        k2 = [(r.f64(), list(r.take("<3d"))) for _ in range(cnt2)]
        n["scl"].append((arg, k1, k2))


def w_arganim(w, n):
    w_base(w, n)
    w_mat44(w, n["matrix"])
    w.put("<3d", *n["position"]); w.put("<4d", *n["q1"]); w.put("<4d", *n["q2"]); w.put("<3d", *n["scale"])
    w.u32(len(n["pos"]))
    for arg, keys in n["pos"]:
        w.u32(arg); w.u32(len(keys))
        for f, v in keys: w.f64(f); w.put("<3d", *v)
    w.u32(len(n["rot"]))
    for arg, keys in n["rot"]:
        w.u32(arg); w.u32(len(keys))
        for f, v in keys: w.f64(f); w.put("<4d", *v)
    w.u32(len(n["scl"]))
    for arg, k1, k2 in n["scl"]:
        w.u32(arg); w.u32(len(k1))
        for f, v in k1: w.f64(f); w.put("<4d", *v)
        w.u32(len(k2))
        for f, v in k2: w.f64(f); w.put("<3d", *v)


def r_argbone(r, n): r_arganim(r, n); n["bone"] = r_mat44(r)
def w_argbone(w, n): w_arganim(w, n); w_mat44(w, n["bone"])


def r_argvis(r, n):
    r_base(r, n)
    n["vis"] = []
    for _ in range(r.u32()):
        arg = r.u32(); cnt = r.u32()
        n["vis"].append((arg, [list(r.take("<2d")) for _ in range(cnt)]))


def w_argvis(w, n):
    w_base(w, n)
    w.u32(len(n["vis"]))
    for arg, ranges in n["vis"]:
        w.u32(arg); w.u32(len(ranges))
        for a, b in ranges: w.put("<2d", a, b)


def r_connector(r, n): r_base(r, n); n["parent"] = r.u32(); n["data"] = r.u32()
def w_connector(w, n): w_base(w, n); w.u32(n["parent"]); w.u32(n["data"])


def r_light(r, n):
    r_base(r, n); n["parent"] = r.u32(); n["b1"] = r.u8(); n["lprops"] = r_props(r); n["b2"] = r.u8()


def w_light(w, n):
    w_base(w, n); w.u32(n["parent"]); w.u8(n["b1"]); w_props(w, n["lprops"]); w.u8(n["b2"])


def r_parent_data(r):
    c = r.u32()
    if c == 1:
        return [[r.u32(), r.i32()]]
    return [[r.u32(), r.i32(), r.i32()] for _ in range(c)]


def w_parent_data(w, pd):
    w.u32(len(pd))
    if len(pd) == 1:
        w.u32(pd[0][0]); w.i32(pd[0][1]); return
    for a, b, c in pd: w.u32(a); w.i32(b); w.i32(c)


def r_vertices(r):
    count = r.u32(); stride = r.u32()
    data = r.take("<%df" % (count * stride))
    return {"count": count, "stride": stride, "data": list(data)}


def w_vertices(w, v):
    w.u32(v["count"]); w.u32(v["stride"])
    assert len(v["data"]) == v["count"] * v["stride"]
    w.put("<%df" % len(v["data"]), *v["data"])


IDX_FMT = {0: "B", 1: "H", 2: "I"}


def r_indices(r):
    t = r.u8(); n = r.u32(); extra = r.u32()
    return {"kind": t, "extra": extra, "data": list(r.take("<%d%s" % (n, IDX_FMT[t])))}


def w_indices(w, ix):
    w.u8(ix["kind"]); w.u32(len(ix["data"])); w.u32(ix["extra"])
    w.put("<%d%s" % (len(ix["data"]), IDX_FMT[ix["kind"]]), *ix["data"])


def r_render(r, n):
    r_base(r, n)
    n["unknown"] = r.u32(); n["material"] = r.u32()
    n["parents"] = r_parent_data(r)
    n["vertices"] = r_vertices(r); n["indices"] = r_indices(r)


def w_render(w, n):
    w_base(w, n)
    w.u32(n["unknown"]); w.u32(n["material"])
    w_parent_data(w, n["parents"])
    w_vertices(w, n["vertices"]); w_indices(w, n["indices"])


def r_skin(r, n):
    r_base(r, n)
    n["unknown"] = r.u32(); n["material"] = r.u32()
    n["bones"] = list(r.take("<%dI" % r.u32())); n["unknown2"] = r.u32()
    n["vertices"] = r_vertices(r); n["indices"] = r_indices(r)


def w_skin(w, n):
    w_base(w, n)
    w.u32(n["unknown"]); w.u32(n["material"])
    w.u32(len(n["bones"])); w.put("<%dI" % len(n["bones"]), *n["bones"]); w.u32(n["unknown2"])
    w_vertices(w, n["vertices"]); w_indices(w, n["indices"])


R_NODES = {
    "model::RootNode": r_root, "model::Node": r_node, "model::TransformNode": r_transform,
    "model::Bone": r_bone, "model::ArgAnimationNode": r_arganim, "model::ArgRotationNode": r_arganim,
    "model::ArgPositionNode": r_arganim, "model::ArgScaleNode": r_arganim, "model::ArgAnimatedBone": r_argbone,
    "model::ArgVisibilityNode": r_argvis, "model::Connector": r_connector, "model::LightNode": r_light,
    "model::RenderNode": r_render, "model::SkinNode": r_skin,
}
W_NODES = {
    "model::RootNode": w_root, "model::Node": w_node, "model::TransformNode": w_transform,
    "model::Bone": w_bone, "model::ArgAnimationNode": w_arganim, "model::ArgRotationNode": w_arganim,
    "model::ArgPositionNode": w_arganim, "model::ArgScaleNode": w_arganim, "model::ArgAnimatedBone": w_argbone,
    "model::ArgVisibilityNode": w_argvis, "model::Connector": w_connector, "model::LightNode": w_light,
    "model::RenderNode": w_render, "model::SkinNode": w_skin,
}


def read(data):
    r = Reader(data)
    assert data[:3] == b"EDM", "not an EDM file"
    r.p = 3
    m = {"version": r.u16()}
    assert m["version"] == 10, "only v10"
    n = r.u32()
    raw = data[r.p:r.p + n]
    r.p += n
    m["strings_raw"] = raw
    r.strings = [x.decode("cp1251") for x in raw.split(b"\0")]
    m["strings"] = r.strings
    m["maps"] = []
    for _ in range(2):
        m["maps"].append([(r.sref(), r.u32()) for _ in range(r.u32())])
    m["root"] = r_named(r)
    m["nodes"] = [r_named(r) for _ in range(r.u32())]
    m["parents"] = list(r.take("<%di" % len(m["nodes"])))
    m["objects"] = []
    for _ in range(r.u32()):
        cat = r.sref()
        m["objects"].append((cat, [r_named(r) for _ in range(r.u32())]))
    m["end"] = r.p
    m["size"] = len(data)
    return m


def collect_strings(m):
    """Every string a writer needs as a table reference, in first-use order."""
    seen, order = set(), []

    def add(s):
        if s not in seen:
            seen.add(s); order.append(s)

    def props(ps):
        for p in ps:
            add(p["type"]); add(p["name"])

    def node(n):
        add(n["type"])
        props(n.get("props", []))
        if n["type"] == "model::RootNode":
            for mat in n["materials"]:
                for k, v in mat:
                    add(k)
                    if k in ("MATERIAL_NAME", "NAME"): add(v)
                    elif k in ("UNIFORMS", "ANIMATED_UNIFORMS"): props(v)
                    elif k == "TEXTURES":
                        for t in v: add(t["name"])
        if n["type"] == "model::LightNode":
            props(n["lprops"])

    for k, _ in m["maps"][0] + m["maps"][1]: add(k)
    node(m["root"])
    for n in m["nodes"]: node(n)
    for cat, objs in m["objects"]:
        add(cat)
        for n in objs: node(n)
    return order


def write(m, strings=None):
    """strings: table order to use (default: the model's own if present, else first use)."""
    if strings is None:
        strings = m.get("strings") or collect_strings(m)
    w = Writer(strings)
    w.out.append(b"EDM"); w.u16(10)
    raw = m.get("strings_raw") if strings is m.get("strings") else None
    if raw is None:
        raw = b"\0".join(s.encode("cp1251") for s in strings)
    w.u32(len(raw)); w.out.append(raw)
    for mp in m["maps"]:
        w.u32(len(mp))
        for k, v in mp: w.sref(k); w.u32(v)
    w_named(w, m["root"])
    w.u32(len(m["nodes"]))
    for n in m["nodes"]: w_named(w, n)
    w.put("<%di" % len(m["parents"]), *m["parents"])
    w.u32(len(m["objects"]))
    for cat, objs in m["objects"]:
        w.sref(cat); w.u32(len(objs))
        for n in objs: w_named(w, n)
    return w.data()


def new_strings(m):
    """Table for a model built in code: every referenced string, then an empty tail like ED's files."""
    s = collect_strings(m)
    return s + [""]


if __name__ == "__main__" and sys.argv[1:2] == ["check"]:
    bad = 0
    for path in sys.argv[2:]:
        data = open(path, "rb").read()
        m = read(data)
        out = write(m)
        same = out == data
        bad += not same
        cats = {c: len(o) for c, o in m["objects"]}
        print("%s: v%d, %d bytes, parsed to %d, nodes %d, objects %s, materials %d, rewrite %s" % (
            path, m["version"], len(data), m["end"], len(m["nodes"]), cats, len(m["root"]["materials"]),
            "IDENTICAL" if same else "DIFFERENT"))
    sys.exit(1 if bad else 0)
