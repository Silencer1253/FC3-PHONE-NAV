-- User options from <mod>/phone_user.lua (optional, the user's own file),
-- read as data: loaded with an empty environment, so only a table can come
-- back. Unknown fields and wrong types are ignored.
--   return {
--     model = true,              -- false: no 3D phone model (Shapes/SU25A_PHONE_MODEL.edm); the phone is drawn
--                                --        by the page as before (stacked slices), and the CAL page can move it
--     after_posteffects = false, -- true: draw after post-processing (if the phone is not visible)
--     clip = true,               -- false: no stencil clipping, the device hides map items at the edges
--     units = "metric",          -- "imperial": kt, ft, NM
--     zoom = 4,                  -- start zoom 1-7 (2.5/5/10/20/40/80/160 km)
--     north_up = false,          -- start in north-up
--     contours = true,           -- start with contour lines
--     budget_ms = 2.5,           -- map building time per update (0.5-8 ms)
--     textures = true,           -- false: flat colours for the case and holder, no glass reflections
--     night_body = true,         -- false: no darkening of the case and holder at dusk / night
--     coord_format = "DDM",      -- first format of the coordinate editor: "DDM", "DMS" or "MGRS"
--     bearings = "true",         -- "magnetic": tracks, bearings and courses magnetic (variation from the base data)
--     brightness = 3,            -- start brightness level 1-8 (1 = full, 3 = 50%, 8 = darkest)
--     view = "top",              -- "top" or "2.5d" (track up)
--     theme = "light",           -- "light" or "dark"
--     shake = "normal",          -- in-flight load and buffet: "off", "low", "normal", "strong"
--     check_updates = true,      -- false: no update check when DCS starts (read by Scripts/Hooks/FC3PhoneUpdate.lua)
--   }
local function read_table(path)
    if loadfile then
        local chunk=loadfile(path)
        if not chunk then return nil end
        if setfenv then setfenv(chunk,{}) end
        local ok,t=pcall(chunk)
        return ok and type(t)=="table" and t or nil
    end
    local ok,t=pcall(dofile,path)
    return ok and type(t)=="table" and t or nil
end
return function(scripts)
    local o={view="top",theme="light",model=true,after_posteffects=false,clip=true,units="metric",zoom=nil,north_up=false,contours=true,budget_ms=2.5,
        textures=true,night_body=true,coord_format="DDM",bearings="true",brightness=3,shake="normal"}
    local u=read_table(scripts.."../../phone_user.lua")
    if u then
        if type(u.model)=="boolean" then o.model=u.model end
        if type(u.after_posteffects)=="boolean" then o.after_posteffects=u.after_posteffects end
        if type(u.clip)=="boolean" then o.clip=u.clip end
        if u.units=="imperial" or u.units=="metric" then o.units=u.units end
        if type(u.zoom)=="number" and u.zoom==u.zoom then o.zoom=math.floor(u.zoom) end
        if type(u.north_up)=="boolean" then o.north_up=u.north_up end
        if type(u.contours)=="boolean" then o.contours=u.contours end
        if type(u.budget_ms)=="number" and u.budget_ms==u.budget_ms then o.budget_ms=math.max(0.5,math.min(8,u.budget_ms)) end
        if type(u.textures)=="boolean" then o.textures=u.textures end
        if type(u.night_body)=="boolean" then o.night_body=u.night_body end
        if u.coord_format=="DDM" or u.coord_format=="DMS" or u.coord_format=="MGRS" then o.coord_format=u.coord_format end
        if u.bearings=="true" or u.bearings=="magnetic" then o.bearings=u.bearings end
        if type(u.brightness)=="number" and u.brightness==u.brightness then o.brightness=math.max(1,math.min(8,math.floor(u.brightness))) end
        if u.view=="2.5d" then o.view=u.view end
        if u.theme=="dark" then o.theme=u.theme end
        if u.shake=="off" or u.shake=="low" or u.shake=="normal" or u.shake=="strong" then o.shake=u.shake end
    end
    o.user_file=u~=nil
    return o
end
