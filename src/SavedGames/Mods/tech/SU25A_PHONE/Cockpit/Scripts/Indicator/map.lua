-- Screen base and the NAV page map. The map viewport is a stencil mask (the
-- paper background); map content hangs under a frame that the device turns
-- (track-up) and pans (ownship position), so the map moves with three
-- parameters per update. Content pieces are written only when a map tile or
-- a layer is (re)built. Draw order: water, contours, shore, grid, runways,
-- route, course line, towns, airfields, waypoints, labels, ownship, buttons.
return function(L,cfg)
local K=cfg.colors
local V=cfg.view
-- Screen base (also the status bar background).
L.poly("PH_SCREEN","PH_PHONE",L.rrect_pts(0,0,cfg.screen.w,cfg.screen.h,cfg.screen.r,5),K.STATUS)
-- NAV page (PAGE 1; the CAL page 2 shows it underneath its frame).
local p,c=L.gate({{"PH_PAGE",.9,2.1}})
local NAV=L.node("PH_NAV","PH_PHONE",nil,p,c)
L.poly("PH_MAP_BG",NAV,{{V.x0,V.y1},{V.x1,V.y1},{V.x1,V.y0},{V.x0,V.y0}},K.PAPER,nil,nil,"mask")

-- Map frame: anchor (ownship on the screen) -> rotation -> pan.
L.mover("PH_MAP_ANCHOR",NAV,nil,"PH_ANCHOR_Y")
L.turn("PH_MAP_TURN","PH_MAP_ANCHOR","PH_MAP_ROT",1)
local MAP=L.mover("PH_MAP_PAN","PH_MAP_TURN","PH_PAN_X","PH_PAN_Y")
local function on(id,cls,i) return {{cfg.pname(id,cls,i,"ON"),.5,1.5}} end
local function root(id,cls,i) return L.mover(cfg.pname(id,cls,i,"R"),MAP,cfg.pname(id,cls,i,"X"),cfg.pname(id,cls,i,"Y"),on(id,cls,i)) end

local function pool(def)
    local color=K[def.color]
    if def.kind=="square" then
        for s,size in ipairs(def.sizes) do
            local side=size*cfg.cell_mm
            local quad={{-0.05,-0.05},{side+0.05,-0.05},{side+0.05,side+0.05},{-0.05,side+0.05}}
            for i=1,def.counts[s] do
                local r=root(def.id,s,i)
                L.poly(cfg.pname(def.id,s,i,"M"),r,quad,color,nil,nil,"map")
            end
        end
    elseif def.kind=="chord" then
        if def.band then
            -- wide band in the water colour under the line (same parameters)
            for i=1,def.count do
                local r=L.mover(cfg.pname(def.id,nil,i,"BR"),MAP,cfg.pname(def.id,nil,i,"X"),cfg.pname(def.id,nil,i,"Y"),on(def.id,nil,i))
                local t=L.turn(cfg.pname(def.id,nil,i,"BT"),r,cfg.pname(def.id,nil,i,"A"),1)
                L.line(cfg.pname(def.id,nil,i,"BM"),t,{{0,0,0,def.length}},def.band,K[def.band_color],nil,nil,"map")
            end
        end
        for i=1,def.count do
            local r=root(def.id,nil,i)
            local t=L.turn(cfg.pname(def.id,nil,i,"T"),r,cfg.pname(def.id,nil,i,"A"),1)
            L.line(cfg.pname(def.id,nil,i,"M"),t,{{0,0,0,def.length}},def.width,color,nil,nil,"map")
        end
    else -- vp: class S covers S..2S: one mesh from the root, one ending at LEN
        for cl,S in ipairs(def.classes) do
            for i=1,def.counts[cl] do
                local r=root(def.id,cl,i)
                local t=L.turn(cfg.pname(def.id,cl,i,"T"),r,cfg.pname(def.id,cl,i,"A"),1)
                L.line(cfg.pname(def.id,cl,i,"MA"),t,{{0,0,0,S}},def.width,color,nil,nil,"map")
                local tip=L.mover(cfg.pname(def.id,cl,i,"P"),t,nil,cfg.pname(def.id,cl,i,"L"))
                L.line(cfg.pname(def.id,cl,i,"MB"),tip,{{0,-S,0,0}},def.width,color,nil,nil,"map")
            end
        end
    end
end
for _,def in ipairs(cfg.pools) do if def.id~="RT" then pool(def) end end

