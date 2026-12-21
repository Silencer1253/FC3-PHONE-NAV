-- Coordinates for the phone: latitude/longitude <-> UTM / MGRS (WGS84,
-- Norway and Svalbard zone exceptions), short text for the map cursor, and
-- the coordinate editor: two lines of up to 14 one-character slots per
-- format (DDM, DMS, MGRS), an ordered list of editable slots, up/down
-- changes the selected one, and the value is checked when it is used.
-- 'o' in a slot is drawn as a degree sign (a small ring).
return function()
local M={}
M.formats={"DDM","DMS","MGRS"}
M.WIDTH=14
local floor,abs=math.floor,math.abs
local A=6378137.0
local F=1/298.257223563
local E2=F*(2-F)
local EP2=E2/(1-E2)
local K0=0.9996

local function zone_of(lat,lon)
    local z=floor((lon+180)/6)+1
    if z>60 then z=60 end
    if z<1 then z=1 end
    if lat>=56 and lat<64 and lon>=3 and lon<12 then z=32 end
    if lat>=72 and lat<84 then
        if lon>=0 and lon<9 then z=31 elseif lon>=9 and lon<21 then z=33
        elseif lon>=21 and lon<33 then z=35 elseif lon>=33 and lon<42 then z=37 end
    end
    return z
end
local function arc(phi)
    local e4,e6=E2*E2,E2*E2*E2
    return A*((1-E2/4-3*e4/64-5*e6/256)*phi-(3*E2/8+3*e4/32+45*e6/1024)*math.sin(2*phi)
        +(15*e4/256+45*e6/1024)*math.sin(4*phi)-(35*e6/3072)*math.sin(6*phi))
end
-- lat/lon (degrees) -> zone, easting, northing (southern: +10,000,000).
function M.to_utm(lat,lon,zone)
    zone=zone or zone_of(lat,lon)
    local lon0=(zone-1)*6-180+3
    local dl=((lon-lon0+180)%360)-180
    local phi=math.rad(lat)
    local s,c,t=math.sin(phi),math.cos(phi),math.tan(phi)
    local N=A/math.sqrt(1-E2*s*s)
    local T=t*t
    local C=EP2*c*c
    local AA=c*math.rad(dl)
    local E=K0*N*(AA+(1-T+C)*AA^3/6+(5-18*T+T*T+72*C-58*EP2)*AA^5/120)+500000
    local Nn=K0*(arc(phi)+N*t*(AA*AA/2+(5-T+9*C+4*C*C)*AA^4/24+(61-58*T+T*T+600*C-330*EP2)*AA^6/720))
    if lat<0 then Nn=Nn+10000000 end
    return zone,E,Nn
end
function M.from_utm(zone,E,Nn,south)
    local x=E-500000
    local y=south and Nn-10000000 or Nn
    local lon0=(zone-1)*6-180+3
    local e4,e6=E2*E2,E2*E2*E2
    local mu=(y/K0)/(A*(1-E2/4-3*e4/64-5*e6/256))
    local r=math.sqrt(1-E2)
    local e1=(1-r)/(1+r)
    local phi1=mu+(3*e1/2-27*e1^3/32)*math.sin(2*mu)+(21*e1^2/16-55*e1^4/32)*math.sin(4*mu)
        +(151*e1^3/96)*math.sin(6*mu)+(1097*e1^4/512)*math.sin(8*mu)
    local s,c,t=math.sin(phi1),math.cos(phi1),math.tan(phi1)
    local N1=A/math.sqrt(1-E2*s*s)
    local T1=t*t
    local C1=EP2*c*c
    local R1=A*(1-E2)/(1-E2*s*s)^1.5
    local D=x/(N1*K0)
    local lat=phi1-(N1*t/R1)*(D*D/2-(5+3*T1+10*C1-4*C1*C1-9*EP2)*D^4/24
        +(61+90*T1+298*C1+45*T1*T1-252*EP2-3*C1*C1)*D^6/720)
    local lon=math.rad(lon0)+(D-(1+2*T1+C1)*D^3/6+(5-2*C1+28*T1-3*C1*C1+8*EP2+24*T1*T1)*D^5/120)/c
    return math.deg(lat),((math.deg(lon)+180)%360)-180
end

local BANDS="CDEFGHJKLMNPQRSTUVWX"        -- 8 degrees from -80 (X: 72..84)
local COLS={"ABCDEFGH","JKLMNPQR","STUVWXYZ"}
local ROWS="ABCDEFGHJKLMNPQRSTUV"
local ALLCOLS="ABCDEFGHJKLMNPQRSTUVWXYZ"
local function band_of(lat)
    if lat<-80 or lat>84 then return nil end
    local i=math.min(20,floor((lat+80)/8)+1)
    return BANDS:sub(i,i)
