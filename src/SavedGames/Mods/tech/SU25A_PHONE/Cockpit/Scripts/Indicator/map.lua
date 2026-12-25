-- Screen base and the NAV page map. The map viewport is a stencil mask (the
-- paper background); map content hangs under a frame that the device turns
-- (track-up) and pans (ownship position), so the map moves with three
-- parameters per update. Content pieces are written only when a map tile or
-- a layer is (re)built. Draw order: water, contours, shore, grid, runways,
-- route, course line, towns, airfields, waypoints, labels, ownship, buttons.
return function(L,cfg,opt)
local K=cfg.colors
local V=cfg.view
-- Screen base (also the status bar background).
local screen=L.rrect_pts(0,0,cfg.screen.w,cfg.screen.h,cfg.screen.r,5)
if opt.model then
    -- Clip the status background to its own strip, keeping the top corners.
    local strip={}
    for _,pt in ipairs(screen) do
        if pt[2]>V.y1 then strip[#strip+1]=pt end
    end
    local half=#strip/2
    table.insert(strip,half+1,{strip[half+1][1],V.y1})
    table.insert(strip,half+1,{strip[half][1],V.y1})
    screen=strip
end
L.poly("PH_SCREEN","PH_PHONE",screen,K.STATUS)
-- NAV page (PAGE 1; the CAL page 2 shows it underneath its frame).
local p,c=L.gate({{"PH_PAGE",.9,2.1}})
local NAV=L.node("PH_NAV","PH_PHONE",nil,p,c)
L.poly("PH_MAP_BG",NAV,{{V.x0,V.y1},{V.x1,V.y1},{V.x1,V.y0},{V.x0,V.y0}},K.PAPER,nil,nil,"mask")

-- Map frame: anchor (ownship on the screen) -> rotation -> pan.
L.mover("PH_MAP_ANCHOR",NAV,nil,"PH_ANCHOR_Y")
-- Conjugate an in-plane turn by a quarter turn, like PH_SHK_P.
local function pitch(name,parent,sign)
    L.node(name.."_A",parent,nil,nil,nil,{0,90,0})
    L.turn(name.."_B",name.."_A","PH_TILT",sign*cfg.tilt)
    return L.node(name,name.."_B",nil,nil,nil,{0,-90,0})
end
local function upright(name,parent,pos)
    return pitch(name,L.turn(name.."_UNROT",parent,"PH_MAP_ROT",-1,nil,pos),-1)
end
local ground=pitch("PH_GROUND","PH_MAP_ANCHOR",1)
L.turn("PH_MAP_TURN",ground,"PH_MAP_ROT",1)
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
-- the active leg as a green ribbon with a darker edge
bands("PH_CRSE_",crs_t,"PH_CRS_L",220,3.2,K.GO_EDGE,"map")
bands("PH_CRS_",crs_t,"PH_CRS_L",220,2.25,K.GO,"map")
-- Distance gates keep chevrons on the active leg, including at close range.
for y=12,210,10 do
    local gp,gc=L.gate({{"PH_CRS_L",L.m(y+1),1e6}})
    L.line("PH_LEG_MARK_"..y,crs_t,{{-.71,y,0,y+.84},{0,y+.84,.71,y}},
        .22,{225,255,244,215},gp,gc,"map",0)
end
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
    local up=upright(cfg.pname("FL",nil,i,"U"),r)
    L.ptext(cfg.pname("FL",nil,i,"T"),up,0,-4.4,2.5,K.FIELD_TEXT,"CenterCenter","%s",cfg.pname("FL",nil,i,"S"),nil,"map")
end
-- Waypoints: white disc, red rim, number (upright).
for i=1,cfg.wp_max do
    local up=upright(cfg.pname("WP",nil,i,"U"),root("WP",nil,i))
    L.poly(cfg.pname("WP",nil,i,"F"),up,L.circle_pts(0,0,2.0,18),K.WP_FILL,nil,nil,"map")
    local v,ix=L.band(L.circle_pts(0,0,2.05,18),L.circle_pts(0,0,1.5,18))
    L.mesh(cfg.pname("WP",nil,i,"M"),up,v,ix,K.ROUTE,nil,nil,"map")
    L.ptext(cfg.pname("WP",nil,i,"T"),up,0,0,2.1,K.WP_TEXT,"CenterCenter","%.0f",cfg.pname("WP",nil,i,"N"),nil,"map")
end
-- User points (U1..U9): cyan diamond, name tag (upright).
for i=1,cfg.user_points do
    local r=L.mover("PH_UP_"..i.."_R",MAP,"PH_UP_"..i.."_X","PH_UP_"..i.."_Y",{{"PH_UP_"..i.."_ON",.5,1.5}})
    L.poly("PH_UP_"..i.."_E",r,{{0,2.9},{2.9,0},{0,-2.9},{-2.9,0}},K.USER_EDGE,nil,nil,"map")
    L.poly("PH_UP_"..i.."_F",r,{{0,2.2},{2.2,0},{0,-2.2},{-2.2,0}},K.USER,nil,nil,"map")
    local up=upright("PH_UP_"..i.."_U",r)
    L.text("PH_UP_"..i.."_T",up,3.6,0,2.5,K.USER_EDGE,"LeftCenter","U"..i,nil,nil,nil,"map",L.BOLD)
end
-- Active waypoint: magenta ring around it.
local aw=L.mover("PH_AWP_R",MAP,"PH_AWP_X","PH_AWP_Y",{{"PH_AWP_ON",.5,1.5}})
local v,ix=L.band(L.circle_pts(0,0,3.8,24),L.circle_pts(0,0,2.9,24))
L.mesh("PH_AWP_M",upright("PH_AWP_UP",aw),v,ix,K.GO_EDGE,nil,nil,"map")
-- Town names (upright), declutterd by the device.
for i=1,cfg.town_labels do
    local r=root("TL",nil,i)
    local up=upright(cfg.pname("TL",nil,i,"U"),r)
    L.ptext(cfg.pname("TL",nil,i,"T"),up,1.9,0,2.6,K.TOWN_TEXT,"LeftCenter","%s",cfg.pname("TL",nil,i,"S"),nil,"map")
end

-- Ownship (screen space; with the map cursor the map is centred on the
-- cursor and the ownship sits at its offset from it): a compass ring that
-- turns with the map (N E S W, letters upright), the dashed track line ahead
-- and the aircraft symbol. Use ground coordinates even in cursor mode.
L.mover("PH_OWN",ground,"PH_OWN_X","PH_OWN_Y",{{"PH_OWN_OFF",-.5,.5}})
local OS=cfg.ownship
local R=OS.ring
do
    local compass=L.node("PH_COMPASS","PH_OWN",nil,L.gate({{"PH_TILT",.5,1.5}}))
    L.poly("PH_RING_F",compass,L.circle_pts(0,0,R,36),K.RING_FILL,nil,nil,"map")
    local ring=L.turn("PH_RING_T",compass,"PH_MAP_ROT",1)
    -- four arcs between the letters
    local gap=math.rad(13)
    for q=0,3 do
        local a0,a1=q*math.pi/2+gap,(q+1)*math.pi/2-gap
        local n=8
        local v,ix={},{}
        for k=0,n do
            local a=a0+(a1-a0)*k/n
            v[#v+1]={(R+0.2)*math.sin(a),(R+0.2)*math.cos(a)}
            v[#v+1]={(R-0.2)*math.sin(a),(R-0.2)*math.cos(a)}
        end
        for k=0,n-1 do
            local o=2*k
            for _,t in ipairs({o,o+2,o+3,o,o+3,o+1}) do ix[#ix+1]=t end
        end
        L.mesh("PH_RING_A"..q,ring,v,ix,K.RING,nil,nil,"map")
    end
    for q,ch in ipairs({"N","E","S","W"}) do
        local a=(q-1)*math.pi/2
        local up=upright("PH_RING_L"..q,ring,{R*math.sin(a),R*math.cos(a)})
        L.text("PH_RING_C"..q,up,0,0,2.5,(ch=="N") and K.RING_N or K.RING,"CenterCenter",ch,nil,nil,nil,"map",L.BOLD)
    end
end
local own=L.turn("PH_OWN_T","PH_OWN","PH_ARROW_ROT",1)
local function track(id,y,lo,hi)
    local dashes={}
    -- without the stencil the line must stay inside the viewport in any direction
    local track_len=L.clip and 210 or 31
    while y<track_len do dashes[#dashes+1]={0,y,0,math.min(y+2.6,track_len)};y=y+4.4 end
    do
        local pg,cg=L.gate({{"PH_TRACK_OFF",-.5,.5},{"PH_TILT",lo,hi}})
        L.line(id,own,dashes,0.35,K.TRACK,pg,cg,"map",0)
    end
end
track("PH_TRACK",5,-.5,.5)
track("PH_TRACK_TILT",R+1.8,.5,1.5)
-- TOP uses the original small, track-relative arrow.
local top=L.node("PH_TOP_ARROW",own,nil,L.gate({{"PH_TILT",-.5,.5}}))
local function arrow(name,s,color)
    L.poly(name.."L",top,{{0,4.3*s},{0,-1.5*s},{-3.1*s,-3.1*s}},color,nil,nil,"map")
    L.poly(name.."R",top,{{0,4.3*s},{3.1*s,-3.1*s},{0,-1.5*s}},color,nil,nil,"map")
end
arrow("PH_OWN_E",1.32,K.OWN_EDGE)
arrow("PH_OWN_F",1,K.OWN)
-- Rear three-quarter elevation. Screen-facing, anchored to the ground.
local aircraft=pitch("PH_AIR_UP","PH_OWN",-1)
local jet=L.node("PH_JET",aircraft,nil,L.gate({{"PH_TILT",.5,1.5}}))
local function piece(id,points,color,side)
    local v={}
    for _,pt in ipairs(points) do
        local x=pt[1]*OS.scale*(side or 1)
        v[#v+1]={x,pt[2]*OS.scale}
    end
    if side==-1 then
        for i=1,math.floor(#v/2) do v[i],v[#v+1-i]=v[#v+1-i],v[i] end
    end
    L.poly("PH_JET_"..id..(side==-1 and "_L" or "_R"),jet,v,color,nil,nil,"map")
end
for _,side in ipairs({-1,1}) do
    piece("WING",{{0,2.5},{7.2,.35},{7.2,-1.15},{0,-1.8}},K.PLANE_EDGE,side)
    piece("SKIN",{{.4,2.1},{6.95,.15},{6.95,-.7},{.4,-1.1}},K.PLANE_WING,side)
    piece("LE",{{1,2},{6.95,.15},{6.95,-.13},{1,1.4}},K.WHITE,side)
    piece("POD",{{6.55,.6},{7.1,.45},{7.18,-1.35},{6.6,-1.35}},K.PLANE_DARK,side)
    piece("ENGINE",{{.55,2.45},{1.75,2.1},{2.25,-1.65},{.65,-1.8}},K.PLANE,side)
    piece("SHADE",{{1.75,2.1},{2.08,.35},{2.3,-1.7},{1.95,-1.75}},K.PLANE_DARK,side)
    piece("RIM",L.ellipse_pts(1.53,-1.7,.81,.7,0,16),K.PLANE_DARK,side)
    piece("EXHAUST",L.ellipse_pts(1.53,-1.73,.6,.5,0,16),K.PLANE_EDGE,side)
    piece("TAIL",{{.1,-2},{3.5,-3.1},{3.55,-3.95},{0,-3.55}},K.PLANE_EDGE,side)
    piece("STAB",{{.1,-2.25},{3.3,-3.22},{3.3,-3.65},{0,-3.25}},K.PLANE_WING,side)
end
piece("BODY",{{0,5},{.78,3.6},{1,1},{.54,-3.55},{0,-4.5},{-.54,-3.55},{-1,1},{-.78,3.6}},K.PLANE)
piece("GLASS",L.ellipse_pts(0,3,.57,1.1,0,16),K.CANOPY)
piece("GLINT",L.ellipse_pts(-.19,3.36,.13,.43,0,10),K.WHITE)
piece("FIN",{{-.25,-3.9},{-.18,1.3},{.18,1.3},{.4,-3.6},{0,-4.45}},K.PLANE_EDGE)
piece("RUDDER",{{-.1,1.1},{.13,1.1},{.21,-3.5},{-.08,-3.8}},K.PLANE_DARK)
-- Map cursor: cross hair in the middle of the map (PH_CURSOR_ON).
local cy0=V.cy
local cur=L.node("PH_CUR",NAV,{0,cy0},L.gate({{"PH_CURSOR_ON",.5,1.5}}))
local arms={{-7,0,-1.6,0},{1.6,0,7,0},{0,-7,0,-1.6},{0,1.6,0,7}}
L.line("PH_CUR_W",cur,arms,1.3,K.WHITE,nil,nil,"map",0.2)
L.line("PH_CUR_B",cur,arms,0.55,K.BLACK,nil,nil,"map",0)
local vc,ic=L.band(L.circle_pts(0,0,1.0,12),L.circle_pts(0,0,0.55,12))
L.mesh("PH_CUR_C",cur,vc,ic,K.RED,nil,nil,"map")

-- Buttons over the map (screen space, inside the viewport). The compass is
-- the ring around the ownship; the menu button is on the guidance card
-- (hud.lua). Zoom buttons (up / down keys on the map).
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
L.ptext("PH_SCALE_TXT",NAV,sx,sy+2.9,2.5,K.SCALE,"LeftCenter","%s","PH_SCALE_S")
local bar=L.turn("PH_SCALE_BAR",NAV,"PH_ONE",-math.pi/2,nil,{sx,sy})
bands("PH_SCALE_",bar,"PH_SCALE_L",40,0.7,K.SCALE,nil)
L.line("PH_SCALE_T0",NAV,{{sx,sy-0.9,sx,sy+0.9}},0.5,K.SCALE,nil,nil,nil,0)
local tick=L.mover("PH_SCALE_TE",NAV,"PH_SCALE_L",nil,nil,{sx,sy})
L.line("PH_SCALE_T1",tick,{{0,-0.9,0,0.9}},0.5,K.SCALE,nil,nil,nil,0)
-- Map building indicator.
L.text("PH_LOADING",NAV,4,V.y0+3.4,2.4,K.ICON,"CenterCenter","LOADING MAP...",nil,L.gate({{"PH_LOADING",.5,1.5}}))
end
