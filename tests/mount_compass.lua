-- From repository root: lua5.1 tests/mount_compass.lua [drawn] [off]
local S=dofile("tests/stub_common.lua")
require("lfs").dir=nil -- no terrain files in this test
S.WRITEDIR=os.getenv("PH_WRITEDIR") or "src/SavedGames/"
local base=S.WRITEDIR.."Mods/tech/SU25A_PHONE/Cockpit/Scripts/"
local cfg=dofile(base.."config.lua")
local drawn,off=arg[1]=="drawn",arg[2]=="off"
local original=loadfile
function loadfile(path,...)
    if path:match("/phone_user.lua$") then
        return function() return {model=not drawn,shake=off and "off" or "strong"} end
    end
    return original(path,...)
end
local v,params={},{}
function get_param_handle(k)
    return {get=function() return params[k] or 0 end,set=function(_,x) params[k]=x end}
end
function GetSelf() return {listen_command=function() end} end
function make_default_activity(dt) assert(dt==0.05) end
function get_base_data() return v end
function v.getSelfCoordinates() return 15,1000,25 end
function v.getSelfVelocity() return 0,0,v.gs end
function v.getIndicatedAirSpeed() return v.ias end
function v.getMachNumber() return v.mach end
function v.getVerticalAcceleration() return v.g end
function v.getLateralAcceleration() return v.lat end
function v.getAngleOfAttack() return math.rad(v.aoa) end
function v.getWOW_RightMainLandingGear() return v.right end
function v.getWOW_LeftMainLandingGear() return v.left end
local axes={"PH_SHK_PITCH","PH_SHK_ROLL","PH_SHK_YAW"}
local panel={"PH_MNT_PITCH","PH_MNT_ROLL","PH_MNT_YAW"}
local limits={cfg.shake.max_pitch,cfg.shake.max_roll,cfg.shake.max_yaw}
local function sample(n,moving)
    local peaks={0,0,0}
    for i=1,n do
        update()
        for j,k in ipairs(axes) do
            if not drawn then
                local signal=params[panel[j]]
                assert(signal>0.1 and signal<0.9)
                assert(math.abs((signal-0.5)*math.rad(5)/0.4-params[k])<1e-10,k)
            end
            peaks[j]=math.max(peaks[j],math.abs(params[k]))
            assert(peaks[j]<=math.rad(limits[j])+1e-6,k)
        end
    end
    for j,k in ipairs(axes) do assert((peaks[j]>0)==moving,k.." peak="..peaks[j]) end
end
local function menu(label)
    if params.PH_MENU_ON==0 then SetCommand(32482,1);SetCommand(32488,1) end
    for i=1,params.PH_MENU_N do
        if params["PH_MENU_"..i.."_S"]==label then
            local row=math.floor((cfg.click.top-cfg.menu.main_top-cfg.menu.row_y(i))/cfg.click.cell)
            SetCommand(cfg.click.command+row*cfg.click.cols+2,1)
            return params["PH_MENU_"..i.."_V"]
        end
    end
    error(label)
end
math.randomseed(25)
dofile(base.."Systems/phone_device.lua")
post_initialize()
v.gs,v.ias,v.mach,v.g,v.lat,v.aoa=0,20,0,4,1,60
sample(40,false) -- parked, wind and bad AoA, no WOW
v.gs,v.right=70,true
sample(20,false)
v.right,v.left=0,1
sample(20,false)
v.left,v.gs,v.ias,v.mach,v.g,v.lat,v.aoa=0,300,180,0.6,1,0,2
sample(20,false) -- high ground speed alone
v.ias=250
sample(60,not off)
v.ias,v.mach=nil,0.83
sample(60,not off)
if not off then
    assert(menu("MOUNT SHAKE")=="OFF")
    for _,k in ipairs(axes) do assert(params[k]==0,k.." not reset immediately") end
    if not drawn then for _,k in ipairs(panel) do assert(params[k]==0.5,k) end end
