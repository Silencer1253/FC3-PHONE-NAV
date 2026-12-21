-- What the phone map shows, read once per flight inside the cockpit Lua:
--  terrain module (require 'terrain'): heights and surface types
--  get_terrain_related_data("Airdromes") + Terrain.getRunwayList: airfields
--  <terrain folder>/Map/towns.lua (read as text, not run): town names
--  get_mission_route(): the flight plan
-- World axes: x north, z east (metres).
return function(cfg,log_info)
local W={T=nil,name="",towns={},fields={},route={},notes={},towns_path=nil}
local function safe(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return v end
end
local function num(v) v=tonumber(v);if v and v==v and v>-1e8 and v<1e8 then return v end end
-- ASCII only (font_arial_17 in the cockpit), title case for all-caps names.
local function clean(s,limit,keep_case)
    if type(s)~="string" then return nil end
    s=s:gsub("[^\32-\126]",""):gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")
    if s=="" then return nil end
    if not keep_case and not s:find("%l") then
        s=s:lower():gsub("(%a)([%w']*)",function(a,b) return a:upper()..b end)
    end
    if #s>(limit or cfg.label_chars) then s=s:sub(1,limit or cfg.label_chars) end
    return s
end
W.clean=clean

-- Latitude/longitude -> world x, z (two cockpit functions exist; either will do).
local function to_world(lat,lon)
    local p=safe(geo_to_lo_coords,lat,lon)
    if type(p)=="table" and num(p.x) and num(p.z) then return p.x,p.z end
    if W.T and W.T.convertLatLonToMeters then
        local ok,x,z=pcall(W.T.convertLatLonToMeters,lat,lon)
        if ok and num(x) and num(z) then return x,z end
    end
end
W.to_world=to_world
function W.to_geo(x,z)
    local p=safe(lo_to_geo_coords,x,z)
    if type(p)=="table" and num(p.lat) and num(p.lon) then return p.lat,p.lon end
    if W.T and W.T.convertMetersToLatLon then
        local ok,a,b=pcall(W.T.convertMetersToLatLon,x,z)
        if ok and num(a) and num(b) then return a,b end
    end
end

-- Surface types: strings ('land','sea','lake','river',...) in current DCS,
-- numbers (2 shallow water, 3 water) in some older environments.
local stype={land=0,sea=1,lake=1,shallow_water=1,water=1,river=2,road=0,runway=0}
local function classify(s)
    if s==nil then return 0 end
    local v=stype[s]
    if v then return v end
    if type(s)=="string" then
        local l=s:lower()
        v=(l:find("sea") or l:find("lake") or l:find("water")) and 1 or (l:find("river") and 2) or 0
    elseif type(s)=="number" then v=(s==2 or s==3) and 1 or 0
    else v=0 end
    stype[s]=v
    return v
end
W.classify=classify

-- Towns file: next to the terrain's beacons file, else by name.
local folder_alias={["persian gulf"]="PersianGulf",["the channel"]="TheChannel",["mariana islands"]="MarianaIslands",
    ["marianaislands"]="MarianaIslands",["south atlantic"]="Falklands",["falklands"]="Falklands",["sinaimap"]="Sinai",
    ["sinai"]="Sinai",["germany cold war"]="GermanyCW",["germanycw"]="GermanyCW"}
local function candidates()
    local list,seen={},{}
    local function add(dir) if dir and not seen[dir:lower()] then seen[dir:lower()]=true;list[#list+1]=dir end end
    for _,key in ipairs({"beacons","beaconsFile"}) do
        local f=safe(get_terrain_related_data,key)
        if type(f)=="string" then add(f:match("^(.*)[/\\][^/\\]+$")) end
    end
    local name=W.name
    if name~="" then
        local alias=folder_alias[name:lower()]
        if alias then add("./Mods/terrains/"..alias) end
        add("./Mods/terrains/"..name:gsub("%s",""))
    end
    local lfs=safe(require,"lfs")
    if lfs and lfs.dir then
        for _,root in ipairs({"./Mods/terrains",(lfs.writedir and lfs.writedir() or "").."Mods/terrains"}) do
            local ok,iter,state=pcall(lfs.dir,root)
            if ok and iter then
                for entry in iter,state do
                    if entry~="." and entry~=".." then add(root.."/"..entry) end
                end
            end
        end
    end
    return list
end
local function read(path)
    local f=io.open(path,"r")
    if not f then return nil end
    local t=f:read("*a");f:close()
    return t
end
local function parse_towns(text)
    local out={}
    for key,body in text:gmatch('%[%s*["\']([^"\']+)["\']%s*%]%s*=%s*(%b{})') do
        local lat=num(body:match("latitude%s*=%s*([%-%d%.eE]+)"))
        local lon=num(body:match("longitude%s*=%s*([%-%d%.eE]+)"))
        local name=body:match('display_name%s*=%s*_?%(?%s*["\']([^"\']*)["\']') or key
        if lat and lon then out[#out+1]={lat=lat,lon=lon,name=clean(name) or clean(key)} end
    end
    return out
end
local function load_towns(ref_x,ref_z)
    for _,dir in ipairs(candidates()) do
        for _,sub in ipairs({"/Map/towns.lua","/map/towns.lua","/towns.lua"}) do
            local text=read(dir..sub)
            if text and #text>100 then
                local raw=parse_towns(text)
                local towns,near={},0
                for _,t in ipairs(raw) do
                    local x,z=to_world(t.lat,t.lon)
                    if x and t.name then
                        towns[#towns+1]={x=x,z=z,name=t.name}
                        if ref_x and math.abs(x-ref_x)<600000 and math.abs(z-ref_z)<600000 then near=near+1 end
                    end
                end
                -- A file of another map converts to far-away points: skip it.
                if #towns>0 and (not ref_x or near>=math.min(5,#towns)) then
                    W.towns_path=dir..sub
                    return towns
                end
            end
        end
    end
    return {}
end

local function load_fields()
    local out={}
    local ad=safe(get_terrain_related_data,"Airdromes")
    if type(ad)~="table" then W.notes[#W.notes+1]="no Airdromes";return out end
    for id,a in pairs(ad) do
        if type(a)=="table" then
            local names=type(a.names)=="table" and a.names or {}
            local name=clean(names.en or names.EN,14) or clean(a.display_name,14) or clean(a.code,14) or clean(type(id)=="string" and id or nil,14) or ("AF "..tostring(id))
            local x,z
            local rp=a.reference_point
            if type(rp)=="table" then x=num(rp.x);z=num(rp.y) or num(rp.z) end
            local runways={}
            if W.T and W.T.getRunwayList and type(a.roadnet)=="string" then
                local ok,list=pcall(W.T.getRunwayList,a.roadnet)
                if ok and type(list)=="table" then
                    for _,r in pairs(list) do
                        if type(r)=="table" and num(r.edge1x) and num(r.edge1y) and num(r.edge2x) and num(r.edge2y) then
                            runways[#runways+1]={r.edge1x,r.edge1y,r.edge2x,r.edge2y,num(r.width)}
                        end
                    end
                end
            end
            if not x and #runways>0 then
                local sx,sz=0,0
                for _,r in ipairs(runways) do sx=sx+(r[1]+r[3])/2;sz=sz+(r[2]+r[4])/2 end
                x,z=sx/#runways,sz/#runways
            end
            if x and z then out[#out+1]={x=x,z=z,name=name,runways=runways} end
        end
    end
    return out
end

-- A waypoint name may carry an inbound course for the phone: "CRS270",
-- "crs 095" (three digits; true, or magnetic with bearings="magnetic")
-- anywhere in the name; it is taken out of the name shown on the phone.
-- The course is kept in whole degrees as shown.
local function route_name(raw)
    if type(raw)~="string" then return nil,nil end
    local crs=nil
    local name=raw:gsub("[Cc][Rr][Ss]%s*(%d%d%d)",function(d)
        local v=tonumber(d)
        if v and v<=360 then crs=v%360 end
        return ""
    end)
    return clean(name,6,true),crs
end
W.route_name=route_name
local function load_route()
    local out={}
    local r=safe(get_mission_route)
    if type(r)~="table" then W.notes[#W.notes+1]="no mission route";return out end
    for i=1,#r do
        local p=r[i]
        if type(p)=="table" and num(p.x) and num(p.y) then
            local name,crs=route_name(p.name)
            out[#out+1]={x=p.x,z=p.y,alt=num(p.alt) or 0,name=name,crs=crs}
        end
    end
    return out
end

-- Called once in flight (sensors valid), ref = ownship x, z.
function W.load(ref_x,ref_z)
    local ok,T=pcall(require,"terrain")
    if ok and type(T)=="table" and T.GetHeight then W.T=T else W.notes[#W.notes+1]="no terrain module" end
    W.name=tostring(safe(get_terrain_related_data,"name") or "")
    W.fields=load_fields()
    W.route=load_route()
    W.towns=load_towns(ref_x,ref_z)
    -- Spatial hash of towns (20 km cells) for tile queries.
    W.grid={}
    for i,t in ipairs(W.towns) do
        local k=math.floor(t.x/20000)..":"..math.floor(t.z/20000)
        local cell=W.grid[k];if not cell then cell={};W.grid[k]=cell end
        cell[#cell+1]=i
    end
    log_info(string.format("map data: terrain '%s' module %s, %d airfields (%d runways), %d towns from %s, %d route points%s",
        W.name,W.T and "ok" or "MISSING",#W.fields,(function() local n=0;for _,f in ipairs(W.fields) do n=n+#f.runways end;return n end)(),
        #W.towns,W.towns_path or "nowhere",#W.route,#W.notes>0 and (" ("..table.concat(W.notes,", ")..")") or ""))
end
function W.towns_in(x0,z0,x1,z1)
    local out={}
    for gx=math.floor(x0/20000),math.floor(x1/20000) do
        for gz=math.floor(z0/20000),math.floor(z1/20000) do
            local cell=W.grid[gx..":"..gz]
            if cell then
                for _,i in ipairs(cell) do
                    local t=W.towns[i]
                    if t.x>=x0 and t.x<x1 and t.z>=z0 and t.z<z1 then out[#out+1]=t end
                end
            end
        end
    end
    return out
end
return W
end
