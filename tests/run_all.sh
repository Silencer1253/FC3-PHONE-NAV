#!/bin/bash
# Every offline check, against the built package (python3 build.py first).
ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=$(sed -n 's/^VERSION = "\(.*\)"$/\1/p' "$ROOT/build.py")
B=$ROOT/build/SU25A_PHONE_v${VERSION}_Release
test -d "$B" || { echo "no build for $VERSION: run python3 build.py first"; exit 1; }
W=$ROOT/sim/savedgames/DCS
rm -rf $ROOT/sim/savedgames && mkdir -p $W/Mods/tech $W/Config $W/Logs
cp -r $B/SavedGames/Mods/tech/SU25A_PHONE $W/Mods/tech/
export PH_ROOT=$ROOT PH_WRITEDIR=$W/
cd $ROOT/tests
fails=0
step() { local name=$1; shift; if "$@" > /tmp/ph_$name.txt 2>&1; then echo "OK   $name $(grep -c '^PASS' /tmp/ph_$name.txt) PASS"; else echo "FAIL $name"; grep -E 'FAIL|rror' /tmp/ph_$name.txt | head -5; fails=$((fails+1)); fi; }
compile() { local bad=0; while IFS= read -r -d '' f; do luac5.1 -p "$f" || bad=$((bad+1)); done < <(find $B -name '*.lua' -print0); echo "PASS $(find $B -name '*.lua' | wc -l) files compiled"; return $bad; }
manifest() { python3 -I - "$B" <<'PY'
import hashlib, json, os, sys
root = sys.argv[1]
m = json.load(open(os.path.join(root, "package-manifest.json"), encoding="utf-8"))
listed = {e["path"] for e in m["files"]}
bad = [e["path"] for e in m["files"] if hashlib.sha256(open(os.path.join(root, e["path"]), "rb").read()).hexdigest() != e["sha256"]]
on_disk = set()
for r, _, fs in os.walk(root):
    for f in fs:
        p = os.path.relpath(os.path.join(r, f), root).replace(os.sep, "/")
        if p != "package-manifest.json":
            on_disk.add(p)
previews = set(m.get("previews", []))
print("PASS manifest hashes" if not bad else "FAIL hashes " + str(bad))
print("PASS manifest complete" if on_disk == listed | previews and not (listed & previews) and all(p.startswith("Preview/") for p in previews)
      else "FAIL unlisted " + str(sorted(on_disk ^ (listed | previews))))
ascii_bad = [p for p in listed if p.startswith("SavedGames/") and p.endswith(".lua") and any(b > 126 for b in open(os.path.join(root, p), "rb").read())]
print("PASS runtime files ASCII" if not ascii_bad else "FAIL non-ASCII " + str(ascii_bad))
sys.exit(1 if bad or on_disk != listed | previews or ascii_bad else 0)
PY
}
step luac compile
step manifest manifest
step inputs lua5.1 sim_inputs.lua $B
step aircraft lua5.1 aircraft.lua $B/SavedGames/Mods/tech/SU25A_PHONE
step update lua5.1 update_check.lua $B/SavedGames /sim
step page lua5.1 sim_indicator.lua $ROOT/sim/elements.json
step model python3 -I model_check.py $B/SavedGames/Mods/tech/SU25A_PHONE
# fit in the game's cockpit: only with the mesh made from the game files (see previews.sh)
if [ -f $ROOT/sim/su25_cockpit.npz ]; then step fit python3 -I fit_check.py $B/SavedGames/Mods/tech/SU25A_PHONE $ROOT/sim/su25_cockpit.npz; fi
# every device run below checks its texts as DCS keeps them (digit-only text becomes a number)
step text_formats bash -c "python3 -I text_formats.py $ROOT/sim/elements.json $ROOT/sim/text_formats.txt && echo PASS text formats"
export PH_TEXT_CHECK=$ROOT/sim/text_formats.txt
echo 'return {clip=false}' > $W/Mods/tech/SU25A_PHONE/phone_user.lua
step page_noclip bash -c "lua5.1 sim_indicator.lua $ROOT/sim/elements_noclip.json && grep -q 'COMPARE 0 REWRITE 0' /tmp/ph_page_noclip.txt 2>/dev/null; lua5.1 sim_indicator.lua /dev/null | grep -q 'COMPARE 0 REWRITE 0' && echo PASS no stencil"
echo 'return {after_posteffects=true}' > $W/Mods/tech/SU25A_PHONE/phone_user.lua
step page_after env PH_AFTER=1 lua5.1 sim_indicator.lua $ROOT/sim/elements_after.json
rm -f $W/Mods/tech/SU25A_PHONE/phone_user.lua
step device bash -c "lua5.1 sim_device.lua $ROOT/sim/params_nav.json 20 | tee /tmp/ph_dev.txt | grep -q 'PH_DIST_S *[0-9]' && ! grep -q 'update error' /tmp/ph_dev.txt && grep -q 'TEXTCHECK PASS' /tmp/ph_dev.txt && echo PASS device"
step coords bash -c "lua5.1 sim_coords.lua $B/SavedGames/Mods/tech/SU25A_PHONE/Cockpit/Scripts/Systems/coords.lua > /tmp/ph_coords.jsonl && grep '^PASS' /tmp/ph_coords.jsonl && python3 -I check_coords.py /tmp/ph_coords.jsonl"
step robust bash robust.sh
grep 'elements ' /tmp/ph_page.txt
echo "failures: $fails"
exit $fails
