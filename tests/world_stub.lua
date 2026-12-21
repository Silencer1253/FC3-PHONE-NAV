-- A synthetic DCS world for the offline runs: a coast with a wavy shoreline,
-- hills, a lake and a river, three airfields, 90 towns in a towns.lua file,
-- a mission route and a flight along it. Provides the cockpit Lua globals the
-- mod uses: get_terrain_related_data, require('terrain'), geo_to_lo_coords,
-- lo_to_geo_coords, get_mission_route, get_base_data, get_absolute_model_time,
-- get_model_time.
local S=...
local M={}
local function coast(x) return -15000+5000*math.sin(x/8000)+2200*math.sin(x/2900+1.3) end
local function lake(x,z) return (x-9000)^2+(z-2500)^2<2400^2 end
local function river_z(x) return 6500+2500*math.sin(x/5000) end
function M.height(x,z)
    local zc=coast(x)
    if z<zc then return 0 end
    if lake(x,z) then return 310 end
    local inland=z-zc
    local h=math.min(inland*0.03,700)
    h=h+650*math.exp(-((x-14000)^2+(z-17000)^2)/(9000^2))
    h=h+1100*math.exp(-((x+13000)^2+(z-27000)^2)/(7000^2))
    h=h+140*math.sin(x/1700)*math.sin(z/2100)
    return math.max(h,2)
end
function M.surface(x,z)
    if z<coast(x) then return "sea" end
    if lake(x,z) then return "lake" end
    if math.abs(z-river_z(x))<90 and x>-30000 and x<8000 then return "river" end
    return "land"
end
local calls=0
local numeric=os.getenv('PH_NUMERIC_SURFACE')=='1'
local surface_name=M.surface
if numeric then
    surface_name=function(x,z) local s=M.surface(x,z);return (s=="sea" or s=="lake") and 3 or (s=="river" and 2 or 1) end
end
if os.getenv('PH_NO_TERRAIN')=='1' then package.preload['terrain']=function() error('no terrain module') end
else package.preload['terrain']=function()
    return {
        GetHeight=function(x,z) calls=calls+1;return M.height(x,z) end,
        GetSurfaceType=function(x,z) calls=calls+1;return surface_name(x,z) end,
        getRunwayList=function(rn) return M.runways[rn] or {} end,
        convertMetersToLatLon=function(x,z) return 43+x/111000,40+z/(111000*math.cos(math.rad(43))) end,
        convertLatLonToMeters=function(lat,lon) return (lat-43)*111000,(lon-40)*111000*math.cos(math.rad(43)) end,
    }
end end
function M.calls() return calls end
function geo_to_lo_coords(lat,lon) return {x=(lat-43)*111000,z=(lon-40)*111000*math.cos(math.rad(43))} end
function lo_to_geo_coords(x,z) return {lat=43+x/111000,lon=40+z/(111000*math.cos(math.rad(43)))} end

-- Airfields and runways (edge x/y = world x/z).
local function rwy(x,z,hdg,len)
    local a=math.rad(hdg)
    local dx,dz=math.cos(a)*len/2,math.sin(a)*len/2
    return {edge1x=x-dx,edge1y=z-dz,edge2x=x+dx,edge2y=z+dz,course=a,edge1name=string.format("%02d",math.floor(hdg/10+.5)%36),edge2name="xx"}
end
M.runways={rn1={rwy(-6000,-9000,40,2500)},rn2={rwy(20000,4000,90,3000),rwy(20300,4400,140,1800)},rn3={rwy(-20000,21000,160,2200)}}
local airdromes={
    [12]={names={en="Krymsk"},display_name="Krymsk",reference_point={x=-6000,y=-9000},roadnet="rn1"},
    [13]={names={en="Maykop-Khanskaya"},display_name="Maykop-Khanskaya",reference_point={x=20150,y=4200},roadnet="rn2"},
    [14]={display_name="Gelendzhik",roadnet="rn3"},
}
-- Towns file in the layout of DCS terrains (Map/towns.lua next to beacons.lua).
local terrain_dir=S.ROOT.."/sim/dcs/Mods/terrains/Testland"
os.execute('mkdir -p "'..terrain_dir..'/Map"')
local names={"NOVYY KURGAN","KRASNAYA GORKA","PESCHANOYE","SOSNOVKA","BEREZOVKA","ZARECHNYY","LUGOVOYE","GORNYY",
    "PRIMORSKOYE","DUBRAVA","KAMENKA","OZERNOYE","VERKHNIY KUT","NIZHNIY KUT","SADOVOYE","STEPNOYE","KHUTOR LIPKI",
    "OKTYABRSKIY","MIRNYY","POLEVOYE","YASNAYA POLYANA","STAROYE SELO","ROSHCHINO","PERVOMAYSKOYE","VOLNYY","ZELENYY GAY",
    "KLYUCHI","SOKOLOVO","VINOGRADNOYE","CHERNOMORSKIY"}
