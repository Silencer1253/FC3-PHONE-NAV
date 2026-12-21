#!/bin/bash
# Robustness runs of the device: options, missing data, long flight.
ROOT=$(cd "$(dirname "$0")/.." && pwd)
export PH_ROOT=$ROOT PH_WRITEDIR=$ROOT/sim/savedgames/DCS/
MOD=$PH_WRITEDIR/Mods/tech/SU25A_PHONE
cd $ROOT/tests
rm -f /tmp/r[0-9]*.txt
fails=0
check() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
run() { lua5.1 sim_device.lua "$@" 2>&1; }
# 1 clip off: culling hides pieces outside the viewport
echo 'return {clip=false}' > $MOD/phone_user.lua
run $ROOT/sim/r_noclip.json 15 > /tmp/r1.txt
check "clip off runs" 'grep -q "clip false" /tmp/r1.txt && ! grep -q "update error" /tmp/r1.txt'
lua5.1 sim_indicator.lua $ROOT/sim/elements_noclip.json > /tmp/r1i.txt
check "clip off page has no stencil" 'grep -q "COMPARE 0 REWRITE 0" /tmp/r1i.txt'
python3 - $ROOT/sim/r_noclip.json <<'PY' > /tmp/r1c.txt
import json,sys
p=json.load(open(sys.argv[1]))
on=sum(1 for k,v in p.items() if k.endswith('_ON') and v==1)
off=sum(1 for k,v in p.items() if k.endswith('_ON') and v==0)
print(on,off)
PY
check "clip off hides some pieces" 'test $(cut -d" " -f2 /tmp/r1c.txt) -gt 50'
# 2 imperial units, north up, after post-effects
echo 'return {units="imperial", north_up=true, after_posteffects=true, zoom=3, contours=false}' > $MOD/phone_user.lua
run $ROOT/sim/r_imp.json 10 > /tmp/r2.txt
check "imperial units" 'grep -q "kt" /tmp/r2.txt && grep -q "ft" /tmp/r2.txt && grep -q " NM" /tmp/r2.txt'
check "no contours when off" 'grep -q "CT 0/" /tmp/r2.txt || ! grep -q "DIAG" /tmp/r2.txt'
PH_AFTER=1 lua5.1 sim_indicator.lua $ROOT/sim/elements_after.json > /tmp/r2i.txt
check "after post-effects purpose" 'grep -q "PASS indicator tree" /tmp/r2i.txt'
# 3 broken user file is ignored
echo 'return {units=' > $MOD/phone_user.lua
run $ROOT/sim/r_bad.json 5 > /tmp/r3.txt
check "broken phone_user.lua ignored" 'grep -q "units metric" /tmp/r3.txt && ! grep -q "update error" /tmp/r3.txt'
rm -f $MOD/phone_user.lua
# 4 no terrain module, no route
PH_NO_TERRAIN=1 PH_NO_ROUTE=1 run $ROOT/sim/r_none.json 10 page@9 > /tmp/r4.txt
check "no terrain / no route: no errors" '! grep -q "update error" /tmp/r4.txt && grep -q "module MISSING" /tmp/r4.txt && grep -q "PH_WP_S *$" /tmp/r4.txt'
check "no terrain: not stuck loading" 'grep -q "PH_LOADING *0" /tmp/r4.txt'
# 5 numeric surface types
PH_NUMERIC_SURFACE=1 run $ROOT/sim/r_num.json 10 page@9 > /tmp/r5.txt
check "numeric surface types give water" '! grep -q "WQ 0/" /tmp/r5.txt'
# 6 long flight with zoom changes and orientation: no leaks, waypoints sequence
run $ROOT/sim/r_long.json 420 zoom-@30 zoom-@60 zoom+@90 zoom+@100 zoom+@110 orient@150 layers@200 layers@230 zoom-@300 page@419 > /tmp/r6.txt
check "long flight: no errors" '! grep -q "update error\|failed" /tmp/r6.txt'
check "long flight: waypoint advanced" 'grep -qP "DIAG\tWP [3-5]/5" /tmp/r6.txt'
grep -E "simulated|DIAG (WQ|CT|GR|TD|TILES|WP|TILE )" /tmp/r6.txt
# 7 3D body: flat colours without textures; ambient light from the time of day;
#   holder arm hidden once the CAL page moved the phone
echo 'return {textures=false}' > $MOD/phone_user.lua
lua5.1 sim_indicator.lua $ROOT/sim/elements_flat.json > /tmp/r7i.txt
check "textures off: flat body, page valid" 'grep -q "PASS indicator tree" /tmp/r7i.txt && grep -q "texpoly 0," /tmp/r7i.txt'
rm -f $MOD/phone_user.lua
PH_START_TIME=$((23*3600)) run $ROOT/sim/r_night.json 3 > /tmp/r7n.txt
PH_START_TIME=$((6*3600+20*60)) run $ROOT/sim/r_dusk.json 3 > /tmp/r7d.txt
check "light level day / dusk / night" 'grep -q "PH_LIGHT *0" /tmp/r6.txt && grep -q "PH_LIGHT *1" /tmp/r7d.txt && grep -q "PH_LIGHT *2" /tmp/r7n.txt'
echo 'return {night_body=false}' > $MOD/phone_user.lua
PH_START_TIME=$((23*3600)) run $ROOT/sim/r_night2.json 3 > /tmp/r7m.txt
check "night_body=false keeps day colours" 'grep -q "PH_LIGHT *0" /tmp/r7m.txt'
rm -f $MOD/phone_user.lua
check "holder arm shown at the base pose" 'grep -q "PH_MOUNT_OFF *0" /tmp/r6.txt'
# (the CAL page works with the drawn phone only: model = false)
echo 'return {model=false}' > $MOD/phone_user.lua
CAL=$PH_WRITEDIR/Config/SU25A_PHONE_calibration.lua
echo 'return {format=2, dx=0.010, dy=0, dz=0, roll=0, pitch=0, yaw=0, scale=1.0}' > $CAL
run $ROOT/sim/r_cal.json 3 > /tmp/r7c.txt
check "model=false: holder arm hidden after a CAL move" 'grep -q "PH_MOUNT_OFF *1" /tmp/r7c.txt && grep -q "holder arm hidden" /tmp/r7c.txt'
echo 'return {format=1, dx=0.010, dy=0, dz=0, roll=0, pitch=0, yaw=0, scale=1.0}' > $CAL
run $ROOT/sim/r_cal1.json 3 > /tmp/r7o.txt
check "model=false: 0.1.0 calibration file ignored" 'grep -q "calibration file ignored (format 1" /tmp/r7o.txt && grep -q "PH_MOUNT_OFF *0" /tmp/r7o.txt'
rm -f $CAL $MOD/phone_user.lua
# 8 course (CRS): from waypoint names, set with the keys, cleared with BACK
PH_ROUTE_NAMES=",CRS029,IP crs 047,TGT,," run $ROOT/sim/r_crs.json 40 > /tmp/r8a.txt
check "CRS from the waypoint name, name cleaned" 'grep -q "PH_WP_S *WP 2 IP$" /tmp/r8a.txt && grep -q "PH_L3_S *CRS 047  XTK" /tmp/r8a.txt'
check "course line and deviation bar shown, direct line hidden" 'grep -q "PH_OBS_ON *1" /tmp/r8a.txt && grep -q "PH_CDI_ON *1" /tmp/r8a.txt && grep -q "PH_CRS_ON *0" /tmp/r8a.txt'
PH_ROUTE_NAMES=",CRS029" run $ROOT/sim/r_crs0.json 10 > /tmp/r8b.txt
check "on the course: small cross-track error" 'grep -qE "PH_L3_S *CRS 029  XTK [0-9]{1,2} m" /tmp/r8b.txt'
run $ROOT/sim/r_crs1.json 10 crs@3 right@4 right@4.5 down@5 > /tmp/r8c.txt
check "CRS keys: bearing 029 +1 +1 -10 = 021" 'grep -q "PH_CRSM_S *CRS 021" /tmp/r8c.txt && grep -q "PH_MODE *1" /tmp/r8c.txt'
check "left of the course: XTK L, needle right" 'grep -qE "PH_L3_S *CRS 021  XTK [0-9]+ m L" /tmp/r8c.txt && python3 -c "import json;import sys;sys.exit(0 if json.load(open(\"$ROOT/sim/r_crs1.json\"))[\"PH_CDI_X\"]>0 else 1)"'
run $ROOT/sim/r_crs2.json 10 crs@3 right@4:1.4 ok@6 > /tmp/r8d.txt
check "held arrow repeats, OK closes" 'grep -q "PH_MODE *0" /tmp/r8d.txt && python3 -c "
import json,sys
p=json.load(open(\"$ROOT/sim/r_crs2.json\"))
v=int(p[\"PH_CRSM_S\"].split()[1])
sys.exit(0 if 45<=v<=55 else 1)"'
PH_TRACE=PH_WP_S run $ROOT/sim/r_crs5.json 12 crs@3 up@4:1.0 right@6:2.4 > /tmp/r8g.txt
check "turning the course through FROM does not sequence the waypoint" '! grep -q "PH_WP_S=WP 2" /tmp/r8g.txt && grep -q "PH_CDI_FROM *1" /tmp/r8g.txt'
PH_ROUTE_NAMES=",CRS029" run $ROOT/sim/r_crs6.json 40 > /tmp/r8h.txt
PH_ROUTE_NAMES=",CRS029" run $ROOT/sim/r_crs7.json 35 > /tmp/r8i.txt
check "with a course: sequenced after TO, zero XTK without a side" 'grep -q "PH_WP_S *WP 2" /tmp/r8h.txt && grep -q "PH_L3_S *CRS 029  XTK 0 m$" /tmp/r8i.txt'
run $ROOT/sim/r_crs3.json 10 crs@3 back@5 > /tmp/r8e.txt
check "BACK in the course box cancels (no course before: none after)" 'grep -q "PH_L3_S *TRK" /tmp/r8e.txt && grep -q "PH_OBS_ON *0" /tmp/r8e.txt && grep -q "NO COURSE" /tmp/r8e.txt'
echo 'return {units="imperial"}' > $MOD/phone_user.lua
run $ROOT/sim/r_crs4.json 10 crs@3 > /tmp/r8f.txt
check "imperial deviation scale in NM" 'grep -qE "PH_CDI_S *(1|0.5) NM" /tmp/r8f.txt'
rm -f $MOD/phone_user.lua
# 9 temporary points: map cursor -> ENTER (direct) -> BACK (route); MARK; coordinates
run $ROOT/sim/r_cur.json 26 cursor@5 right@6:1.5 up@8:1 ok@10 ok@10.5 back@20 > /tmp/r9a.txt
check "cursor point is a user point, direct, then route resumed" 'grep -q "U1 SET - DIRECT" /tmp/r9a.txt || grep -q "PH_TOAST_S *ROUTE WP 1" /tmp/r9a.txt'
PH_TRACE=PH_WP_S,PH_USR_S,PH_MODE run $ROOT/sim/r_cur2.json 16 cursor@5 right@6:1.5 ok@10 ok@10.5 > /tmp/r9b.txt
check "cursor -> OK -> GO DIRECT: U1 active with its tag, map screen" 'grep -q "^T  15.0 PH_WP_S=U1 | PH_USR_S=DIRECT U1   HOLD OK: ROUTE | PH_MODE=0" /tmp/r9b.txt'
check "user point marker shown" 'grep -q "USER 1 on=1" /tmp/r9b.txt'
run $ROOT/sim/r_mark.json 12 mark@2 mark@3 next@4 > /tmp/r9c.txt
check "MARK saves without going direct" 'grep -q "USER 2 on=1" /tmp/r9c.txt && grep -q "PH_WP_S *WP 2" /tmp/r9c.txt'
marks=""; for i in $(seq 1 10); do marks="$marks mark@$i"; done
PH_TRACE=PH_TOAST_S run $ROOT/sim/r_mark10.json 11 $marks > /tmp/r9d.txt
check "10th mark replaces the oldest of 9" 'grep -q "^T  10.0 PH_TOAST_S=MARK U1 SAVED" /tmp/r9d.txt && grep -q "USER 9 on=1" /tmp/r9d.txt'
run $ROOT/sim/r_ce.json 10 coord@3 ok@5 ok@5.5 > /tmp/r9e.txt
check "coordinates: OK -> GO DIRECT goes to the typed point" 'grep -q "PH_WP_S *U1 COORD" /tmp/r9e.txt && grep -q "PH_MODE *0" /tmp/r9e.txt'
run $ROOT/sim/r_ce2.json 10 coord@3 up@4 > /tmp/r9f.txt
check "coordinates: +10 deg latitude moves the cursor ~1110 km" 'grep -qE "PH_CE_MSG_S *-> BRG 00[0-9]  1[01][0-9]{2} km" /tmp/r9f.txt'
run $ROOT/sim/r_ce3.json 10 coord@3 coord@3.5 coord@4 left@5 left@5.5 left@6 up@6.5 ok@7 > /tmp/r9g.txt
check "MGRS: a wrong band is refused, editor stays open" 'grep -q "EDITOR 37U" /tmp/r9g.txt && grep -q "PH_CE_MSG_S *CHECK BAND" /tmp/r9g.txt && grep -q "PH_MODE *3" /tmp/r9g.txt'
run $ROOT/sim/r_ce4.json 10 coord@3 back@5 > /tmp/r9h.txt
check "coordinates: BACK cancels" 'grep -q "PH_MODE *0" /tmp/r9h.txt && grep -q "PH_CURSOR_ON *0" /tmp/r9h.txt && grep -q "PH_WP_S *WP 1" /tmp/r9h.txt'
run $ROOT/sim/r_ce5.json 10 cursor@3 coord@4 cursor@5 > /tmp/r9i.txt
check "cursor -> coordinates -> cursor" 'grep -q "PH_MODE *2" /tmp/r9i.txt && grep -q "PH_CURSOR_ON *1" /tmp/r9i.txt'
echo 'return {coord_format="MGRS"}' > $MOD/phone_user.lua
run $ROOT/sim/r_ce6.json 6 coord@3 > /tmp/r9j.txt
check "coord_format option" 'grep -q "coordinates MGRS" /tmp/r9j.txt && grep -q "PH_CE_FMT_S *MGRS" /tmp/r9j.txt'
echo 'return {clip=false}' > $MOD/phone_user.lua
PH_ROUTE_NAMES=",CRS029,IP crs 047" run $ROOT/sim/r_ncl.json 45 cursor@3 right@4:2 down@7:2 zoom-@9 orient@10 coord@12 back@13 back@14 crs@20 left@21:1 ok@23 ok@25 down@25.3 ok@25.6 > /tmp/r9k.txt
check "no stencil: modes run without errors" '! grep -q "update error" /tmp/r9k.txt && grep -q "PH_OBS_ON" /tmp/r9k.txt'
echo 'return {model=false}' > $MOD/phone_user.lua
run $ROOT/sim/r_cal2.json 8 crs@2 cal@3 right@4 cal@5 > /tmp/r9l.txt
check "model=false: CAL closes a mode; arrows go to CAL" 'grep -q "PH_MODE *0" /tmp/r9l.txt && ! grep -q "update error" /tmp/r9l.txt'
rm -f $PH_WRITEDIR/Config/SU25A_PHONE_calibration.lua $MOD/phone_user.lua
PH_NO_ROUTE=1 run $ROOT/sim/r_nr.json 10 crs@2 mark@3 back@4 next@5 crs@6 ok@7 > /tmp/r9m.txt
check "no route: MARK, CRS for a user point" '! grep -q "update error" /tmp/r9m.txt && grep -q "NO ACTIVE POINT" /tmp/r9m.txt'
# 11 the five keys: arrows and OK (hold OK = back)
run $ROOT/sim/r_k1.json 5 ok@3 down@4 > /tmp/r11a.txt
check "OK opens the menu, down moves the selection" 'grep -q "PH_MENU_ON *1" /tmp/r11a.txt && grep -q "MENU  2 > GO TO COORDINATES" /tmp/r11a.txt && grep -q "MENU  4   NEXT POINT *WP 1" /tmp/r11a.txt && grep -q "MENU  6   COURSE (CRS) WP 1 *OFF" /tmp/r11a.txt'
run $ROOT/sim/r_k2.json 5 ok@2 ok@3:0.8 > /tmp/r11b.txt
check "holding OK closes the menu" 'grep -q "PH_MENU_ON *0" /tmp/r11b.txt'
PH_TRACE=PH_MODE,PH_MENU_T_S,PH_WP_S,PH_TOAST_S PH_TRACE_N=10 run $ROOT/sim/r_k3.json 8 ok@3 ok@3.5 right@4:1.0 ok@6 ok@6.5 > /tmp/r11c.txt
check "menu -> map point -> move -> OK -> point menu -> GO DIRECT" 'grep -q "^T   6.5 PH_MODE=2 | PH_MENU_T_S=MAP POINT" /tmp/r11c.txt && grep -q "PH_WP_S *U1$" /tmp/r11c.txt && grep -q "U1 SET - DIRECT" /tmp/r11c.txt'
run $ROOT/sim/r_k4.json 9 ok@2 down@2.3 ok@2.6 left@3 left@3.3 up@3.6 ok@4.5 down@5 ok@5.5 > /tmp/r11d.txt
check "coordinates: FORMAT field DDM -> DMS, SAVE AS NEW POINT keeps the route" 'grep -q "PH_CE_FMT_S *DMS" /tmp/r11d.txt && grep -q "EDITOR N 42o57.43" /tmp/r11d.txt -e "EDITOR N 42o57'"'"'" && grep -q "U1 SAVED" /tmp/r11d.txt && grep -q "PH_WP_S *WP 1$" /tmp/r11d.txt && grep -q "PH_MODE *3" /tmp/r11d.txt'
PH_TRACE=PH_L3_S,PH_TOAST_S PH_TRACE_N=10 run $ROOT/sim/r_k5.json 10 ok@2 down@2.1 down@2.2 down@2.3 down@2.4 down@2.5 ok@3 right@3.5 right@3.7 ok@4 ok@5 down@5.1 down@5.2 down@5.3 down@5.4 down@5.5 ok@6 up@6.5 ok@7:0.8 > /tmp/r11e.txt
check "course via the menu: OK keeps 031, hold OK cancels 041 back to 031" 'grep -q "WP 1 COURSE 031" /tmp/r11e.txt && grep -q "^T   7.0 PH_L3_S=CRS 041" /tmp/r11e.txt && grep -q "^T   8.0 PH_L3_S=CRS 031" /tmp/r11e.txt && grep -q "COURSE UNCHANGED" /tmp/r11e.txt'
PH_TRACE=PH_SCALE_S,PH_WP_S PH_TRACE_N=10 run $ROOT/sim/r_k6.json 7 up@2 up@2.5 down@3.5 right@4.5 right@5 left@6 > /tmp/r11f.txt
check "map: up/down zoom, left/right step the points" 'grep -q "^T   3.0 PH_SCALE_S=500 m" /tmp/r11f.txt && grep -q "^T   4.0 PH_SCALE_S=1 km" /tmp/r11f.txt && grep -q "^T   5.0 PH_SCALE_S=1 km | PH_WP_S=WP 3 TGT" /tmp/r11f.txt && grep -q "^T   6.5 PH_SCALE_S=1 km | PH_WP_S=WP 2 IP" /tmp/r11f.txt'
PH_TRACE=PH_SCREEN,PH_WP_S PH_TRACE_N=10 run $ROOT/sim/r_k7.json 6 ok@2 up@2.3 up@2.5 ok@3 left@4.5 > /tmp/r11g.txt
check "SCREEN OFF from the menu; a key only wakes it" 'grep -q "^T   4.0 PH_SCREEN=0" /tmp/r11g.txt && grep -q "^T   5.0 PH_SCREEN=1 | PH_WP_S=WP 1" /tmp/r11g.txt'
PH_TRACE=PH_VIS PH_TRACE_N=10 run $ROOT/sim/r_k8.json 6 ok@2 up@2.3 ok@3 ok@4.5 > /tmp/r11h.txt
check "HIDE PHONE from the menu; OK shows it again" 'grep -q "^T   4.0 PH_VIS=0" /tmp/r11h.txt && grep -q "^T   5.0 PH_VIS=1" /tmp/r11h.txt'
# (3D model, the default: the menu ends DIAG PAGE, SCREEN OFF, HIDE PHONE)
PH_TRACE=PH_PAGE PH_TRACE_N=10 run $ROOT/sim/r_k9.json 6 ok@2 up@2.2 up@2.4 up@2.6 ok@3.2 ok@4.5 > /tmp/r11i.txt
check "DIAG PAGE from the menu; OK back to the map" 'grep -q "^T   4.0 PH_PAGE=0" /tmp/r11i.txt && grep -q "^T   5.0 PH_PAGE=1" /tmp/r11i.txt'
# (drawn phone, model = false: PHONE POSITION (CAL) and RESET PHONE POSITION before SCREEN OFF)
echo 'return {model=false}' > $MOD/phone_user.lua
rm -f $PH_WRITEDIR/Config/SU25A_PHONE_calibration.lua
PH_TRACE=PH_PAGE PH_TRACE_N=10 run $ROOT/sim/r_k9b.json 6 ok@2 up@2.2 up@2.4 up@2.6 up@2.8 ok@3.2 ok@4.5 > /tmp/r11i2.txt
check "model=false: DIAG PAGE one row further up" 'grep -q "^T   4.0 PH_PAGE=0" /tmp/r11i2.txt && grep -q "^T   5.0 PH_PAGE=1" /tmp/r11i2.txt'
PH_TRACE=PH_PAGE,PH_CAL_ITEM PH_TRACE_N=10 run $ROOT/sim/r_k10.json 8 ok@2 up@2.2 up@2.4 up@2.6 ok@3 ok@4 right@4.5 ok@5:0.8 > /tmp/r11j.txt
check "model=false: PHONE POSITION from the menu: OK next item, hold OK saves and exits" 'grep -q "^T   4.5 PH_PAGE=2 | PH_CAL_ITEM=2" /tmp/r11j.txt && grep -q "^T   6.0 PH_PAGE=1" /tmp/r11j.txt && grep -q "scale=1.0100" $PH_WRITEDIR/Config/SU25A_PHONE_calibration.lua'
run $ROOT/sim/r_k11.json 4 ok@2 up@2.2 up@2.4 up@2.6 ok@3 > /tmp/r11k.txt
run $ROOT/sim/r_k12.json 5 ok@2 up@2.2 up@2.4 up@2.6 ok@3 ok@3.5 > /tmp/r11l.txt
check "model=false: RESET PHONE POSITION asks for a second OK, then resets" 'grep -q "MENU 12 > OK AGAIN: RESET POSITION" /tmp/r11k.txt && grep -q "PHONE POSITION RESET" /tmp/r11l.txt && grep -q "scale=1.0000" $PH_WRITEDIR/Config/SU25A_PHONE_calibration.lua'
rm -f $PH_WRITEDIR/Config/SU25A_PHONE_calibration.lua $MOD/phone_user.lua
run $ROOT/sim/r_k13.json 4 ok@2 down@2.1 down@2.2 down@2.3 down@2.4 down@2.5 down@2.6 down@2.7 down@2.8 ok@3.0 ok@3.4 > /tmp/r11m.txt
check "a setting row keeps the menu open with the new value" 'grep -q "PH_MENU_ON *1" /tmp/r11m.txt && grep -q "MENU  9 > BRIGHTNESS *NIGHT" /tmp/r11m.txt'
PH_TRACE=PH_WP_S,PH_TOAST_S PH_TRACE_N=20 run $ROOT/sim/r_k14.json 10 ok@2 ok@2.5 right@3 ok@3.5 ok@4 ok@6:0.8 > /tmp/r11n.txt
check "on a user point, holding OK on the map returns to the route" 'grep -q "^T   5.0 PH_WP_S=U1" /tmp/r11n.txt && grep -q "^T   7.0 PH_WP_S=WP 1 | PH_TOAST_S=ROUTE WP 1" /tmp/r11n.txt'
PH_TRACE=PH_MODE,PH_CUR1_S PH_TRACE_N=2 run $ROOT/sim/r_k15.json 6 ok@2 right@2.5:2.5 > /tmp/r11o.txt
check "a key still held when the screen changes does not act on the new screen" 'grep -q "^T   2.6 PH_MODE=2 | PH_CUR1_S=BRG 209  [0-9]* m" /tmp/r11o.txt && grep -qE "^T   5.0 PH_MODE=2 \| PH_CUR1_S=BRG 209  (49|50|51)0 m" /tmp/r11o.txt'
# 12 keypad digits (optional keys): UFC-style typing of coordinates and courses
seq="ok@2 down@2.2 ok@2.5"; t=3.0
for d in 4 2 1 0 5 0 0 6 0 4 1 3 0 2 5 0; do seq="$seq k$d@$t"; t=$(python3 -c "print(round($t+0.15,2))"); done
run $ROOT/sim/r_kp1.json 7 $seq ok@6 > /tmp/r12a.txt
check "keypad: a whole DDM coordinate typed (6 = E), keypad on the screen, OK opens the point menu" 'grep -q "EDITOR N 42o10.500'"'"'__ / E 041o30.250'"'"'_" /tmp/r12a.txt && grep -q "PH_MENU_T_S *COORDINATES" /tmp/r12a.txt && grep -q "PH_KP_ON *0" /tmp/r12a.txt'
run $ROOT/sim/r_kp1b.json 5.5 $seq > /tmp/r12a2.txt
check "keypad shown while editing" 'grep -q "PH_KP_ON *1" /tmp/r12a2.txt && grep -q "PH_MODE *3" /tmp/r12a2.txt'
run $ROOT/sim/r_kp2.json 6 ok@2 down@2.2 ok@2.5 left@3 k8@3.3 k4@3.5 k2@3.7 k7@3.9 > /tmp/r12b.txt
check "keypad: 8 = S on the hemisphere, 7 refused on tens of minutes" 'grep -q "EDITOR S 42o" /tmp/r12b.txt && grep -q "0-5 HERE" /tmp/r12b.txt'
PH_TRACE=PH_CRSM_S PH_TRACE_N=4 run $ROOT/sim/r_kp3.json 5 crs@2 k2@2.5 k7@2.8 k0@3.1 ok@3.5 > /tmp/r12c.txt
check "keypad: course 2 7 0 typed (shown as CRS 2__, 27_)" 'grep -q "CRS 2__" /tmp/r12c.txt && grep -q "CRS 27_" /tmp/r12c.txt && grep -q "PH_L3_S *CRS 270  XTK" /tmp/r12c.txt'
run $ROOT/sim/r_kp4.json 5 crs@2 k4@2.5 k5@2.8 ok@3.5 > /tmp/r12d.txt
check "keypad: two digits and OK give 045" 'grep -q "PH_L3_S *CRS 045" /tmp/r12d.txt && grep -q "WP 1 COURSE 045" /tmp/r12d.txt'
seq="coord@2 coord@2.3 coord@2.6"; t=3.0
for d in 1 2 3 4 5 6 7 8 9 0; do seq="$seq k$d@$t"; t=$(python3 -c "print(round($t+0.15,2))"); done
run $ROOT/sim/r_kp5.json 6 $seq > /tmp/r12e.txt
check "keypad: MGRS easting and northing typed" 'grep -q "EDITOR 37T EH________ / 12345 67890___" /tmp/r12e.txt'
run $ROOT/sim/r_kp6.json 4 k5@2 > /tmp/r12f.txt
run $ROOT/sim/r_kp7.json 6 coord@2 coord@2.3 coord@2.6 left@3 k3@3.3 > /tmp/r12g.txt
run $ROOT/sim/r_kp8.json 6 coord@2 left@2.5 left@2.8 k3@3.3 > /tmp/r12h.txt
check "keypad: hints on the map, on a letter and on FORMAT" 'grep -q "KEYPAD: COORDINATES OR COURSE" /tmp/r12f.txt && grep -q "LETTER: UP / DOWN" /tmp/r12g.txt && grep -q "FORMAT: UP / DOWN" /tmp/r12h.txt'
PH_TRACE=PH_KP_HL PH_TRACE_N=1 run $ROOT/sim/r_kp9.json 4 coord@2 k5@3 > /tmp/r12i.txt
check "keypad: the used key lights up for a moment" 'grep -q "^T   3.1 PH_KP_HL=5" /tmp/r12i.txt && grep -q "^T   3.5 PH_KP_HL=0" /tmp/r12i.txt'
# 10 magnetic bearings: variation from the base data once its sign convention is proven
echo 'return {bearings="magnetic"}' > $MOD/phone_user.lua
PH_ROUTE_NAMES=",,IP CRS041" PH_TRACE=PH_L3_S run $ROOT/sim/r_mag.json 70 page@69 > /tmp/r10a.txt
check "magnetic: variation +6 taken, bearings marked M" 'grep -q "magnetic variation +6.0 deg" /tmp/r10a.txt && grep -q "VAR +6.0" /tmp/r10a.txt && grep -q "^T  50.0 PH_L3_S=CRS 041M  XTK [0-9]* m" /tmp/r10a.txt'
PH_MAG_CCW=1 PH_TRACE=PH_L3_S run $ROOT/sim/r_mag2.json 300 page@299 > /tmp/r10b.txt
check "magnetic: other sign convention never taken, stays true" '! grep -q "magnetic variation" /tmp/r10b.txt && grep -q "VAR ?" /tmp/r10b.txt && grep -q "^T 200.0 PH_L3_S=TRK 157  BRG 157" /tmp/r10b.txt'
rm -f $MOD/phone_user.lua
# 13 texts as DCS keeps them: a text that reads as a number becomes a number and
# a "%s" element then crashes the game (0.5.0: menu value "279" of COURSE (CRS))
if [ -n "$PH_TEXT_CHECK" ]; then
run $ROOT/sim/r_t1.json 10 crs@2 right@3 right@3.5 ok@5 ok@7 > /tmp/r13a.txt
check "0.5.0 crash: a true course in the menu is a number element" 'grep -q "TEXTCHECK PASS" /tmp/r13a.txt && grep -qE "MENU  6   COURSE \(CRS\) WP 1 +031$" /tmp/r13a.txt && grep -q "PH_CRSM_S *CRS 031" /tmp/r13a.txt'
run $ROOT/sim/r_t2.json 8 coord@2 k4@3 k2@3.3 k1@3.6 > /tmp/r13b.txt
check "coordinate digits are number elements" 'grep -q "TEXTCHECK PASS" /tmp/r13b.txt && grep -q "EDITOR N 42o1" /tmp/r13b.txt'
echo 'return {bearings="magnetic"}' > $MOD/phone_user.lua
run $ROOT/sim/r_t3.json 70 crs@62 right@63 ok@65 ok@67 > /tmp/r13c.txt
check "magnetic course in the menu stays text (M)" 'grep -q "TEXTCHECK PASS" /tmp/r13c.txt && grep -qE "MENU  6   COURSE \(CRS\) WP [0-9]+ +[0-9]{3}M$" /tmp/r13c.txt'
rm -f $MOD/phone_user.lua
PH_NUMERIC_TOWNS=1 run $ROOT/sim/r_t4.json 30 > /tmp/r13d.txt
check "town names that read as numbers get a # (guard)" 'grep -q "TEXTCHECK PASS" /tmp/r13d.txt && grep -q "reads as a number, shown as .#" /tmp/r13d.txt'
for seed in 101 202 303; do PH_FUZZ=$seed run $ROOT/sim/r_fz$seed.json 300 > /tmp/r13f$seed.txt; done
check "random keys and clicks (3 x 300 s): no text problem, no update error" '! grep -q "update error" /tmp/r13f*.txt && test $(grep -l "TEXTCHECK PASS" /tmp/r13f*.txt | wc -l) -eq 3'
check "no run gave a parameter text DCS would read as a number" '! grep -l "TEXTCHECK FAIL" /tmp/r[0-9]*.txt'
fi
# 14 3D model (0.6.0, the default): the phone stays at its base pose - a calibration
#    file is not applied, the CAL key only answers with a toast and the menu has no
#    CAL rows; the page draws no body slices and the main panel carries the model.
#    model = false gives back the drawn phone, the CAL page and no main panel.
CAL=$PH_WRITEDIR/Config/SU25A_PHONE_calibration.lua
echo 'return {format=2, dx=0.010, dy=0, dz=0, roll=0, pitch=0, yaw=0, scale=1.0}' > $CAL
PH_TRACE=PH_TOAST_S run $ROOT/sim/r_m1.json 6 cal@2 ok@4 > /tmp/r14a.txt
check "3D model: calibration file not applied, phone at the base pose" 'grep -q "3D model on (position fixed, CAL off)" /tmp/r14a.txt && grep -q "PH_MOUNT_OFF *0" /tmp/r14a.txt && ! grep -q "calibration loaded" /tmp/r14a.txt'
check "3D model: CAL key answered with a toast, no CAL rows in the menu" 'grep -q "PH_TOAST_S=3D MODEL: POSITION FIXED" /tmp/r14a.txt && ! grep -q "calibration mode=true" /tmp/r14a.txt && grep -q "^MENU 12   HIDE PHONE" /tmp/r14a.txt && ! grep -q "PHONE POSITION" /tmp/r14a.txt'
lua5.1 sim_indicator.lua $ROOT/sim/elements_model.json > /tmp/r14i.txt
check "3D model: page without body slices, main panel with the model" 'grep -q "PASS indicator tree" /tmp/r14i.txt && grep -q "(3D model Shapes/SU25A_PHONE_MODEL.edm)" /tmp/r14i.txt && grep -q "PASS device_init: model true, main panel SU25A_PHONE_MODEL, 168 click boxes" /tmp/r14i.txt'
echo 'return {model=false}' > $MOD/phone_user.lua
run $ROOT/sim/r_m2.json 6 ok@4 > /tmp/r14b.txt
check "model=false: calibration applied, CAL rows back" 'grep -q "calibration loaded dx=0.0100" /tmp/r14b.txt && grep -q "PH_MOUNT_OFF *1" /tmp/r14b.txt && grep -q "PHONE POSITION (CAL)" /tmp/r14b.txt && grep -q "RESET PHONE POSITION" /tmp/r14b.txt'
lua5.1 sim_indicator.lua $ROOT/sim/elements_slices.json > /tmp/r14j.txt
check "model=false: drawn phone (body slices), no main panel" 'grep -q "PASS indicator tree" /tmp/r14j.txt && grep -qE "elements \([0-9]+ body slices\)" /tmp/r14j.txt && grep -q "PASS device_init: model false, main panel none" /tmp/r14j.txt'
python3 -I - /tmp/r14i.txt /tmp/r14j.txt > /tmp/r14n.txt <<'PY'
import re, sys
n = [int(re.search(r"built: (\d+) elements", open(f).read()).group(1)) for f in sys.argv[1:]]
print(n[0], n[1])
sys.exit(0 if n[1] > n[0] else 1)
PY
more=$?
check "model=false page has more elements (the body slices)" 'test $more -eq 0'
rm -f $CAL $MOD/phone_user.lua
# 15 clicks on the screen (0.7.0, 3D model): cfg.click boxes -> keys of what is shown
#    (tap<x>/<y> = a click at x/y phone mm)
PH_TRACE=PH_MENU_ON run $ROOT/sim/r_c1.json 4 tap28.2/61@2 tap0/-40@3 > /tmp/r15a.txt
check "click: the menu button opens the menu, a click beside it closes it" 'grep -q "^T   2.0 PH_MENU_ON=1" /tmp/r15a.txt && grep -q "^T   3.0 PH_MENU_ON=0" /tmp/r15a.txt'
PH_TRACE=PH_PAGE run $ROOT/sim/r_c2.json 5 tap28.2/61@2 tap0/8.7@3 tap0/0@4 > /tmp/r15b.txt
check "click: menu row DIAG PAGE, a click on the DIAG page goes back" 'grep -q "^T   3.0 PH_PAGE=0" /tmp/r15b.txt && grep -q "^T   5.0 PH_PAGE=1" /tmp/r15b.txt'
run $ROOT/sim/r_c3.json 4 tap28.2/61@2 tap0/14.3@3 > /tmp/r15c.txt
check "click: a setting row changes it and the menu stays (BRIGHTNESS DIM)" 'grep -qE "^MENU  9 > BRIGHTNESS +DIM" /tmp/r15c.txt'
run $ROOT/sim/r_c4.json 6 coord@2 k2@3 k4@3.2 k1@3.4 right@3.6 k3@3.8 left@4 k7@4.2 > /tmp/r15d.txt
run $ROOT/sim/r_c5.json 6 coord@2 tap0/-11@3 tap-19.5/-19.9@3.2 tap-19.5/-11@3.4 tap19.5/-37.7@3.6 tap19.5/-11@3.8 tap-19.5/-37.7@4 tap-19.5/-28.8@4.2 > /tmp/r15e.txt
run $ROOT/sim/r_c6.json 6 coord@2 > /tmp/r15f.txt
check "click: keypad keys (digits, < >) type exactly as the keys do" 'test "$(grep ^EDITOR /tmp/r15d.txt)" = "$(grep ^EDITOR /tmp/r15e.txt)" && test "$(grep ^EDITOR /tmp/r15d.txt)" != "$(grep ^EDITOR /tmp/r15f.txt)"'
PH_TRACE=PH_TOAST_S run $ROOT/sim/r_c7.json 6 coord@2 tap22/-45@3 tap0/-13@4 > /tmp/r15g.txt
check "click: OK button in the coordinate editor, then a row of its menu (SAVE AS NEW POINT)" 'grep -q "PH_TOAST_S=U1 SAVED" /tmp/r15g.txt'
PH_TRACE=PH_SCALE_S run $ROOT/sim/r_c8.json 5 tap28.2/22@2 tap28.2/22@3 tap28.2/11.5@4 > /tmp/r15h.txt
check "click: zoom + / - buttons" 'grep -q "^T   1.0 PH_SCALE_S=2 km" /tmp/r15h.txt && grep -q "^T   3.0 PH_SCALE_S=500 m" /tmp/r15h.txt && grep -q "^T   4.0 PH_SCALE_S=1 km" /tmp/r15h.txt'
PH_TRACE=PH_SCREEN,PH_MENU_ON run $ROOT/sim/r_c9.json 6 tap28.2/61@2 tap0/3.1@3 tap28.2/61@4 > /tmp/r15i.txt
check "click: SCREEN OFF row, then a click only wakes the screen" 'grep -q "^T   3.0 PH_SCREEN=0" /tmp/r15i.txt && grep -q "^T   5.0 PH_SCREEN=1 | PH_MENU_ON=0" /tmp/r15i.txt'
# 16 touch BACK / OK and the rest of the keys by touch (0.7.1, 3D model):
#    BACK (x -22) and OK (x 22) at y -45 while a menu or a box is open; the keypad
#    in the course box; the map cursor arrows; the FORMAT field; NEXT POINT rows.
#    Main menu row i is at y 61.9 - (i - 0.5) x 5.6.
PH_TRACE=PH_MENU_ON,PH_MODE,PH_SOFT_ON run $ROOT/sim/r_s1.json 5 tap28.2/61@2 tap22/-45@3 tap-22/-45@4 > /tmp/r16a.txt
check "touch: OK takes the selected menu row (GO TO MAP POINT), BACK leaves the cursor" 'grep -q "^T   2.0 PH_MENU_ON=1 | PH_MODE=0 | PH_SOFT_ON=1" /tmp/r16a.txt && grep -q "^T   3.0 PH_MENU_ON=0 | PH_MODE=2 | PH_SOFT_ON=1" /tmp/r16a.txt && grep -q "^T   4.0 PH_MENU_ON=0 | PH_MODE=0 | PH_SOFT_ON=0" /tmp/r16a.txt'
PH_TRACE=PH_MENU_ON,PH_SOFT_ON run $ROOT/sim/r_s2.json 4 tap28.2/61@2 tap-22/-45@3 > /tmp/r16b.txt
check "touch: BACK closes the menu" 'grep -q "^T   3.0 PH_MENU_ON=0 | PH_SOFT_ON=0" /tmp/r16b.txt'
PH_TRACE=PH_KP_ON,PH_TOAST_S,PH_MODE run $ROOT/sim/r_s3.json 6 tap28.2/61@2 tap0/31.1@3 tap0/-37.7@4 tap19.5/-28.8@4.2 tap0/-37.7@4.4 tap22/-45@5 > /tmp/r16c.txt
check "touch: course box keypad 0 9 0, OK sets COURSE 090" 'grep -q "^T   3.0 PH_KP_ON=1 .*PH_MODE=1" /tmp/r16c.txt && grep -q "PH_TOAST_S=WP 1 COURSE 090 | PH_MODE=0" /tmp/r16c.txt'
PH_TRACE=PH_TOAST_S,PH_MODE run $ROOT/sim/r_s4.json 6 tap28.2/61@2 tap0/31.1@3 tap19.5/-11@4 tap-22/-45@5 > /tmp/r16d.txt
check "touch: BACK cancels the course box" 'grep -q "^T   5.0 PH_TOAST_S=NO COURSE | PH_MODE=0" /tmp/r16d.txt'
PH_TRACE=PH_MODE,PH_MENU_ON,PH_DPAD_ON,PH_CUR1_S run $ROOT/sim/r_s5.json 8 tap28.2/61@2 tap0/59.1@3 tap0/-20.6@4 tap0/-20.6@4.2 tap-22/-27.6@4.4 tap0/40@5.5 tap-22/-45@6.5 > /tmp/r16e.txt
python3 -I - /tmp/r16e.txt > /tmp/r16e2.txt <<'PY'
import sys
t = {l[:8]: l.strip() for l in open(sys.argv[1]) if l.startswith("T ")}
cur = lambda k: t[k].split("PH_CUR1_S=")[1]
ok = (t["T   3.0 "].startswith("T   3.0 PH_MODE=2 | PH_MENU_ON=0 | PH_DPAD_ON=1") and cur("T   3.0 ").endswith(" m")
      and cur("T   5.0 ").endswith(" km") and t["T   6.0 "].startswith("T   6.0 PH_MODE=2 | PH_MENU_ON=0")
      and t["T   7.0 "].startswith("T   7.0 PH_MODE=0 | PH_MENU_ON=0 | PH_DPAD_ON=0"))
print(*t.values(), sep="\n")
sys.exit(0 if ok else 1)
PY
moved=$?
check "touch: cursor arrows move the cursor, a tap on the map beside them does nothing, BACK leaves" 'test $moved -eq 0'
PH_TRACE=PH_CE_FMT_S,PH_MODE,PH_MENU_ON run $ROOT/sim/r_s6.json 5 coord@2 tap0/59.1@3 tap0/51.6@4 > /tmp/r16f.txt
python3 -I - /tmp/r16f.txt <<'PY'
import sys
t = {l[:8]: l for l in open(sys.argv[1]) if l.startswith("T ")}
f = lambda k: t[k].split("PH_CE_FMT_S=")[1].split(" |")[0]
sys.exit(0 if f("T   2.0 ") != f("T   3.0 ") and "PH_MODE=3 | PH_MENU_ON=0" in t["T   4.0 "] else 1)
PY
fmt=$?
check "touch: the FORMAT field changes the format; the characters do not open a menu" 'test $fmt -eq 0'
PH_TRACE=PH_TOAST_S run $ROOT/sim/r_s7.json 4 tap28.2/61@2 tap0/42.3@3 > /tmp/r16g.txt
check "touch: NEXT POINT row steps to the next point, the menu stays" 'grep -qE "^MENU  4 > NEXT POINT +WP 2" /tmp/r16g.txt && grep -q "PH_TOAST_S=WP 2" /tmp/r16g.txt && grep -q "PH_MENU_ON *1" /tmp/r16g.txt'
PH_TRACE=PH_MODE,PH_SCALE_S run $ROOT/sim/r_s9.json 5 tap28.2/61@2 tap0/59.1@3 tap28.2/22@4 > /tmp/r16i.txt
check "touch: zoom + works in the map cursor" 'grep -q "^T   3.0 PH_MODE=2 | PH_SCALE_S=2 km" /tmp/r16i.txt && grep -q "^T   4.0 PH_MODE=2 | PH_SCALE_S=1 km" /tmp/r16i.txt'
echo 'return {model=false}' > $MOD/phone_user.lua
PH_TRACE=PH_KP_ON,PH_SOFT_ON run $ROOT/sim/r_s8.json 3 crs@2 > /tmp/r16h.txt
rm -f $MOD/phone_user.lua
check "model=false: no touch buttons, no keypad in the course box" 'grep -q "^T   2.0 PH_KP_ON=0 | PH_SOFT_ON=0" /tmp/r16h.txt'
echo "failures: $fails"
exit $fails
