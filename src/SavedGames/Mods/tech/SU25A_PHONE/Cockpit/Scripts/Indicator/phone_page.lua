dofile(LockOn_Options.common_script_path.."elements_defs.lua")
SetScale(METERS)
local base=LockOn_Options.script_path
local cfg=dofile(base.."config.lua")
local opt=dofile(base.."options.lua")(base)
-- Resolve the airframe pose and drawn-mode calibration as the device does.
local geo=dofile(base.."geometry.lua")(base,base.."../../../../../Config/"..cfg.calibration,opt.model)
local L=dofile(base.."Indicator/lib.lua")
-- textures by full path, like ED's Combined Arms indicators (no ".." in the path)
local root,hits=base:gsub("[Cc]ockpit[/\\][Ss]cripts[/\\]*$","")
local texdir=(hits==1 and root or base.."../../").."Textures/"
if opt.model then
    -- Let the underlying lens contribute when the cockpit draws glass first.
    cfg.colors.PAPER[4]=196
    cfg.dark.PAPER={31,45,64,154}
end
L.palette(cfg)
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
if cfg.pose then
    simple("PH_HEADING","PH_ORIGIN",{geo.x,geo.y,geo.z},{0,geo.yaw,0})
    simple("PH_TILT","PH_HEADING",nil,{0,0,geo.pitch})
    simple("PH_ANCHOR","PH_TILT",nil,{geo.roll,0,0})
else
    simple("PH_ANCHOR","PH_ORIGIN",{geo.x,geo.y,geo.z},{geo.roll,geo.yaw,geo.pitch})
end
-- The EDM already has a fixed neutral pose. Only the drawn phone
-- can be calibrated, so keep the CAL transforms out of the 3D pose.
local mount="PH_ANCHOR"
if not opt.model then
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
    mount="PH_CAL_ZB"
end
-- Roll about the clamp. In 3D the EDM and indicator may sample different
-- ticks. Keep both parallel to the glass so the backing cannot cut through
-- the display even during a sudden load change. The drawn phone is one tree.
local T=cfg.phone.tube
simple("PH_SHK_AT",mount,{L.m(T.x),L.m(T.y),L.m(T.z)})
simple("PH_SHK_R","PH_SHK_AT",nil,nil,{"PH_SHK_ROLL"},{{"rotate_using_parameter",0,1}})
local frame
if opt.model then
    local k=cfg.mount.travel/cfg.mount.span
    simple("PH_SHK_P","PH_SHK_R",nil,nil,{"PH_SHK_PITCH"},{{"move_up_down_using_parameter",0,k}})
    frame=simple("PH_SHK_Y","PH_SHK_P",nil,nil,{"PH_SHK_YAW"},{{"move_left_right_using_parameter",0,-k}})
else
    simple("PH_SHK_PA","PH_SHK_R",nil,{0,90,0})
    simple("PH_SHK_P","PH_SHK_PA",nil,nil,{"PH_SHK_PITCH"},{{"rotate_using_parameter",0,1}})
    simple("PH_SHK_PB","PH_SHK_P",nil,{0,-90,0})
    simple("PH_SHK_YA","PH_SHK_PB",nil,{0,0,-90})
    simple("PH_SHK_Y","PH_SHK_YA",nil,nil,{"PH_SHK_YAW"},{{"rotate_using_parameter",0,1}})
    frame=simple("PH_SHK_YB","PH_SHK_Y",nil,{0,0,90})
end
simple("PH_SHK_BACK",frame,{-L.m(T.x),-L.m(T.y),-L.m(T.z)})
-- Keep the pivot fixed. Only the screen and its dimmer move into the case.
simple("PH_PLANE","PH_SHK_BACK",{0,0,opt.model and L.m(cfg.stack.display_z) or 0})

-- Surface marks are independent of this powered display.
local gates={{"PH_VIS",.5,1.5}}
-- On the EDM expose the physical backing when the display is off.
if opt.model then gates[#gates+1]={"PH_SCREEN",.5,1.5} end
local p,c=L.gate(gates)
L.node("PH_PHONE","PH_PLANE",nil,p,c)

local function build(file,...) return dofile(base.."Indicator/"..file)(L,cfg,...) end
-- Draw the display before the outer surface. The EDM renders its own lens.
local body=build("body3d.lua",opt)
body.back()                     -- holder arm/ring, spine, jaws, case, black glass
build("map.lua",opt)            -- screen, map layers, overlays (NAV page)
build("hud.lua",opt)            -- guidance card, speed disc, altitude
build("modes.lua")              -- course box, map cursor box, coordinate editor, deviation bar, messages
build("ui.lua")                 -- status bar, bottom panel, DIAG page, screen off / dimming
body.glass()                    -- reflections on the glass
body.front()                    -- raised lip of the case, jaw lips
build("page_cal.lua",geo)       -- CAL page frame and values
if log and log.write then
    if cfg.pose then
        log.write("SU25PHONE",log.INFO,string.format("FC3 page aircraft=%s yaw=%.1f pitch=%.1f model=%s shape=%s",
            cfg.aircraft,geo.yaw,geo.pitch,tostring(opt.model),cfg.shape))
    end
    log.write("SU25PHONE",log.INFO,string.format("phone page v%s built: %d elements (%s), pose %.4f %.4f %.4f pitch %.1f scale %.2f, clip %s, %s, %s",
        cfg.version,L.count,opt.model and ("3D model Shapes/"..cfg.shape..".edm") or (body.count.." body slices"),
        geo.x,geo.y,geo.z,geo.pitch,geo.scale,tostring(opt.clip),opt.after_posteffects and "after post-effects" or "general",
        opt.textures and ("textures "..texdir) or "flat colours"))
end