end
-- MGRS {zone, band, col, row, e, n} (metres inside the 100 km square, truncated).
function M.to_mgrs(lat,lon)
    local band=band_of(lat)
    if not band then return nil end
    local zone,E,Nn=M.to_utm(lat,lon)
    local set=COLS[(zone-1)%3+1]
    local ci=floor(E/100000)
    if ci<1 or ci>8 then return nil end
    local ri=(floor(Nn/100000)+((zone%2==0) and 5 or 0))%20
    return {zone=zone,band=band,col=set:sub(ci,ci),row=ROWS:sub(ri+1,ri+1),e=floor(E%100000),n=floor(Nn%100000)}
end
-- The row letters repeat every 2000 km of northing: of the candidates the
-- one whose latitude is in the latitude band is taken (a band is 8 degrees,
-- about 890 km, so only one fits).
function M.from_mgrs(zone,band,col,row,e,n)
    local bi=BANDS:find(band,1,true)
    if not bi or zone<1 or zone>60 then return nil,"ZONE/BAND" end
    local ci=COLS[(zone-1)%3+1]:find(col,1,true)
    local ri=ROWS:find(row,1,true)
    if not ci or not ri then return nil,"100 KM SQUARE" end
    local E=ci*100000+e
    local r=(ri-1-((zone%2==0) and 5 or 0))%20
    local base=r*100000+n
    local south=bi<=10
    local lat0=-80+(bi-1)*8
    local lat1=lat0+((bi==20) and 12 or 8)
    local mid=(lat0+lat1)/2
    local best,blat,blon=nil,nil,nil
    for k=0,4 do
        local Nn=base+k*2000000
        if Nn<10000000 then
            local lat,lon=M.from_utm(zone,E,Nn,south)
            if lat>=lat0-0.5 and lat<=lat1+0.5 and (not best or abs(lat-mid)<best) then
                best,blat,blon=abs(lat-mid),lat,lon
            end
        end
    end
    if not best then return nil,"BAND" end
    return blat,blon
end

local function hemi(v,pos,neg) return v<0 and neg or pos end
-- Map cursor text: "N42 31.250 E041 45.320" (degrees, decimal minutes).
function M.ddm_text(lat,lon)
    local function part(v,w,pos,neg)
        local x=abs(v)
        local d=floor(x)
        local m=floor((x-d)*60000+0.5)
        if m>=60000 then d=d+1;m=0 end
        return string.format("%s%0"..w.."d %02d.%03d",hemi(v,pos,neg),d,floor(m/1000),m%1000)
    end
    return part(lat,2,"N","S").." "..part(lon,3,"E","W")
end
function M.mgrs_text(lat,lon)
    local g=M.to_mgrs(lat,lon)
    if not g then return "" end
    return string.format("%02d%s %s%s %05d %05d",g.zone,g.band,g.col,g.row,g.e,g.n)
end

