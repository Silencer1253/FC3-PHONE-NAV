-- Per-aircraft configuration: model file, pose, calibration and geometry file
-- names, shake profile. usage: lua5.1 aircraft.lua <SU25A_PHONE folder>
local root=arg[1]
local shapes={["Su-25"]="SU25A_PHONE_MODEL",["Su-25T"]="FC3_PHONE_SU25T",["Su-27"]="FC3_PHONE_LEFT",
    ["J-11A"]="FC3_PHONE_LEFT",["Su-33"]="FC3_PHONE_SU33",["MiG-29A"]="FC3_PHONE_MIG29",
    ["MiG-29G"]="FC3_PHONE_MIG29",["MiG-29S"]="FC3_PHONE_MIG29"}
local entry=io.open(root.."/entry.lua"):read("*a")
local init=io.open(root.."/Cockpit/Scripts/device_init.lua"):read("*a")
local bad,seen=0,{}
local function check(ok,what) if not ok then bad=bad+1;print("FAIL "..what) end end
for name,shape in pairs(shapes) do
    function get_aircraft_type() return name end
    local c=dofile(root.."/Cockpit/Scripts/config.lua")
    check(c.shape==shape,name.." shape "..tostring(c.shape))
    local f=io.open(root.."/Shapes/"..c.shape..".edm","rb")
    check(f,name.." model file");if f then f:close() end
    check(entry:find('["'..name..'"]',1,true),name.." entry.lua")
    check(init:find('"'..name..'"',1,true),name.." device_init.lua")
    check(not seen[c.calibration] and not seen[c.override],name.." shares a settings file")
    seen[c.calibration],seen[c.override]=true,true
    local attack=name=="Su-25" or name=="Su-25T"
    check((c.shake.sonic_kick==nil)==attack and (c.shake.buffet_speed>0)==attack,name.." shake profile")
    check((c.pose==nil)==(name=="Su-25"),name.." pose")
    print(string.format("%-8s %s %s %s",name,c.shape,c.calibration,c.override))
end
-- defaults without a phone_user.lua
local cfg=dofile(root.."/Cockpit/Scripts/config.lua")
local o=dofile(root.."/Cockpit/Scripts/options.lua")(root.."/Cockpit/Scripts/")
check(o.user_file or (cfg.brightness_names[o.brightness]=="50%" and cfg.brightness[o.brightness]==128),"default brightness")
check(o.user_file or o.shake=="normal","default shake")
print(bad==0 and "PASS aircraft" or "FAIL aircraft")
os.exit(bad==0 and 0 or 1)
