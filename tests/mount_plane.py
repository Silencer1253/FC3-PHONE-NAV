"""Check the actual EDM at neutral, at load, and with mismatched render samples.
Run from the source root: python tests/mount_plane.py [path/to/old.edm]
"""
import math
import itertools
from pathlib import Path
import sys
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import edm_read as edm

def read(path):
    data = path.read_bytes()
    r = edm.R(data)
    assert data[:5] == b"EDM\x0a\x00"
    r.p = 5
    size = r.u32()
    r.strings = data[r.p:r.p+size].decode("ascii").split("\0")
    r.p += size
    assert r.u32() == r.u32() == 0
    edm.read_named(r)
    r.p -= 4
    count = r.u32()
    nodes = [edm.read_named(r) for _ in range(r.u32())]
    parents = r.take("<%di" % len(nodes))
    assert parents[1:6] == (0, 1, 2, 3, 4)
    raw = data[r.p:]
    parts = {}
    for _ in range(r.u32()):
        category = r.s()
        parts[category] = [edm.read_named(r) for _ in range(r.u32())]
    assert r.p == len(data)
    assert len(parts["CONNECTORS"]) == 168
    assert all(parents[x["parent"]] == 5 for x in parts["CONNECTORS"])
    assert all(x["parents"][0][0] == 5 for x in parts["RENDER_NODES"])
    assert count == 1+max(n[k][0][0] for n in nodes[2:5] for k in ("pos","rot") if n[k])
    return nodes, count, raw, parts

def evaluate(nodes, channels):
    transform = np.array(nodes[1]["matrix"])
    for node in nodes[2:5]:
        kind = "pos" if node["pos"] else "rot"
        arg, keys = node[kind][0]
        u = channels[arg]
        pair = next((a,b) for a,b in zip(keys,keys[1:]) if a[0] <= u <= b[0])
        (lo,p), (hi,q) = pair
        t = (u-lo)/(hi-lo)
        p,q = np.array(p),np.array(q)
        if kind == "rot":
            angle = math.acos(np.clip(p@q,-1,1))
            v = (p*math.sin((1-t)*angle)+q*math.sin(t*angle))/math.sin(angle) if angle else p
            matrix = edm.quat(v)
        else:
            matrix = edm.trans(p*(1-t)+q*t)
        transform = transform @ matrix
    return transform @ nodes[5]["matrix"]

c,s = math.cos(math.radians(12)),math.sin(math.radians(12))
basis = np.array([[0,s,c],[0,c,-s],[1,0,0]])
origin = np.array([592.5,-228.,45.])
pivot = np.array([37.5,124.2,78.3])
corners = np.array([[x,y,2.3992] for x,y in itertools.product((-34,34),(-75,75))])
points = corners @ basis.T + origin
def moved(matrix):
    return (points @ matrix[:3,:3].T + 1000*matrix[:3,3] - origin) @ basis

path = Path("src/SavedGames/Mods/tech/SU25A_PHONE/Shapes/SU25A_PHONE_MODEL.edm")
nodes,count,raw,parts = read(path)
assert count == 1103
for node,channel in zip(nodes[2:5],(1101,1100,1102)):
    i,keys = (node["pos"] or node["rot"])[0]
    assert i==channel and [f for f,_ in keys]==[0,.1,.5,.9,1]
for value in (0,.5,1):
    assert np.allclose(evaluate(nodes,dict.fromkeys(range(1100,1103),value)),np.eye(4),atol=1e-12)
for index,depth in ((0,2.3992),(-1,-.6008)):
    part = parts["RENDER_NODES"][index]
    xyz = np.reshape(part["v"],(-1,part["stride"]))[:,:3]
    z = ((1000*xyz-origin) @ basis)[:,2]
    assert np.count_nonzero(abs(z-depth)<1e-4) >= 36
gaps = []
for p,r,y in itertools.product(np.linspace(-4,4,9),np.linspace(-2.5,2.5,11),np.linspace(-2,2,9)):
    m = evaluate(nodes,{1100+i:.5+.4*deg/5 for i,deg in enumerate((p,r,y))})
    actual = moved(m)
    a = math.radians(r)
    rot = np.array([[math.cos(a),-math.sin(a),0],[math.sin(a),math.cos(a),0],[0,0,1]])
    expected = (corners-pivot+np.array([-.8*y,.8*p,0])) @ rot.T + pivot
    assert np.max(abs(expected-actual)) < 1e-8
    # Indicator pose may differ by any number of ticks. Its depth stays fixed.
    gaps.extend(actual[:,2]-1.3992)
assert np.max(np.abs(np.array(gaps)-1)) < 1e-8
print("PASS",len(gaps)//4,"poses, corner clearance %.4f..%.4f mm" % (min(gaps),max(gaps)))
if len(sys.argv)>1:
    old,_,tail,_ = read(Path(sys.argv[1]))
    assert tail == raw and nodes[5:]==old[5:]
    z = moved(evaluate(old,{0:.4/5,1:0,2:0}))[:,2]-1.3992
    assert min(z)<0<max(z)
    print("1.2.1 with 0.4 deg pitch mismatch: %.4f..%.4f mm" % (min(z),max(z)))
