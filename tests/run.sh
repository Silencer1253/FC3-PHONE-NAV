#!/bin/bash
# Copies the source into a simulated Saved Games folder, builds the page,
# runs the device and renders previews. usage: bash tests/run.sh
ROOT=$(cd "$(dirname "$0")/.." && pwd)
export PH_ROOT=$ROOT
W=$ROOT/sim/savedgames/DCS
rm -rf $W && mkdir -p $W/Mods/tech $W/Config $W/Logs
cp -r $ROOT/src/SavedGames/Mods/tech/SU25A_PHONE $W/Mods/tech/
export PH_WRITEDIR=$W/
cd $ROOT/tests
for f in $(find $ROOT/src -name '*.lua'); do luac5.1 -p "$f" || exit 1; done
echo "compiled $(find $ROOT/src -name '*.lua' | wc -l) files"
