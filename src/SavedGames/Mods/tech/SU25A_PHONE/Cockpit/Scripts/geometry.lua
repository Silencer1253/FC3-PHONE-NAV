-- Phone pose shared by the page (built once per cockpit load) and the device:
-- Indicator/phone_geometry.lua, then the user override <mod>/geometry_user.lua,
-- then the scale saved by the CAL page in Saved Games/DCS/Config/
-- SU25A_PHONE_calibration.lua (format 2). Returns geo (as built) and the base
-- scale (what CAL reset returns to). Files are read as data only. With the
-- 3D model (fixed = true) it is the base pose as designed: the model sits
-- there and nothing moves it.
local function read_table(path)
    if loadfile then
        local chunk=loadfile(path)
        if not chunk then return nil end
        if setfenv then setfenv(chunk,{}) end
        local ok,t=pcall(chunk)
        return ok and t or nil
    end
    local ok,t=pcall(dofile,path)
    return ok and t or nil
end
return function(scripts,calibration_path,fixed)
    local cfg=dofile(scripts.."config.lua")
    local geo=cfg.pose or dofile(scripts.."Indicator/phone_geometry.lua")
    if fixed then return geo,geo.scale end
    local user=read_table(scripts.."../../"..cfg.override)
    if type(user)=="table" then
        for k,v in pairs(user) do if geo[k]~=nil and type(v)=="number" and v==v then geo[k]=v end end
    end
    geo.scale=math.max(0.4,math.min(2.0,geo.scale))
    local base_scale=geo.scale
    local cal=read_table(calibration_path)
    if type(cal)=="table" and cal.format==2 then
        local s=tonumber(cal.scale)
        if s and s==s and s>=0.4 and s<=2.0 then geo.scale=s end
    end
    return geo,base_scale
end