-- Any-length line (0..lmax) from power-of-two bands, as F-15C DL's lines:
-- band n draws S..2S with one mesh from the root and one ending at LEN.
local function bands(prefix,parent,lenparam,lmax,width,color,clip)
    local band,s=1,lmax/2
    while s>=0.4 do
        local hi=(band==1) and 1e6 or 2*s
        local p1,c1=L.gate({{lenparam,L.m(s),L.m(hi)}})
        local v,ix=L.stroke({{0,0,0,s}},width)
        L.mesh(prefix.."B"..band.."A",parent,v,ix,color,p1,c1,clip)
        local p2,c2=L.gate({{lenparam,L.m(s),L.m(hi)}})
        c2[#c2+1]={"move_up_down_using_parameter",L.param(p2,lenparam),1}
        local tip=L.node(prefix.."B"..band.."T",parent,nil,p2,c2)
        local v2,ix2=L.stroke({{0,-s,0,0}},width)
        L.mesh(prefix.."B"..band.."B",tip,v2,ix2,color,nil,nil,clip)
        band,s=band+1,s/2
    end
end

-- Route legs, then the course line (ownship -> active waypoint).
for _,def in ipairs(cfg.pools) do if def.id=="RT" then pool(def) end end
local crs=L.mover("PH_CRS_R",MAP,"PH_CRS_X","PH_CRS_Y",{{"PH_CRS_ON",.5,1.5}})
local crs_t=L.turn("PH_CRS_T",crs,"PH_CRS_A",1)
bands("PH_CRS_",crs_t,"PH_CRS_L",130,0.8,K.COURSE,"map")
-- Inbound course (CRS) through the active point: the node sits on the point,
-- +y points back along the course; solid line of PH_OBS_L towards where the
-- aircraft comes from, chevrons pointing at the point, a dashed stub beyond it.
local obs=L.mover("PH_OBS_R",MAP,"PH_OBS_X","PH_OBS_Y",{{"PH_OBS_ON",.5,1.5}})
local obs_t=L.turn("PH_OBS_T",obs,"PH_OBS_A",1)
bands("PH_OBS_",obs_t,"PH_OBS_L",200,1.0,K.OBS,"map")
for n,dd in ipairs({16,40,64,88}) do
    local v,ix=L.stroke({{-1.9,dd+1.9,0,dd},{0,dd,1.9,dd+1.9}},0.75)
    local pg,cg=L.gate({{"PH_OBS_L",L.m(dd+3),1e6}})
    L.mesh("PH_OBS_CH"..n,obs_t,v,ix,K.OBS,pg,cg,"map")
end
do
    local pg,cg=L.gate({{"PH_OBS_STUB",.5,1.5}})
    L.line("PH_OBS_OUT",obs_t,{{0,-1.5,0,-4.5},{0,-7,0,-10},{0,-12.5,0,-15.5}},0.8,K.OBS,pg,cg,"map",0)
end

-- Towns: yellow dot with a darker rim.
for i=1,cfg.towns_max do
    local r=root("TD",nil,i)
    local v,ix=L.band(L.circle_pts(0,0,1.25,12),L.circle_pts(0,0,0.9,12))
    L.poly(cfg.pname("TD",nil,i,"F"),r,L.circle_pts(0,0,1.25,12),K.TOWN,nil,nil,"map")
    L.mesh(cfg.pname("TD",nil,i,"E"),r,v,ix,K.TOWN_EDGE,nil,nil,"map")
end
-- Airfields: magenta ring with the name below (upright).
for i=1,cfg.fields_max do
    local r=root("FL",nil,i)
    local v,ix=L.band(L.circle_pts(0,0,2.3,20),L.circle_pts(0,0,1.75,20))
    L.mesh(cfg.pname("FL",nil,i,"M"),r,v,ix,K.FIELD,nil,nil,"map")
    local up=L.turn(cfg.pname("FL",nil,i,"U"),r,"PH_MAP_ROT",-1)
    L.ptext(cfg.pname("FL",nil,i,"T"),up,0,-4.1,2.2,K.FIELD_TEXT,"CenterCenter","%s",cfg.pname("FL",nil,i,"S"),nil,"map")
end
-- Waypoints: white disc, red rim, number (upright).
for i=1,cfg.wp_max do
    local r=root("WP",nil,i)
    L.poly(cfg.pname("WP",nil,i,"F"),r,L.circle_pts(0,0,2.0,18),K.WP_FILL,nil,nil,"map")
    local v,ix=L.band(L.circle_pts(0,0,2.05,18),L.circle_pts(0,0,1.5,18))
    L.mesh(cfg.pname("WP",nil,i,"M"),r,v,ix,K.ROUTE,nil,nil,"map")
    local up=L.turn(cfg.pname("WP",nil,i,"U"),r,"PH_MAP_ROT",-1)
    L.ptext(cfg.pname("WP",nil,i,"T"),up,0,0,1.9,K.WP_TEXT,"CenterCenter","%.0f",cfg.pname("WP",nil,i,"N"),nil,"map")
end
-- User points (U1..U9): cyan diamond, name tag (upright).
for i=1,cfg.user_points do
    local r=L.mover("PH_UP_"..i.."_R",MAP,"PH_UP_"..i.."_X","PH_UP_"..i.."_Y",{{"PH_UP_"..i.."_ON",.5,1.5}})
    L.poly("PH_UP_"..i.."_E",r,{{0,2.9},{2.9,0},{0,-2.9},{-2.9,0}},K.USER_EDGE,nil,nil,"map")
    L.poly("PH_UP_"..i.."_F",r,{{0,2.2},{2.2,0},{0,-2.2},{-2.2,0}},K.USER,nil,nil,"map")
    local up=L.turn("PH_UP_"..i.."_U",r,"PH_MAP_ROT",-1)
    L.text("PH_UP_"..i.."_T",up,3.6,0,2.2,K.USER_EDGE,"LeftCenter","U"..i,nil,nil,nil,"map",L.BOLD)
end
-- Active waypoint: magenta ring around it.
local aw=L.mover("PH_AWP_R",MAP,"PH_AWP_X","PH_AWP_Y",{{"PH_AWP_ON",.5,1.5}})
local v,ix=L.band(L.circle_pts(0,0,3.6,24),L.circle_pts(0,0,2.9,24))
L.mesh("PH_AWP_M",aw,v,ix,K.COURSE,nil,nil,"map")
-- Town names (upright), declutterd by the device.
for i=1,cfg.town_labels do
    local r=root("TL",nil,i)
    local up=L.turn(cfg.pname("TL",nil,i,"U"),r,"PH_MAP_ROT",-1)
    L.ptext(cfg.pname("TL",nil,i,"T"),up,1.9,0,2.25,K.TOWN_TEXT,"LeftCenter","%s",cfg.pname("TL",nil,i,"S"),nil,"map")
end

-- Ownship: navigation arrow with a dashed track line ahead (screen space;
-- with the map cursor the map is centred on the cursor and the ownship sits
-- at its offset from it).
L.mover("PH_OWN",NAV,"PH_OWN_X","PH_OWN_Y",{{"PH_OWN_OFF",-.5,.5}})
local own=L.turn("PH_OWN_T","PH_OWN","PH_ARROW_ROT",1)
local dashes={}
local y=5
-- without the stencil the line must stay inside the viewport in any direction
local track_len=L.clip and 150 or 31
while y<track_len do dashes[#dashes+1]={0,y,0,math.min(y+2.6,track_len)};y=y+4.4 end
do
    local pg,cg=L.gate({{"PH_TRACK_OFF",-.5,.5}})
    L.line("PH_TRACK",own,dashes,0.35,K.TRACK,pg,cg,"map",0)
end
local function arrow(name,s,color)
    L.poly(name.."L",own,{{0,4.3*s},{0,-1.5*s},{-3.1*s,-3.1*s}},color,nil,nil,"map")
    L.poly(name.."R",own,{{0,4.3*s},{3.1*s,-3.1*s},{0,-1.5*s}},color,nil,nil,"map")
end
arrow("PH_OWN_E",1.32,K.OWN_EDGE)
arrow("PH_OWN_F",1.0,K.OWN)
-- Map cursor: cross hair in the middle of the map (PH_CURSOR_ON).
local cy0=V.cy
local cur=L.node("PH_CUR",NAV,{0,cy0},L.gate({{"PH_CURSOR_ON",.5,1.5}}))
local arms={{-7,0,-1.6,0},{1.6,0,7,0},{0,-7,0,-1.6},{0,1.6,0,7}}
L.line("PH_CUR_W",cur,arms,1.3,K.WHITE,nil,nil,"map",0.2)
L.line("PH_CUR_B",cur,arms,0.55,K.BLACK,nil,nil,"map",0)
local vc,ic=L.band(L.circle_pts(0,0,1.0,12),L.circle_pts(0,0,0.55,12))
L.mesh("PH_CUR_C",cur,vc,ic,K.RED,nil,nil,"map")

-- Buttons over the map (screen space, inside the viewport).
-- Compass: shows where north is; tap-free, the needle turns with the map.
local cx,cy=-26.5,61.0
L.poly("PH_CMP_BG",NAV,L.circle_pts(cx,cy,4.7,28),K.BUTTON)
local v2,ix2=L.band(L.circle_pts(cx,cy,4.7,28),L.circle_pts(cx,cy,4.25,28))
L.mesh("PH_CMP_RIM",NAV,v2,ix2,K.BUTTON_EDGE)
local needle=L.turn("PH_CMP_N",NAV,"PH_MAP_ROT",1,nil,{cx,cy})
L.poly("PH_CMP_NN",needle,{{0,3.5},{1.15,0},{-1.15,0}},K.RED)
L.poly("PH_CMP_NS",needle,{{0,-3.5},{-1.15,0},{1.15,0}},K.ICON)
L.text("PH_CMP_MODE_T",NAV,cx,cy-7.2,1.8,K.ICON,"CenterCenter","TRK UP",nil,L.gate({{"PH_NUP",-.5,.5}}))
L.text("PH_CMP_MODE_N",NAV,cx,cy-7.2,1.8,K.ICON,"CenterCenter","N UP",nil,L.gate({{"PH_NUP",.5,1.5}}))
-- Menu button (top right): the OK key opens the menu.
local mx,my=28.2,61.0
local MB=L.node("PH_MB",NAV,nil,L.gate({{"PH_MENU_ON",-.5,.5}}))
L.poly("PH_MB_B",MB,L.rrect_pts(mx,my,8.4,8.4,1.8,4),K.BUTTON)
local vm,im=L.band(L.rrect_pts(mx,my,8.4,8.4,1.8,4),L.rrect_pts(mx,my,7.8,7.8,1.5,4))
L.mesh("PH_MB_E",MB,vm,im,K.BUTTON_EDGE)
L.line("PH_MB_S",MB,{{mx-2.3,my+1.6,mx+2.3,my+1.6},{mx-2.3,my,mx+2.3,my},{mx-2.3,my-1.6,mx+2.3,my-1.6}},0.6,K.ICON,nil,nil,nil,0)
L.text("PH_MB_T",MB,mx,my-7.2,1.8,K.ICON,"CenterCenter","OK")
-- Zoom buttons (up / down keys on the map).
for _,b in ipairs({{"IN",28.2,22,true},{"OUT",28.2,11.5,false}}) do
    L.poly("PH_ZB_"..b[1],NAV,L.rrect_pts(b[2],b[3],8.4,8.4,1.8,4),K.BUTTON)
    local vb,ib=L.band(L.rrect_pts(b[2],b[3],8.4,8.4,1.8,4),L.rrect_pts(b[2],b[3],7.8,7.8,1.5,4))
    L.mesh("PH_ZB_"..b[1].."_E",NAV,vb,ib,K.BUTTON_EDGE)
    local seg={{b[2]-2.2,b[3],b[2]+2.2,b[3]}}
    if b[4] then seg[2]={b[2],b[3]-2.2,b[2],b[3]+2.2} end
    L.line("PH_ZB_"..b[1].."_S",NAV,seg,0.65,K.ICON,nil,nil,nil,0)
end
-- Scale bar (bottom left): label, bar of PH_SCALE_L metres, end ticks.
local sx,sy=-31,-45.2
L.ptext("PH_SCALE_TXT",NAV,sx,sy+2.7,2.2,K.BLACK,"LeftCenter","%s","PH_SCALE_S")
local bar=L.turn("PH_SCALE_BAR",NAV,"PH_ONE",-math.pi/2,nil,{sx,sy})
bands("PH_SCALE_",bar,"PH_SCALE_L",40,0.7,K.BLACK,nil)
L.line("PH_SCALE_T0",NAV,{{sx,sy-0.9,sx,sy+0.9}},0.5,K.BLACK,nil,nil,nil,0)
local tick=L.mover("PH_SCALE_TE",NAV,"PH_SCALE_L",nil,nil,{sx,sy})
L.line("PH_SCALE_T1",tick,{{0,-0.9,0,0.9}},0.5,K.BLACK,nil,nil,nil,0)
-- Map building indicator.
L.text("PH_LOADING",NAV,4,V.y0+3.2,2.0,K.ICON,"CenterCenter","LOADING MAP...",nil,L.gate({{"PH_LOADING",.5,1.5}}))
end
