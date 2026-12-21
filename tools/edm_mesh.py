"""Export the static triangle mesh of a DCS .EDM v10 cockpit (world space of the
cockpit shape: x forward, y up, z right) to an .npz file.
usage: python3 -I edm_mesh.py model.edm out.npz
Per vertex: position (via the per-vertex control node for multi-parent render
nodes, 4th position component = index into the node's parent list), normal, uv.
Animated nodes are taken at their base transform (matrix * T(position) * R(q1) * S(scale));
skinned meshes (SkinNode) at their bind pose.
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import edm_read as E


def load(path):
    data = open(path, "rb").read()
    r = E.R(data); r.p = 3; r.u16(); n = r.u32()
    r.strings = [x.decode("cp1251") for x in data[r.p:r.p + n].split(b"\0")]; r.p += n
    for _ in range(2):
        for _ in range(r.u32()): r.s(); r.u32()
    root = E.read_named(r)
    nodes = [E.read_named(r) for _ in range(r.u32())]
    parents = r.take("<%di" % len(nodes))
    objs = {}
    for _ in range(r.u32()):
        cat = r.s(); objs[cat] = [E.read_named(r) for _ in range(r.u32())]
    return root, nodes, parents, objs


def world_mats(nodes, parents):
    local = []
    for nd in nodes:
        if nd["type"] == "model::TransformNode":
            local.append(np.array(nd["matrix"]))
        elif "q1" in nd:
            m = np.array(E.mmul(nd["matrix"], E.trans(nd["position"])))
            m = m @ np.array(E.quat(nd["q1"])) @ np.array(E.scale(nd["scale"]))
            local.append(m)
        else:
            local.append(np.eye(4))
    world = [None] * len(nodes)
    def get(i):
        if world[i] is None:
            p = parents[i]
            world[i] = local[i] if p < 0 or p == i else get(p) @ local[i]
        return world[i]
    for i in range(len(nodes)):
        get(i)
    return world


def main(path, out):
    root, nodes, parents, objs = load(path)
    world = world_mats(nodes, parents)
    mats = root["materials"]
    P, N, UV, T, M, NODE = [], [], [], [], [], []
    names = []
    base = 0
    for k, rn in enumerate(objs["RENDER_NODES"]):
        if rn["type"] not in ("model::RenderNode", "model::SkinNode"):
            continue
        mat = mats[rn["material"]]
        vf = mat.get("VERTEX_FORMAT", [3, 3, 0, 0, 2])
        npos, nnor, ntex = vf[0], vf[1], vf[4]
        st = rn["stride"]
        v = np.array(rn["v"], dtype=np.float64).reshape(-1, st)
        pos = v[:, 0:3]
        nor = v[:, npos:npos + 3] if nnor >= 3 else np.zeros_like(pos)
        toff = sum(vf[:4])
        uv = v[:, toff:toff + 2] if ntex >= 2 else np.zeros((len(v), 2))
        if rn["type"] == "model::SkinNode":
            # skinned meshes (new 2026-12 cockpit: gun camera, cables, pilot): positions are
            # already in model space at the bind pose; keep them there
            idx = np.array(rn["i"], dtype=np.int64).reshape(-1, 3)
            P.append(pos); N.append(nor); UV.append(uv); NODE.append(np.full(len(v), rn["bones"][0]))
            T.append(idx + base); M.append(np.full(len(idx), len(names)))
            names.append((rn["name"], mat.get("NAME", "?"), ",".join(mat.get("TEXTURES", []) or [])))
            base += len(v)
            continue
        pdata = rn["parents"]
        if len(pdata) == 1:
            pidx = np.zeros(len(v), dtype=int)
        else:
            pidx = np.rint(v[:, 3]).astype(int)
        ctrl = np.array([pd[0] for pd in pdata])
        node_of_vertex = ctrl[np.clip(pidx, 0, len(ctrl) - 1)]
        wp = np.empty_like(pos); wn = np.empty_like(nor)
        for nd in np.unique(node_of_vertex):
            sel = node_of_vertex == nd
            m = world[nd]
            wp[sel] = pos[sel] @ m[:3, :3].T + m[:3, 3]
            rot = m[:3, :3]
            wn[sel] = nor[sel] @ rot.T
        idx = np.array(rn["i"], dtype=np.int64).reshape(-1, 3)
        P.append(wp); N.append(wn); UV.append(uv); NODE.append(node_of_vertex)
        T.append(idx + base); M.append(np.full(len(idx), len(names)))
        names.append((rn["name"], mat.get("NAME", "?"), ",".join(mat.get("TEXTURES", []) or [])))
        base += len(v)
    np.savez_compressed(out, pos=np.concatenate(P), nor=np.concatenate(N), uv=np.concatenate(UV),
                        node=np.concatenate(NODE), tri=np.concatenate(T), part=np.concatenate(M),
                        part_names=np.array([a for a, b, c in names]), part_mats=np.array([b for a, b, c in names]),
                        part_tex=np.array([c for a, b, c in names]),
                        node_names=np.array([nd["name"] for nd in nodes]))
    print("vertices", base, "triangles", sum(len(t) for t in T), "parts", len(names))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