---------------------------------------------------------------- editor
local function chars(s) local t={} for ch in s:gmatch(".") do t[#t+1]=ch end return t end
-- Two lines of characters for a position in a format.
local function lines_for(fmt,lat,lon)
    if fmt=="MGRS" then
        local g=M.to_mgrs(lat,lon) or {zone=37,band="T",col="E",row="M",e=0,n=0}
        return {chars(string.format("%02d%s %s%s",g.zone,g.band,g.col,g.row)),chars(string.format("%05d %05d",g.e,g.n))}
    end
    local function part(v,w,pos,neg)
        local x=abs(v)
        if fmt=="DDM" then
            local d=floor(x)
            local m=floor((x-d)*60000+0.5)
            if m>=60000 then d=d+1;m=0 end
            return chars(string.format("%s %0"..w.."do%02d.%03d'",hemi(v,pos,neg),d,floor(m/1000),m%1000))
        end
        local t=floor(x*36000+0.5)                      -- tenths of seconds
        local d=floor(t/36000);t=t-d*36000
        local m=floor(t/600);t=t-m*600
        return chars(string.format("%s %0"..w.."do%02d'%02d.%d\"",hemi(v,pos,neg),d,m,floor(t/10),t%10))
    end
    return {part(lat,2,"N","S"),part(lon,3,"E","W")}
end
-- Editable slots of a format, in cursor order: {line, col, kind, top digit}.
-- The tens of minutes and of seconds only go 0..5.
local function edits(fmt,lines)
    local out={}
    for l=1,2 do
        local prev=nil
        for c,ch in ipairs(lines[l]) do
            local kind,top=nil,9
            if fmt=="MGRS" then
                if l==1 then kind=(c<=2 and "Z") or (c==3 and "B") or (c==5 and "C") or (c==6 and "R") or nil
                elseif ch:match("%d") then kind="D" end
            elseif c==1 then kind="H"
            elseif ch:match("%d") then
                kind="D"
                if prev=="o" or prev=="'" then top=5 end
            end
            if kind then out[#out+1]={l,c,kind,top} end
            prev=ch
        end
    end
    return out
end
function M.editor(fmt,lat,lon)
    local st={fmt=fmt,lines=lines_for(fmt,lat,lon),sel=1}
    st.edit=edits(fmt,st.lines)
    if fmt=="MGRS" then
        for k,e in ipairs(st.edit) do if e[1]==2 then st.sel=k;break end end   -- first easting digit
    else
        st.sel=2                                        -- first digit of the latitude degrees
    end
    return st
end
function M.move(st,d)
    st.sel=(st.sel-1+d)%#st.edit+1
end
local function cycle(set,ch,d)
    local i=set:find(ch,1,true) or 1
    i=(i-1+d)%#set+1
    return set:sub(i,i)
end
function M.change(st,d)
    local s=st.edit[st.sel]
    local line=st.lines[s[1]]
    local ch=line[s[2]]
    local k=s[3]
    if k=="H" then line[s[2]]=({N="S",S="N",E="W",W="E"})[ch] or ch
    elseif k=="D" or k=="Z" then line[s[2]]=tostring((tonumber(ch)+d)%((s[4] or 9)+1))
    elseif k=="B" then line[s[2]]=cycle(BANDS,ch,d)
    elseif k=="C" then
        -- the column letters of the zone typed on the line (all when it is not valid)
        local z=tonumber((st.lines[1][1] or "")..(st.lines[1][2] or ""))
        line[s[2]]=cycle((z and z>=1 and z<=60) and COLS[(z-1)%3+1] or ALLCOLS,ch,d)
    elseif k=="R" then line[s[2]]=cycle(ROWS,ch,d) end
end
-- Type a digit into the selected character and move on to the next one,
-- UFC style: on N/S 2 = N and 8 = S, on E/W 6 = E and 4 = W. Returns true,
-- or false and what the character takes (letters only change with up/down).
function M.type(st,d)
    local s=st.edit[st.sel]
    local line=st.lines[s[1]]
    local k=s[3]
    if k=="D" or k=="Z" then
        local top=s[4] or 9
        if d>top then return false,"0-"..top.." HERE" end
        line[s[2]]=tostring(d)
    elseif k=="H" then
        local ch
        if s[1]==1 then ch=(d==2 and "N") or (d==8 and "S") else ch=(d==6 and "E") or (d==4 and "W") end
        if not ch then return false,(s[1]==1) and "2 = N   8 = S" or "6 = E   4 = W" end
        line[s[2]]=ch
    else
        return false,"LETTER: UP / DOWN"
    end
    if st.sel<#st.edit then st.sel=st.sel+1 end
    return true
end
function M.selected(st) local s=st.edit[st.sel];return s[1],s[2] end
-- Position of the editor's text, or nil and a short reason.
function M.value(st)
    local L1,L2=table.concat(st.lines[1]),table.concat(st.lines[2])
    if st.fmt=="MGRS" then
        local z,b,c,r=L1:match("^(%d%d)(%a) (%a)(%a)$")
        local e,n=L2:match("^(%d%d%d%d%d) (%d%d%d%d%d)$")
        if not z or not e then return nil,"FORMAT" end
        return M.from_mgrs(tonumber(z),b,c,r,tonumber(e),tonumber(n))
    end
    local function part(s,w,pos)
        local h,d,m,rest
        if st.fmt=="DDM" then
            h,d,m,rest=s:match("^(%a) (%d+)o(%d%d)%.(%d%d%d)'$")
            if not h then return nil end
            d,m=tonumber(d),tonumber(m)+tonumber(rest)/1000
        else
            local sec,ten
            h,d,m,sec,ten=s:match("^(%a) (%d+)o(%d%d)'(%d%d)%.(%d)\"$")
            if not h then return nil end
            sec=tonumber(sec)+tonumber(ten)/10
            if sec>=60 then return nil end
            d,m=tonumber(d),tonumber(m)+sec/60
        end
        if #(s:match("^%a (%d+)o"))~=w or m>=60 then return nil end
        local v=d+m/60
        return (h==pos) and v or -v
    end
    local lat,lon=part(L1,2,"N"),part(L2,3,"E")
    if not lat or abs(lat)>90 then return nil,"LATITUDE" end
    if not lon or abs(lon)>180 then return nil,"LONGITUDE" end
    return lat,lon
end
-- Same position in another format (keeps the old text if it is not valid).
function M.reformat(st,fmt)
    local lat,lon=M.value(st)
    if not lat then return st end
    return M.editor(fmt,lat,lon)
end
return M
end
