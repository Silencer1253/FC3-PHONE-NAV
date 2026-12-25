-- Live phone alignment (CAL page), after F-15C DL's calibration. Offsets go
-- through indicator controllers at once; the size (scale) is applied when the
-- cockpit is next loaded.
-- Items: 1 MOVE   left/right/up/down move the phone in its plane (1 mm)
--        2 SIZE   left/right or down/up = smaller/larger (1 %, next cockpit load)
--        3 DEPTH  up = farther away, down = closer (along the screen normal)
--        4 ROT    left/right turn the phone in its plane
--        5 TILT   up/down = pitch, left/right = yaw
-- Arrow keys come through Systems/keys.lua (tap = one step, hold = repeat
-- after 0.4 s, 4x after 1.5 s) and call M.nudge; OK steps the item, holding
-- OK leaves the page (saving), see phone_device.lua.
-- Saved as a Lua table (format 2; format 1 files from 0.1.0 belong to the old,
-- estimated base pose and are ignored) that the page also reads for the scale.
-- fixed (3D model on): nothing is loaded, saved or moved; the offsets stay 0.
return function(P,path,size,log_info,fixed)
local M={}
local keys={"dx","dy","dz","roll","pitch","yaw"}
local limits={dx=.25,dy=.25,dz=.25,roll=45,pitch=60,yaw=60}
local handles={dx=P("PH_CAL_DX"),dy=P("PH_CAL_DY"),dz=P("PH_CAL_DZ"),roll=P("PH_CAL_ROLL"),pitch=P("PH_CAL_PITCH"),yaw=P("PH_CAL_YAW")}
local shown={dx=P("PH_CAL_DX_MM"),dy=P("PH_CAL_DY_MM"),dz=P("PH_CAL_DZ_MM"),roll=P("PH_CAL_ROLL_DEG"),pitch=P("PH_CAL_PITCH_DEG"),yaw=P("PH_CAL_YAW_DEG")}
local item_param,saved_param,restart_param,scale_param=P("PH_CAL_ITEM"),P("PH_CAL_SAVED"),P("PH_CAL_RESTART"),P("PH_CAL_SCALE_PC")
local cx,cxn,cy,cyn=P("PH_CAL_CX"),P("PH_CAL_CXN"),P("PH_CAL_CY"),P("PH_CAL_CYN")
local ITEMS,SMIN,SMAX=5,0.4,2.0
local values={dx=0,dy=0,dz=0,roll=0,pitch=0,yaw=0}
local scale=size.built
local item,active,dirty=1,false,false
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
local function publish()
    for _,k in ipairs(keys) do
        handles[k]:set(values[k])
        shown[k]:set((k=="dx" or k=="dy" or k=="dz") and values[k]*1000 or values[k])
    end
    scale_param:set(scale*100)
    -- corner marks of the case outline at the pending scale, metres
    local ex,ey=size.w/2*scale/1000,size.h/2*scale/1000
    cx:set(ex);cxn:set(-ex);cy:set(ey);cyn:set(-ey)
    restart_param:set(math.abs(scale-size.built)>1e-4 and 1 or 0)
    item_param:set(item);saved_param:set(dirty and 0 or 1)
end
local function read_table()
    local chunk
    if loadfile then chunk=loadfile(path) end
    if not chunk then
        local ok,t=pcall(dofile,path)
        return ok and t or nil
    end
    if setfenv then setfenv(chunk,{}) end
    local ok,t=pcall(chunk)
    return ok and t or nil
end
function M.load()
    if fixed then publish();return false end
    local t=read_table()
    if type(t)~="table" or t.format~=2 then
        if type(t)=="table" then log_info("calibration file ignored (format "..tostring(t.format).." from an older version; the base pose has changed)") end
        publish();return false
    end
    for _,k in ipairs(keys) do
        local v=tonumber(t[k])
        if v and v==v then values[k]=clamp(v,-limits[k],limits[k]) end
    end
    local s=tonumber(t.scale)
    if s and s==s and s>=SMIN and s<=SMAX then scale=s end
    dirty=false;publish()
    log_info(string.format("calibration loaded dx=%.4f dy=%.4f dz=%.4f roll=%.2f pitch=%.2f yaw=%.2f scale=%.3f",
        values.dx,values.dy,values.dz,values.roll,values.pitch,values.yaw,scale))
    return true
end
function M.save()
    if fixed then return false end
    local file=io.open(path,"w")
    if not file then log_info("calibration save failed: "..path);return false end
    file:write("-- Su-25A phone alignment, written by the CAL page. Offsets are from the\n")
    file:write("-- base pose (metres, degrees); scale applies at the next cockpit load.\n")
    local parts={"format=2"}
    for _,k in ipairs(keys) do parts[#parts+1]=string.format("%s=%.6f",k,values[k]) end
    parts[#parts+1]=string.format("scale=%.4f",scale)
    file:write("return {"..table.concat(parts,", ").."}\n")
    file:close()
    dirty=false;publish()
    log_info("calibration saved")
    return true
end
function M.reset()
    for _,k in ipairs(keys) do values[k]=0 end
    scale=size.base
    dirty=true;publish()
end
function M.is_active() return active end
-- current offsets (dx/dy/dz m; roll/pitch/yaw deg), read only
function M.values() return values end
-- True when nothing is changed from the default (no offsets, base size).
function M.is_default()
    if math.abs(scale-size.base)>1e-4 then return false end
    for _,k in ipairs(keys) do if values[k]~=0 then return false end end
    return true
end
-- True while the phone is at its base pose (offsets near zero, built at the
-- base size): the holder arm and the clamp ring only fit there.
function M.at_base()
    if math.abs(size.built-size.base)>0.005 then return false end
    for _,k in ipairs({"dx","dy","dz"}) do if math.abs(values[k])>0.0035 then return false end end
    for _,k in ipairs({"roll","pitch","yaw"}) do if math.abs(values[k])>1.6 then return false end end
    return true
end
function M.set_active(on)
    if fixed then on=false end
    if active and not on and dirty then M.save() end
    active=on;publish()
end
function M.next_item() item=item%ITEMS+1;publish() end
-- Direction: 1 left, 2 right, 3 up, 4 down; n steps.
function M.nudge(direction,n)
    if not active then return end
    local function add(k,v) values[k]=clamp(values[k]+v,-limits[k],limits[k]);dirty=true end
    if item==1 then
        local s=.001*n
        if direction==1 then add("dx",-s) elseif direction==2 then add("dx",s)
        elseif direction==3 then add("dy",s) else add("dy",-s) end
    elseif item==2 then
        local s=.01*n
        scale=clamp(scale+((direction==2 or direction==3) and s or -s),SMIN,SMAX)
        dirty=true
    elseif item==3 then
        local s=.001*n
        if direction==3 then add("dz",s) elseif direction==4 then add("dz",-s) end
    elseif item==4 then
        local s=.5*n
        if direction==1 then add("roll",s) elseif direction==2 then add("roll",-s) end
    else
        local s=.5*n
        if direction==3 then add("pitch",s) elseif direction==4 then add("pitch",-s)
        elseif direction==1 then add("yaw",s) else add("yaw",-s) end
    end
    publish()
end
function M.initialize()
    item=1;active=false
    for _,k in ipairs(keys) do values[k]=0 end
    scale=size.built
    dirty=false
    M.load()
end
return M
end
