#!/bin/bash
# Renders the README / package previews from the simulated runs into docs/.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
export PH_ROOT=$ROOT PH_WRITEDIR=$ROOT/sim/savedgames/DCS/
cd $ROOT/tests
S=$ROOT/sim
lua5.1 sim_device.lua $S/pv1.json 22 >/dev/null && python3 -I render.py $S/elements.json $S/pv1.json $S/pv1.png 6
lua5.1 sim_device.lua $S/pv2.json 75 orient@1 zoom-@2 >/dev/null && python3 -I render.py $S/elements.json $S/pv2.json $S/pv2.png 6
lua5.1 sim_device.lua $S/pv3.json 30 zoom-@1 zoom-@2 >/dev/null && python3 -I render.py $S/elements.json $S/pv3.json $S/pv3.png 6
lua5.1 sim_device.lua $S/pv4.json 12 page@11 >/dev/null && python3 -I render.py $S/elements.json $S/pv4.json $S/pv4.png 6
python3 -I - $S $ROOT/docs <<'PY'
import sys
from PIL import Image, ImageDraw, ImageFont
s, d = sys.argv[1], sys.argv[2]
f = ImageFont.truetype("/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf", 22)
caps = ["Track up, 20 km", "North up, 40 km", "Track up, 80 km", "DIAG page"]
ims = [Image.open(f"{s}/pv{i}.png") for i in range(1, 5)]
w, h = ims[0].size
out = Image.new("RGB", (w * 4, h + 40), (40, 43, 42))
for i, im in enumerate(ims):
    out.paste(im, (i * w, 40))
    ImageDraw.Draw(out).text((i * w + 20, 8), caps[i], font=f, fill=(230, 230, 230))
out = out.resize((out.width * 3 // 4, out.height * 3 // 4), Image.LANCZOS)
out.save(f"{d}/phone_screens.png")
ims[0].save(f"{d}/phone_track_up.png")
print("previews", out.size)
PY

# Five-key screens: menu (OK), course box, map cursor with its point menu,
# coordinate editor, direct to a user point.
lua5.1 sim_device.lua $S/pm0.json 12 ok@11 down@11.3 >/dev/null && python3 -I render.py $S/elements.json $S/pm0.json $S/pm0.png 6
PH_ROUTE_NAMES=",CRS040" lua5.1 sim_device.lua $S/pm1.json 12 ok@4 down@4.1 down@4.2 down@4.3 down@4.4 down@4.5 ok@5 >/dev/null && python3 -I render.py $S/elements.json $S/pm1.json $S/pm1.png 6
lua5.1 sim_device.lua $S/pm2.json 12 ok@2 down@2.2 down@2.4 ok@2.7 ok@5 ok@5.5 right@6:1.2 up@8:0.6 ok@11 >/dev/null && python3 -I render.py $S/elements.json $S/pm2.json $S/pm2.png 6
lua5.1 sim_device.lua $S/pm3.json 12 ok@5 down@5.3 ok@5.6 k4@6 k2@6.15 k1@6.3 k0@6.45 k5@11.85 >/dev/null && python3 -I render.py $S/elements.json $S/pm3.json $S/pm3.png 6
lua5.1 sim_device.lua $S/pm4.json 40 ok@5 down@5.1 down@5.2 down@5.3 down@5.4 down@5.5 ok@6 right@6.5 right@6.7 ok@7 ok@10 ok@10.5 right@11:1 up@12:0.8 ok@14 ok@14.5 >/dev/null && python3 -I render.py $S/elements.json $S/pm4.json $S/pm4.png 6
python3 -I - $S $ROOT/docs <<'PY'
import sys
from PIL import Image, ImageDraw, ImageFont
s, d = sys.argv[1], sys.argv[2]
f = ImageFont.truetype("/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf", 22)
caps = ["OK: menu", "CRS: inbound course", "Map cursor + OK", "Coordinates + keypad", "Direct to a user point"]
ims = [Image.open(f"{s}/pm{i}.png") for i in range(0, 5)]
w, h = ims[0].size
out = Image.new("RGB", (w * 5, h + 40), (40, 43, 42))
for i, im in enumerate(ims):
    out.paste(im, (i * w, 40))
    ImageDraw.Draw(out).text((i * w + 20, 8), caps[i], font=f, fill=(230, 230, 230))
out = out.resize((out.width * 3 // 5, out.height * 3 // 5), Image.LANCZOS)
out.save(f"{d}/phone_course_goto.png")
print("course previews", out.size)
PY

# Cockpit views (only when the cockpit mesh made from the game files is there:
# python3 -I tools/edm_mesh.py <DCS>/Mods/aircraft/Su-25A/Cockpit/Shape/Cockpit_Su-25.EDM sim/su25_cockpit.npz;
# set PH_CPT_TEX to the extracted SU-25-CPT-TEXTURES for a textured cockpit).
# The 3D phone model (the default since 0.6.0) is drawn from the package's EDM.
if [ -f $S/su25_cockpit.npz ]; then
    export PH_MODEL_EDM=$PH_WRITEDIR/Mods/tech/SU25A_PHONE/Shapes/SU25A_PHONE_MODEL.edm
    lua5.1 sim_device.lua $S/pv3d.json 25 >/dev/null
    bash $ROOT/tests/views3d.sh $S/pv3d.json $S/pc wide right left ring side down up close >/dev/null
    PH_ROUTE_NAMES=",CRS040" lua5.1 sim_device.lua $S/pv3c.json 25 >/dev/null
    bash $ROOT/tests/views3d.sh $S/pv3c.json $S/pcc default >/dev/null
    lua5.1 sim_device.lua $S/pv3m.json 12 ok@11 down@11.3 >/dev/null
    bash $ROOT/tests/views3d.sh $S/pv3m.json $S/pcm default >/dev/null
    lua5.1 sim_device.lua $S/pv3k.json 12 ok@5 down@5.3 ok@5.6 k4@6 k2@6.15 k1@6.3 k0@6.45 k5@11.85 >/dev/null
    bash $ROOT/tests/views3d.sh $S/pv3k.json $S/pck default >/dev/null
    python3 -I - $S $ROOT/docs <<'PY'
import sys
from PIL import Image
s, d = sys.argv[1], sys.argv[2]
Image.open(f"{s}/pc_wide.png").save(f"{d}/cockpit_default.png")
Image.open(f"{s}/pcc_default.png").save(f"{d}/cockpit_course.png")
Image.open(f"{s}/pcm_default.png").save(f"{d}/cockpit_menu.png")
Image.open(f"{s}/pck_default.png").save(f"{d}/cockpit_keypad.png")
Image.open(f"{s}/pc_close.png").save(f"{d}/cockpit_closeup.png")
ims = [Image.open(f"{s}/pc_{k}.png") for k in ("right", "left", "up", "ring", "side", "down")]
w, h = ims[0].size
out = Image.new("RGB", (w * 3, h * 2), (20, 22, 24))
for i, im in enumerate(ims):
    out.paste(im, ((i % 3) * w, (i // 3) * h))
out = out.resize((w * 3 * 2 // 3, h * 2 * 2 // 3), Image.LANCZOS)
out.save(f"{d}/cockpit_head_moves.png")
print("cockpit previews", out.size)
PY
fi