local seed=12345
local function rnd() seed=(seed*1103515245+12345)%2147483648;return seed/2147483648 end
local lines={"towns = {"}
local n=0
while n<90 do
    local x=-38000+rnd()*76000
    local z=-30000+rnd()*68000
    if M.surface(x,z)=="land" then
        n=n+1
        local name=names[(n-1)%#names+1]..(n>#names and (" "..math.floor((n-1)/#names)+1) or "")
        -- PH_NUMERIC_TOWNS=1: some names that tonumber() takes (shown with a "#" in front)
        if os.getenv('PH_NUMERIC_TOWNS')=='1' and n%3==0 then name=({"102","1E5","NAN","0X1F"," 7 "})[(n/3-1)%5+1] end
        local g=lo_to_geo_coords(x,z)
        lines[#lines+1]=string.format('\t["%s"] = { latitude = %.6f, longitude = %.6f, display_name = _("%s")},',name,g.lat,g.lon,name)
    end
end
lines[#lines+1]="}"
local f=assert(io.open(terrain_dir.."/Map/towns.lua","w"));f:write(table.concat(lines,"\n").."\n");f:close()
f=assert(io.open(terrain_dir.."/beacons.lua","w"));f:write("beacons = {}\n");f:close()
function get_terrain_related_data(key)
    if key=="name" then return "Testland" end
    if key=="beacons" then return terrain_dir.."/beacons.lua" end
    if key=="Airdromes" then return airdromes end
end

-- Mission route: airfield, four waypoints, landing at the second airfield.
M.route={{x=-6000,y=-9000,alt=0,name=""},{x=3000,y=-4000,alt=600,name=""},{x=14000,y=8000,alt=400,name="IP"},
    {x=19000,y=21000,alt=300,name="TGT"},{x=5000,y=27000,alt=1500,name=""},{x=20000,y=4000,alt=0,name=""}}
-- PH_ROUTE_NAMES=a,b,c,... replaces the waypoint names (to test "CRS270" in names).
if os.getenv('PH_ROUTE_NAMES') then
    local i=0
    for name in (os.getenv('PH_ROUTE_NAMES')..','):gmatch('([^,]*),') do i=i+1;if M.route[i] then M.route[i].name=name end end
end
function get_mission_route() if os.getenv('PH_NO_ROUTE')=='1' then return nil end;return M.route end

-- Flight along the route at 200 m/s with a 4 degree crab; time of day 09:41.
M.t=0
M.speed=200
M.start=1500       -- metres along the route at t = 0
function M.state()
    local s=M.start+M.speed*M.t
    for i=1,#M.route-1 do
        local a,b=M.route[i],M.route[i+1]
        local dx,dz=b.x-a.x,b.y-a.y
        local l=math.sqrt(dx*dx+dz*dz)
        if s<=l or i==#M.route-1 then
            local q=math.min(s,l)/l
            return a.x+dx*q,a.y+dz*q,dx/l,dz/l
        end
        s=s-l
    end
end
function get_base_data()
    return {
        getSelfCoordinates=function() local x,z=M.state();return x,950,z end,
        getSelfVelocity=function() local _,_,ux,uz=M.state();return ux*M.speed,0,uz*M.speed end,
        getHeading=function() local _,_,ux,uz=M.state();return -(math.atan2(uz,ux)-math.rad(4)) end,
        -- magnetic heading clockwise (variation +6: true heading is track - 4);
        -- PH_MAG_CCW=1 gives it the other way round, as getHeading does
        getMagneticHeading=function() local _,_,ux,uz=M.state()
            local m=math.atan2(uz,ux)-math.rad(10)
            if os.getenv('PH_MAG_CCW')=='1' then return -m end
            return m end,
    }
end
-- PH_START_TIME (seconds after midnight) changes the time of day.
local start_time=tonumber(os.getenv('PH_START_TIME') or '') or 9*3600+41*60
function get_absolute_model_time() return start_time+M.t end
function get_model_time() return M.t end
return M
