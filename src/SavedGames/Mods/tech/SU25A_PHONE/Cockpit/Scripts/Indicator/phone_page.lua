dofile(LockOn_Options.common_script_path.."elements_defs.lua")
SetScale(METERS)
local base=LockOn_Options.script_path
local cfg=dofile(base.."config.lua")
local opt=dofile(base.."options.lua")(base)
-- Base pose from phone_geometry.lua, optional geometry_user.lua, and the
-- scale saved by the CAL page (Saved Games/DCS/Config/SU25A_PHONE_calibration.lua).
local geo=dofile(base.."geometry.lua")(base,base.."../../../../../Config/SU25A_PHONE_calibration.lua",opt.model)
local L=dofile(base.."Indicator/lib.lua")
-- textures by full path, like ED's Combined Arms indicators (no ".." in the path)
local root,hits=base:gsub("[Cc]ockpit[/\\][Ss]cripts[/\\]*$","")
local texdir=(hits==1 and root or base.."../../").."Textures/"
L.setup(geo.scale,opt.clip,23,texdir)

local function simple(name,parent,pos,rot,params,controllers)
    local e=CreateElement "ceSimple"
    e.name=name;e.parent_element=parent;e.collimated=false
    if pos then e.init_pos=pos end
    if rot then e.init_rot=rot end
    if params then e.element_params=params end
    if controllers then e.controllers=controllers end
    Add(e);L.count=L.count+1
    return name
end
-- Pose chain (as in F-15C DL): cockpit origin -> base pose -> live calibration
-- offsets. Live pitch/yaw/depth use a fixed 90 degree frame turn, the in-plane
-- rotate/move controller and the inverse turn, so at zero they are identity.
local root=CreateElement "ceSimple"
root.name="PH_ORIGIN";root.collimated=false
root.controllers={{"set_origin_to_cockpit_shape"}}
Add(root)
simple("PH_ANCHOR","PH_ORIGIN",{geo.x,geo.y,geo.z},{geo.roll,geo.yaw,geo.pitch})
simple("PH_CAL_XY","PH_ANCHOR",nil,nil,{"PH_CAL_DX","PH_CAL_DY"},
    {{"move_left_right_using_parameter",0,1},{"move_up_down_using_parameter",1,1}})
simple("PH_CAL_ROLL","PH_CAL_XY",nil,nil,{"PH_CAL_ROLL"},{{"rotate_using_parameter",0,math.pi/180}})
simple("PH_CAL_PA","PH_CAL_ROLL",nil,{0,90,0})
simple("PH_CAL_P","PH_CAL_PA",nil,nil,{"PH_CAL_PITCH"},{{"rotate_using_parameter",0,math.pi/180}})
simple("PH_CAL_PB","PH_CAL_P",nil,{0,-90,0})
simple("PH_CAL_YA","PH_CAL_PB",nil,{0,0,-90})
simple("PH_CAL_Y","PH_CAL_YA",nil,nil,{"PH_CAL_YAW"},{{"rotate_using_parameter",0,math.pi/180}})
simple("PH_CAL_YB","PH_CAL_Y",nil,{0,0,90})
simple("PH_CAL_ZA","PH_CAL_YB",nil,{0,0,90})
simple("PH_CAL_Z","PH_CAL_ZA",nil,nil,{"PH_CAL_DZ"},{{"move_up_down_using_parameter",0,1}})
simple("PH_CAL_ZB","PH_CAL_Z",nil,{0,0,-90})
simple("PH_PLANE","PH_CAL_ZB",{0,0,0})

-- Everything of the phone hangs under PH_PHONE (shown/hidden as a whole).
local p,c=L.gate({{"PH_VIS",.5,1.5}})
L.node("PH_PHONE","PH_PLANE",nil,p,c)

local function build(file,...) return dofile(base.."Indicator/"..file)(L,cfg,...) end
-- Draw order = depth order (body3d.lua): everything behind the glass, the
-- screen in the glass plane, reflections, then what stands in front of it.
local body=build("body3d.lua",opt)
body.back()                     -- holder arm/ring, spine, jaws, case, black glass
build("map.lua",opt)            -- screen, map layers, overlays (NAV page)
build("modes.lua")              -- course box, map cursor box, coordinate editor, deviation bar, messages
build("ui.lua")                 -- status bar, bottom panel, DIAG page, screen off / dimming
body.glass()                    -- reflections on the glass
body.front()                    -- raised lip of the case, jaw lips
build("page_cal.lua",geo)       -- CAL page frame and values
if log and log.write then
    log.write("SU25PHONE",log.INFO,string.format("phone page v%s built: %d elements (%s), pose %.4f %.4f %.4f pitch %.1f scale %.2f, clip %s, %s, %s",
        cfg.version,L.count,opt.model and "3D model Shapes/SU25A_PHONE_MODEL.edm" or (body.count.." body slices"),
        geo.x,geo.y,geo.z,geo.pitch,geo.scale,tostring(opt.clip),opt.after_posteffects and "after post-effects" or "general",
        opt.textures and ("textures "..texdir) or "flat colours"))
end
