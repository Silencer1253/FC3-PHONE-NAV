"""Coordinate module checks, part 2: an independent UTM / MGRS reference
(Krueger series to 6th order after Karney 2011, NGA 6-set 100 km lettering)
compared with what the phone's coords.lua printed (sim_coords.lua).
usage: python3 -I check_coords.py out.jsonl"""
import json, math, sys

A, F = 6378137.0, 1 / 298.257223563
K0 = 0.9996
N_ = F / (2 - F)
E = math.sqrt(F * (2 - F))
AA = A / (1 + N_) * (1 + N_**2 / 4 + N_**4 / 64 + N_**6 / 256)
n = N_
ALPHA = [
    n / 2 - 2 * n**2 / 3 + 5 * n**3 / 16 + 41 * n**4 / 180 - 127 * n**5 / 288 + 7891 * n**6 / 37800,
    13 * n**2 / 48 - 3 * n**3 / 5 + 557 * n**4 / 1440 + 281 * n**5 / 630 - 1983433 * n**6 / 1935360,
    61 * n**3 / 240 - 103 * n**4 / 140 + 15061 * n**5 / 26880 + 167603 * n**6 / 181440,
    49561 * n**4 / 161280 - 179 * n**5 / 168 + 6601661 * n**6 / 7257600,
    34729 * n**5 / 80640 - 3418889 * n**6 / 1995840,
    212378941 * n**6 / 319334400,
]


def zone_of(lat, lon):
    z = int(math.floor((lon + 180) / 6)) + 1
    z = min(60, max(1, z))
    if 56 <= lat < 64 and 3 <= lon < 12:
        z = 32
    if 72 <= lat < 84:
        if 0 <= lon < 9:
            z = 31
        elif 9 <= lon < 21:
            z = 33
        elif 21 <= lon < 33:
            z = 35
        elif 33 <= lon < 42:
            z = 37
    return z


def utm(lat, lon, zone):
    lon0 = (zone - 1) * 6 - 180 + 3
    lam = math.radians(((lon - lon0 + 180) % 360) - 180)
    phi = math.radians(lat)
    t = math.sinh(math.atanh(math.sin(phi)) - E * math.atanh(E * math.sin(phi)))
    xi_ = math.atan2(t, math.cos(lam))
    eta_ = math.atanh(math.sin(lam) / math.sqrt(1 + t * t))
    xi = xi_ + sum(a * math.sin(2 * (j + 1) * xi_) * math.cosh(2 * (j + 1) * eta_) for j, a in enumerate(ALPHA))
    eta = eta_ + sum(a * math.cos(2 * (j + 1) * xi_) * math.sinh(2 * (j + 1) * eta_) for j, a in enumerate(ALPHA))
    e = 500000 + K0 * AA * eta
    nn = K0 * AA * xi
    if lat < 0:
        nn += 10000000
    return e, nn


BANDS = "CDEFGHJKLMNPQRSTUVWX"
ROW = "ABCDEFGHJKLMNPQRSTUV"


def mgrs(lat, lon):
    z = zone_of(lat, lon)
    e, nn = utm(lat, lon, z)
    band = BANDS[min(19, int(math.floor((lat + 80) / 8)))]
    s = z % 6 or 6                       # NGA: six 100 km letter sets
    cols = {1: "ABCDEFGH", 4: "ABCDEFGH", 2: "JKLMNPQR", 5: "JKLMNPQR", 3: "STUVWXYZ", 6: "STUVWXYZ"}[s]
    col = cols[int(e // 100000) - 1]
    start = 0 if s % 2 == 1 else 5       # odd sets start at A, even sets at F
    row = ROW[(int(nn // 100000) + start) % 20]
    return z, band, col, row, e, nn


def ddm(v, w, pos, neg):
    x = abs(v)
    d = int(math.floor(x))
    m = int(math.floor((x - d) * 60000 + 0.5))
    if m >= 60000:
        d, m = d + 1, 0
    return "%s %0*do%02d.%03d'" % (pos if v >= 0 else neg, w, d, m // 1000, m % 1000)


def dms(v, w, pos, neg):
    x = abs(v)
    t = int(math.floor(x * 36000 + 0.5))
    d = t // 36000
    t -= d * 36000
    m = t // 600
    t -= m * 600
    return "%s %0*do%02d'%02d.%d\"" % (pos if v >= 0 else neg, w, d, m, t // 10, t % 10)


fails = 0
worst = 0.0
count = 0


def check(name, ok, info=""):
    global fails
    print(("PASS " if ok else "FAIL ") + name + ("" if ok else " " + info))
    if not ok:
        fails += 1


bad = []
for line in open(sys.argv[1], encoding="ascii"):
    if not line.startswith("JSON "):
        continue
    r = json.loads(line[5:])
    lat, lon = r["lat"], r["lon"]
    z, band, col, row, e, nn = mgrs(lat, lon)
    count += 1
    if int(r["zone"]) != z:
        bad.append("zone %s %s: %s / %s" % (lat, lon, r["zone"], z))
        continue
    d = max(abs(r["E"] - e), abs(r["N"] - nn))
    worst = max(worst, d)
    if "mgrs" in r:
        # truncated metres: a reference within 5 mm of a whole metre may round either way
        def digits(v, ref):
            return abs(v - ref) <= 1 and (int(v) == int(ref) or abs(ref - round(ref)) < 0.005)
        ok = (r["band"], r["col"], r["row"]) == (band, col, row) and digits(r["e"], e % 100000) and digits(r["n"], nn % 100000)
        if not ok:
            bad.append("mgrs %s %s: %s / %02d%s %s%s %05d %05d" % (lat, lon, r["mgrs"], z, band, col, row, e % 100000, nn % 100000))
    want_ddm = ddm(lat, 2, "N", "S") + " / " + ddm(lon, 3, "E", "W")
    want_dms = dms(lat, 2, "N", "S") + " / " + dms(lon, 3, "E", "W")
    if r.get("DDM") != want_ddm:
        bad.append("ddm %s %s: %s / %s" % (lat, lon, r.get("DDM"), want_ddm))
    if r.get("DMS") != want_dms:
        bad.append("dms %s %s: %s / %s" % (lat, lon, r.get("DMS"), want_dms))
check("%d points compared" % count, count > 300)
check("UTM within 5 mm of the Krueger series (worst %.2g m)" % worst, worst < 0.005)
check("zones, MGRS squares and digits, DDM and DMS text match the reference", not bad, "; ".join(bad[:6]))
# Known square: the Washington Monument is in 18S UJ.
z, band, col, row, e, nn = mgrs(38.8895, -77.0353)
check("reference: Washington Monument 18S UJ", (z, band, col, row) == (18, "S", "U", "J"), "%d%s %s%s" % (z, band, col, row))
print("failures", fails)
sys.exit(1 if fails else 0)
