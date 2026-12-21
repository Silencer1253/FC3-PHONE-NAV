-- Coordinate module checks, part 1 (Lua): prints JSON lines with the module's
-- UTM / MGRS / text output for test points, and checks round trips inside
-- Lua (editor -> value, MGRS -> lat/lon, UTM -> lat/lon).
-- usage: lua5.1 sim_coords.lua <coords.lua> > out.jsonl
local coords=dofile(arg[1])()
local fails=0
local function check(name,ok,info)
    if ok then print('PASS '..name) else print('FAIL '..name..(info and (' '..info) or '')) ;fails=fails+1 end
end
-- metres between two lat/lon points (small distances)
local function dist(a1,o1,a2,o2)
    local dy=(a2-a1)*111132
    local dx=(((o2-o1+540)%360)-180)*111320*math.cos(math.rad((a1+a2)/2))
    return math.sqrt(dx*dx+dy*dy)
end
-- Points: the DCS maps (Caucasus, Nevada, Normandy, Persian Gulf, Syria,
-- Marianas, South Atlantic, Sinai, Kola, Afghanistan, Iraq, Germany), zone
-- and band edges, both hemispheres.
local pts={
    {41.6,41.6},{43.1,40.0},{44.9,38.0},{42.2,42.7},{36.2,-115.0},{37.2,-116.1},{49.3,-0.4},{50.5,1.9},
    {25.3,55.4},{27.2,56.3},{24.4,54.5},{33.5,36.3},{35.0,35.0},{36.6,37.2},{13.5,144.8},{15.2,145.7},
    {-51.7,-57.9},{-52.8,-69.3},{-54.8,-68.3},{-41.0,-71.5},{30.0,32.6},{31.2,34.3},{68.9,33.0},{69.7,18.9},
    {67.9,26.4},{34.5,69.2},{31.6,65.7},{33.3,44.4},{36.2,43.9},{51.0,9.0},{52.5,13.4},{50.1,8.7},
    {0.0001,36.0},{-0.0001,36.0},{8.0,30.0},{-8.0,-30.0},{40.0,41.9999},{40.0,42.0001},{55.99,6.0},{56.01,6.0},
    {63.99,7.0},{72.5,5.0},{72.5,15.0},{38.8895,-77.0353},{-33.857,151.215},{-79.9,10.0},{83.9,-30.0},{60.0,-0.0001},
}
-- extra points on a coarse grid over the DCS areas
for lat=-56,72,8 do for lon=-120,150,15 do pts[#pts+1]={lat+0.37,lon+0.61} end end
-- and points with arbitrary decimals (fixed pseudo-random sequence)
local seed=12345
local function rnd() seed=(seed*1103515245+12345)%2147483648;return seed/2147483648 end
for _=1,200 do pts[#pts+1]={-79.5+rnd()*163,-180+rnd()*360} end
local worst={mgrs=0,utm=0,ddm=0,dms=0,mgrs_ed=0}
for _,p in ipairs(pts) do
    local lat,lon=p[1],p[2]
    local zone,E,N=coords.to_utm(lat,lon)
    local g=coords.to_mgrs(lat,lon)
    local rec={lat=lat,lon=lon,zone=zone,E=E,N=N}
    if g then
        rec.mgrs=coords.mgrs_text(lat,lon)
        rec.band,rec.col,rec.row,rec.e,rec.n=g.band,g.col,g.row,g.e,g.n
        local la,lo=coords.from_mgrs(g.zone,g.band,g.col,g.row,g.e,g.n)
        if la then
            -- MGRS is truncated to 1 m: the corner is within sqrt(2) m (plus the scale of the grid)
            local d=dist(lat,lon,la,lo)
            if d>worst.mgrs then worst.mgrs=d end
        else
            check('from_mgrs '..rec.mgrs,false,tostring(lo))
        end
    end
    local la,lo=coords.from_utm(zone,E,N,lat<0)
    local d=dist(lat,lon,la,lo)
    if d>worst.utm then worst.utm=d end
    for _,fmt in ipairs({"DDM","DMS","MGRS"}) do
        local st=coords.editor(fmt,lat,lon)
        local a,o=coords.value(st)
        if a then
            local dd=dist(lat,lon,a,o)
            local key=(fmt=="MGRS") and "mgrs_ed" or fmt:lower()
            if dd>worst[key] then worst[key]=dd end
            if fmt~="MGRS" or g then
                local line1,line2=table.concat(st.lines[1]),table.concat(st.lines[2])
                rec[fmt]=line1.." / "..line2
            end
        elseif fmt~="MGRS" or g then
            check('editor value '..fmt..' '..lat..' '..lon,false,tostring(o))
        end
    end
    rec.ddm_text=coords.ddm_text(lat,lon)
    local parts={}
    for k,v in pairs(rec) do
        parts[#parts+1]=string.format('"%s":%s',k,type(v)=="string" and string.format('%q',v) or string.format('%.17g',v))
    end
    print('JSON {'..table.concat(parts,',')..'}')
end
check(string.format('UTM round trip within 5 mm (worst %.2g m)',worst.utm),worst.utm<0.005)
check(string.format('MGRS round trip within 1.5 m (worst %.2f m)',worst.mgrs),worst.mgrs<1.5)
check(string.format('DDM editor within 2 m (worst %.2f m)',worst.ddm),worst.ddm<2)
check(string.format('DMS editor within 3.5 m (worst %.2f m)',worst.dms),worst.dms<3.5)
check(string.format('MGRS editor within 1.5 m (worst %.2f m)',worst.mgrs_ed),worst.mgrs_ed<1.5)

-- Editor behaviour
local st=coords.editor("DDM",42.0,41.75)
check('DDM text',table.concat(st.lines[1])=="N 42o00.000'" and table.concat(st.lines[2])=="E 041o45.000'",
    table.concat(st.lines[1]).." "..table.concat(st.lines[2]))
check('DDM starts on the degrees',select(2,coords.selected(st))==3)
coords.move(st,-1);check('left from the degrees: hemisphere',select(2,coords.selected(st))==1)
coords.change(st,1);check('hemisphere toggles',st.lines[1][1]=="S")
coords.change(st,1);coords.move(st,1)
for _=1,2 do coords.move(st,1) end            -- tens of minutes
check('on the tens of minutes',select(2,coords.selected(st))==6)
for _=1,5 do coords.change(st,1) end
check('tens of minutes 0..5 then wrap',st.lines[1][6]=="5");coords.change(st,1);check('wraps to 0',st.lines[1][6]=="0")
coords.change(st,-1);check('down from 0 goes to 5',st.lines[1][6]=="5")
local a,o=coords.value(st);check('value 42 50.000',a and math.abs(a-(42+50/60))<1e-9,tostring(a))
st.lines[1][3]="9";local a2,why=coords.value(st);check('latitude 92 rejected',a2==nil and why=="LATITUDE",tostring(why))
local sd=coords.editor("DMS",-33.857,151.215)
check('DMS text',table.concat(sd.lines[1])=="S 33o51'25.2\"" and table.concat(sd.lines[2])=="E 151o12'54.0\"",
    table.concat(sd.lines[1]).." "..table.concat(sd.lines[2]))
local sm=coords.editor("MGRS",38.8895,-77.0353)
check('MGRS lines',table.concat(sm.lines[1])=="18S UJ",table.concat(sm.lines[1]))
local l,c=coords.selected(sm);check('MGRS starts on the easting',l==2 and c==1)
-- reformat keeps the point
local r=coords.reformat(coords.editor("DDM",25.3,55.4),"MGRS")
local ra,ro=coords.value(r);check('reformat DDM -> MGRS keeps the point',ra and dist(25.3,55.4,ra,ro)<3)
-- a bad 100 km square
local bad=coords.editor("MGRS",41.6,41.6);bad.lines[1][5]="J"
local ba,bw=coords.value(bad);check('column letter of another zone rejected',ba==nil and bw=="100 KM SQUARE",tostring(ba).." "..tostring(bw))
-- the column letter cycles within the letters of the zone (37: A..H)
local cyc=coords.editor("MGRS",41.6,41.6)
for k,e in ipairs(cyc.edit) do if e[3]=="C" then cyc.sel=k end end
local seen={}
for _=1,8 do coords.change(cyc,1);seen[#seen+1]=cyc.lines[1][5] end
check('column letters of zone 37',table.concat(seen)=="HABCDEFG",table.concat(seen))
-- band edges in the southern hemisphere (northing lowest at the zone edge)
for _,p in ipairs({{-8.0,-30.0},{-16.0,-66.0},{-40.0,-72.0},{-48.0,-60.0},{-56.0,-66.0}}) do
    local g=coords.to_mgrs(p[1],p[2])
    local a,o=coords.from_mgrs(g.zone,g.band,g.col,g.row,g.e,g.n)
    check('south band edge '..p[1]..' '..p[2],a and dist(p[1],p[2],a,o)<1.5,tostring(a))
end
-- ddm text
check('ddm_text',coords.ddm_text(-51.7,-57.9)=="S51 42.000 W057 54.000",coords.ddm_text(-51.7,-57.9))
print('failures '..fails)
os.exit(fails==0 and 0 or 1)
