"""Render the simulated phone page (elements + parameters) to a PNG.

usage: python3 -I render.py elements.json params.json out.png [px_per_mm] [title]
Draws in Add order (as DCS does) below PH_PLANE, evaluating parameter_in_range,
move/rotate and text controllers; REWRITE_LEVEL elements write the stencil and
COMPARE elements are drawn only inside it. Text uses Liberation Sans with the
font_arial_17 proportions measured for F-15C DL (em 0.94 x h high, 3.24 x w wide).
"""
import json, math, sys
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf"
EM_V, EM_H = 0.94, 3.24
SS = 2


def main(elements_path, params_path, out_path, px_mm="8", title="", mode=""):
    """mode "plane": only what lies in the glass plane (no 3D body slices, no
    glass reflections), transparent background, canvas = the front glass;
    used by render3d.py as the screen picture."""
    elements = json.load(open(elements_path, encoding="utf-8"))
    params = json.load(open(params_path, encoding="utf-8"))
    by_name = {e["name"]: e for e in elements}
    scale = 1.0
    plane = mode == "plane"
    ppm = float(px_mm) * 1000 / scale * SS          # pixels per element metre
    x0, x1, y0, y1 = (-40, 40, -84, 84) if plane else (-48, 48, -118, 92)   # canvas, mm
    W, H = int((x1 - x0) * float(px_mm) * SS), int((y1 - y0) * float(px_mm) * SS)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0) if plane else (58, 62, 60, 255))
    mask = Image.new("L", (W, H), 0)

    def to_px(x, y):
        return ((x * 1000 - x0) * float(px_mm) * SS, (y1 - y * 1000) * float(px_mm) * SS)

    def pval(name):
        v = params.get(name, 0)
        return v

    cache = {}

    def local(e):
        """(visible, a,b,c,d,tx,ty) of the element's own transform."""
        tx = ty = rot = 0.0
        ip = e.get("init_pos")
        if ip:
            tx, ty = ip[0], ip[1]
        ir = e.get("init_rot")
        if ir:
            rot += math.radians(ir[0])
        text = e.get("value")
        for c in e.get("controllers", []):
            kind = c[0]
            if kind == "parameter_in_range":
                v = pval(e["element_params"][c[1]])
                if not isinstance(v, (int, float)) or not (c[2] <= v <= c[3]):
                    return None
            elif kind == "move_left_right_using_parameter":
                tx += pval(e["element_params"][c[1]]) * c[2]
            elif kind == "move_up_down_using_parameter":
                ty += pval(e["element_params"][c[1]]) * c[2]
            elif kind == "rotate_using_parameter":
                rot += pval(e["element_params"][c[1]]) * c[2]
            elif kind == "text_using_parameter":
                fmt = e["formats"][c[2]]
                v = pval(e["element_params"][c[1]])
                try:
                    text = fmt % v
                except TypeError:
                    text = fmt % (str(v),) if "%s" in fmt else "?"
        cr, sr = math.cos(rot), math.sin(rot)
        return (cr, -sr, sr, cr, tx, ty, rot, text)

    def world(e):
        """Composed transform below PH_PLANE, or None if hidden."""
        name = e["name"]
        if name in cache:
            return cache[name]
        if name == "PH_PLANE":
            cache[name] = (1, 0, 0, 1, 0, 0, 0)
            return cache[name]
        parent = e.get("parent_element")
        if parent is None:
            cache[name] = None
            return None
        pm = world(by_name[parent])
        if pm is None:
            cache[name] = None
            return None
        lo = local(e)
        if lo is None:
            cache[name] = None
            return None
        a, b, c, d, mx, my, prot = pm
        la, lb, lc, ld, tx, ty, rot, _ = lo
        res = (a * la + b * lc, a * lb + b * ld, c * la + d * lc, c * lb + d * ld,
               a * tx + b * ty + mx, c * tx + d * ty + my, prot + rot)
        cache[name] = res
        return res

    fonts = {}

    def font(px):
        px = max(4, int(round(px)))
        if px not in fonts:
            fonts[px] = ImageFont.truetype(FONT, px)
        return fonts[px]

    layer = None
    ldraw = None
    draw = ImageDraw.Draw(img, "RGBA")

    def flush():
        nonlocal layer, ldraw
        if layer is not None:
            r, g, b, a = layer.split()
            from PIL import ImageChops
            a = ImageChops.multiply(a, mask)
            layer = Image.merge("RGBA", (r, g, b, a))
            img.alpha_composite(layer)
            layer, ldraw = None, None

    drawn = 0
    under_plane = set()
    for e in elements:
        name = e["name"]
        p = e.get("parent_element")
        if name == "PH_PLANE" or (p in under_plane):
            under_plane.add(name)
        if name not in under_plane or e["kind"] == "ceSimple":
            continue
        if plane and (name.startswith("PH_3D_") or name.startswith("PH_GLASS_")):
            continue
        M = world(e)
        if M is None:
            continue
        clip = e.get("h_clip_relation", 0)
        col = tuple(e["color"])
        a, b, c, d, mx, my, rot = M
        if clip == 1:
            if layer is None:
                layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
                ldraw = ImageDraw.Draw(layer, "RGBA")
            dr = ldraw
            target = layer
        else:
            flush()
            dr = draw
            target = img
        if e["kind"] in ("ceMeshPoly", "ceTexPoly"):
            if e["kind"] == "ceTexPoly":
                # flat stand-in for textured pieces: material colour times the
                # mean texture colour (body slices) / reflection alpha (glass)
                if name.startswith("PH_GLASS_"):
                    col = (255, 255, 255, int(col[3] * 0.03))
                else:
                    col = tuple(int(v * 40 / 255) for v in col[:3]) + (255,)
            verts = [to_px(a * v[0] + b * v[1] + mx, c * v[0] + d * v[1] + my) for v in e["vertices"]]
            ix = e["indices"]
            # PIL replaces RGBA pixels instead of blending: translucent pieces
            # are drawn opaque into a scratch layer and composited with their alpha
            blend = len(col) == 4 and col[3] < 255 and target is img
            if blend:
                scratch = Image.new("L", (W, H), 0)
                sdr = ImageDraw.Draw(scratch)
            for i in range(0, len(ix), 3):
                tri = [verts[ix[i]], verts[ix[i + 1]], verts[ix[i + 2]]]
                if blend:
                    sdr.polygon(tri, fill=255)
                else:
                    dr.polygon(tri, fill=col)
                if clip == 2:
                    ImageDraw.Draw(mask).polygon(tri, fill=255)
            if blend:
                from PIL import ImageChops
                over = Image.new("RGBA", (W, H), col[:3] + (0,))
                over.putalpha(ImageChops.multiply(scratch, Image.new("L", (W, H), col[3])))
                img.alpha_composite(over)
            drawn += 1
        elif e["kind"] == "ceStringPoly":
            lo = local(e)
            text = lo[7] if lo else None
            if not text:
                continue
            h = e["stringdefs"][0]
            hpx = EM_V * h * ppm
            f = font(hpx)
            x, y = to_px(mx, my)
            l, t, r, btm = f.getbbox(text)
            tw = r - l
            al = e.get("alignment", "LeftCenter")
            ox = x if al.startswith("Left") else (x - tw / 2 if al.startswith("Center") else x - tw)
            cap = f.getbbox("H")
            oy = y - (cap[1] + cap[3]) / 2
            if abs(rot % (2 * math.pi)) < 0.01 or abs(rot % (2 * math.pi) - 2 * math.pi) < 0.01:
                dr.text((ox - l, oy), text, font=f, fill=col)
            else:
                tmp = Image.new("RGBA", (int(tw + 8), int(btm + 8)), (0, 0, 0, 0))
                ImageDraw.Draw(tmp).text((4 - l, 4), text, font=f, fill=col)
                tmp = tmp.rotate(math.degrees(rot), expand=True, resample=Image.BICUBIC)
                target.alpha_composite(tmp, (int(x - tmp.width / 2), int(y - tmp.height / 2)))
            drawn += 1
    flush()
    out = img.resize((W // SS, H // SS), Image.LANCZOS)
    if title:
        ImageDraw.Draw(out).text((10, 10), title, font=font(18), fill=(235, 235, 235, 255))
    if plane:
        out.save(out_path)
    else:
        out.convert("RGB").save(out_path)
    print(f"{out_path}: {drawn} drawn elements")


if __name__ == "__main__":
    main(*sys.argv[1:7])