end
sample(20,false)
v.mach=nil
assert(menu("MOUNT SHAKE")=="LOW")
sample(10,false)
v.g,v.lat=5,0.8
sample(30,true)
v.getWOW_NoseLandingGear=function() return 1 end
sample(10,false)
v.getWOW_NoseLandingGear=nil
v.g,v.lat,v.aoa=1,0,20
sample(30,true)
assert(menu("MOUNT SHAKE")=="NORMAL")
assert(menu("MOUNT SHAKE")=="STRONG")
v.ias,v.mach,v.g,v.lat=300,0.9,14,4
sample(80,true)
assert(menu("MOUNT SHAKE")=="OFF")
sample(2,false)
assert(params.PH_TILT==0 and params.PH_ARROW_ROT==0 and math.abs(params.PH_MAP_ROT-math.pi/2)<1e-6)
assert(menu("ORIENTATION")=="NORTH UP")
sample(1,false)
assert(params.PH_MAP_ROT==0 and math.abs(params.PH_ARROW_ROT+math.pi/2)<1e-6)
assert(menu("MAP VIEW")=="2.5D")
sample(1,false)
assert(params.PH_TILT==1 and params.PH_ARROW_ROT==0)
assert(menu("MAP VIEW")=="TOP")
sample(1,false)
assert(params.PH_TILT==0 and params.PH_MAP_ROT==0 and params.PH_NUP==1)
for _,line in ipairs(S.logs) do assert(not line:find("error:"),line) end

LockOn_Options={script_path=base,common_script_path="tests/stubs/common/"}
local gauges={}
function LoRegisterPanelControls() return {} end
function CreateGauge(kind)
    assert(kind=="parameter")
    local g={}
    gauges[#gauges+1]=g
    return g
end
dofile(base.."mainpanel_init.lua")
dofile(base.."Indicator/phone_page.lua")
local nodes={}
for _,e in ipairs(ELEMENTS) do
    assert(not nodes[e.name],e.name)
    assert(not e.parent_element or nodes[e.parent_element],e.name)
    nodes[e.name]=e
end
for j,name in ipairs({"PH_SHK_P","PH_SHK_R","PH_SHK_Y"}) do
    local g=gauges[j]
    assert(g.arg_number==1100+j-1 and g.parameter_name==panel[j])
    assert(g.input[1]==0 and g.output[1]==0 and g.input[2]==1 and g.output[2]==1)
    assert(args_initial_state[g.arg_number]==0.5)
    assert(nodes[name].element_params[1]==axes[j])
end
if not drawn then
    local pitch=nodes.PH_SHK_P.controllers[1]
    local yaw=nodes.PH_SHK_Y.controllers[1]
    assert(pitch[1]=="move_up_down_using_parameter" and pitch[3]==.004/math.rad(5))
    assert(yaw[1]=="move_left_right_using_parameter" and yaw[3]==-pitch[3])
    assert(nodes.PH_SHK_Y.parent_element=="PH_SHK_P" and nodes.PH_SHK_P.parent_element=="PH_SHK_R")
    assert(nodes.PH_SHK_BACK.parent_element=="PH_SHK_Y")
    assert(nodes.PH_PLANE.init_pos[3]==cfg.stack.display_z/1000)
    assert(nodes.PH_MAP_BG.parent_element=="PH_NAV" and nodes.PH_NAV.parent_element=="PH_PHONE")
    assert(nodes.PH_PHONE.parent_element=="PH_PLANE" and nodes.PH_DIRT_1.parent_element=="PH_SHK_BACK")
else
    assert(nodes.PH_SHK_P.controllers[1][1]=="rotate_using_parameter")
end
assert(nodes.PH_SHK_AT.parent_element==(drawn and "PH_CAL_ZB" or "PH_ANCHOR"))
for i=1,3 do assert(nodes.PH_SHK_AT.init_pos[i]+nodes.PH_SHK_BACK.init_pos[i]==0) end
assert(nodes.PH_PLANE.parent_element=="PH_SHK_BACK")
assert(not nodes.PH_COMPASS.controllers and nodes.PH_COMPASS.parent_element=="PH_OWN")
assert(nodes.PH_RING_T.element_params[1]=="PH_MAP_ROT")
for i,ch in ipairs({"N","E","S","W"}) do
    for _,suffix in ipairs({"","_DARK"}) do assert(nodes["PH_RING_C"..i..suffix.."_1"].value==ch) end
    assert(nodes["PH_RING_L"..i.."_UNROT"].controllers[1][3]==-1)
end
for _,p in ipairs(nodes.PH_TRACK.vertices) do assert(p[2]>cfg.ownship.ring/1000) end
print("PASS mount and compass",drawn and "drawn" or "3D",off and "OFF" or "STRONG",#ELEMENTS)
