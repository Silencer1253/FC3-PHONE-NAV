-- Overlays of the NAV page for the course and go-to functions (screen space,
-- over the map): the course box (PH_MODE 1), the map cursor box (2), the
-- coordinate editor (3), the course deviation bar, the "user point active"
-- tag, the menu (PH_MENU_ON) and short messages. All changing text comes
-- from string parameters. Key hints name the five keys: arrows and OK.
return function(L,cfg)
local K=cfg.colors
local p,c=L.gate({{"PH_PAGE",.9,2.1}})
local NAV=L.node("PH_MODES",'PH_PHONE',nil,p,c)
local function box(name,parent,cy,h)
    L.poly(name,parent,L.rrect_pts(0,cy,64,h,2.6,4),K.MODE_BG)
end
local function mode(n) return L.gate({{"PH_MODE",n-.1,n+.1}}) end

-- 1 Course (CRS) for the active point.
local M1=L.node("PH_M1",NAV,nil,mode(1))
box("PH_M1_BG",M1,57.8,19.6)
L.ptext("PH_M1_T",M1,0,64.2,2.2,K.MODE_TITLE,"CenterCenter","%s","PH_CRSM_T")
L.ptext("PH_M1_V",M1,0,57.6,5.2,K.WHITE,"CenterCenter","%s","PH_CRSM_S",nil,nil,L.BOLD)
L.text("PH_M1_H",M1,0,51.2,1.75,K.LIGHT,"CenterCenter","< > 1  ^ v 10  0-9: TYPE  OK: SET  HOLD OK: CANCEL")

-- 2 Map cursor.
local M2=L.node("PH_M2",NAV,nil,mode(2))
box("PH_M2_BG",M2,57.0,21.0)
L.text("PH_M2_T",M2,-30,64.3,2.2,K.MODE_TITLE,"LeftCenter","MAP CURSOR",nil,nil,nil,nil,L.BOLD)
L.ptext("PH_M2_1",M2,30,64.3,2.3,K.WHITE,"RightCenter","%s","PH_CUR1_S",nil,nil,L.BOLD)
L.ptext("PH_M2_2",M2,-30,59.9,2.3,K.WHITE,"LeftCenter","%s","PH_CUR2_S")
L.ptext("PH_M2_3",M2,-30,55.8,2.0,K.LIGHT,"LeftCenter","%s","PH_CUR3_S")
L.ptext("PH_M2_4",M2,-30,51.9,2.1,K.HILITE,"LeftCenter","%s","PH_CUR4_S")
L.text("PH_M2_H",M2,0,48.4,1.7,K.LIGHT,"CenterCenter","ARROWS: MOVE   OK: GO / SAVE   HOLD OK: EXIT")

-- 3 Coordinate editor: two lines of 14 one-character slots; the keypad
-- (below) shows the digit keys, UFC style.
local M3=L.node("PH_M3",NAV,nil,mode(3))
box("PH_M3_BG",M3,50.0,35.2)
L.text("PH_M3_T",M3,0,64.0,2.4,K.MODE_TITLE,"CenterCenter","GO TO COORDINATES",nil,nil,nil,nil,L.BOLD)
-- FORMAT field: selected with < from the first character, changed with ^ v
local fp,fc=L.gate({{"PH_CE_FSEL",.5,1.5}})
L.poly("PH_M3_FSEL",M3,L.rrect_pts(-1.5,59.4,15,4.6,0.8,2),{60,210,240,70},fp,fc)
L.poly("PH_M3_FSELU",M3,{{-8,56.6},{5,56.6},{5,55.9},{-8,55.9}},K.HILITE,fp,fc)
L.text("PH_M3_FL",M3,-10,59.4,1.9,K.LIGHT,"RightCenter","FORMAT")
L.ptext("PH_M3_F",M3,-1.5,59.4,2.6,K.WHITE,"CenterCenter","%s","PH_CE_FMT_S",nil,nil,L.BOLD)
L.ptext("PH_M3_FD",M3,7.5,59.4,1.8,K.LIGHT,"LeftCenter","%s","PH_CE_FMTD_S")
-- selection: a light box behind the slot and a cyan bar under it
local sel=L.mover("PH_CE_SEL",M3,"PH_CE_HX","PH_CE_HY",{{"PH_CE_FSEL",-.5,.5}})
L.poly("PH_CE_SEL_B",sel,L.rrect_pts(0,0.2,4.0,5.4,0.6,2),{60,210,240,70})
L.poly("PH_CE_SEL_U",sel,{{-1.8,-2.9},{1.8,-2.9},{1.8,-3.6},{-1.8,-3.6}},K.HILITE)
local W=cfg.coord_slot
for line=1,2 do
    local y=(line==1) and 51.6 or 43.6
    for col=1,14 do
        local n=(line-1)*14+col
        local x=-W*6.5+(col-1)*W
        -- a digit is a number (DCS takes digit-only text for a number): its own "%.0f" element
        L.ptext("PH_CE_"..n,M3,x,y,3.8,K.WHITE,"CenterCenter","%s","PH_CE_"..n.."_S",{{"PH_CE_"..n.."_K",-.5,.5}},nil,L.BOLD)
        L.ptext("PH_CE_N"..n,M3,x,y,3.8,K.WHITE,"CenterCenter","%.0f","PH_CE_"..n.."_N",{{"PH_CE_"..n.."_K",.5,1.5}},nil,L.BOLD)
        local vd,id=L.band(L.circle_pts(x,y+1.25,0.62,10),L.circle_pts(x,y+1.25,0.3,10))
        L.mesh("PH_CE_D"..n,M3,vd,id,K.WHITE,L.gate({{"PH_CE_"..n.."_D",.5,1.5}}))
    end
end
L.ptext("PH_M3_MSG",M3,0,36.6,2.2,K.WHITE,"CenterCenter","%s","PH_CE_MSG_S")

-- Keypad (coordinate editor; with the 3D model also the course box; no menu
-- open): 1-9, < 0 >, the hemisphere letters on 2 / 4 / 6 / 8 (editor only);
-- a key lights up when it is used (PH_KP_HL).
local KP=L.node("PH_KP",NAV,nil,L.gate({{"PH_KP_ON",.5,1.5}}))
L.poly("PH_KP_BG",KP,L.rrect_pts(0,-26.0,64,44.0,2.6,4),{14,16,20,248})
local keys={{"1",""},{"2","N"},{"3",""},{"4","W"},{"5",""},{"6","E"},{"7",""},{"8","S"},{"9",""},{"<",""},{"0",""},{">",""}}
for i,kv in ipairs(keys) do
    local col=(i-1)%3
    local row=math.floor((i-1)/3)
    local x=-19.5+col*19.5
    local y=-11.0-row*8.9
    L.poly("PH_KP_K"..i,KP,L.rrect_pts(x,y,18.2,7.8,1.4,3),K.KEY_BG)
    L.poly("PH_KP_H"..i,KP,L.rrect_pts(x,y,18.2,7.8,1.4,3),K.KEY_HIT,L.gate({{"PH_KP_HL",i-.1,i+.1}}))
    L.text("PH_KP_T"..i,KP,x,y,3.4,(i==10 or i==12) and K.LIGHT or K.WHITE,"CenterCenter",kv[1],nil,nil,nil,nil,L.BOLD)
    if kv[2]~="" then
        local gp,gc=L.gate({{"PH_MODE",2.9,3.1}})
        L.text("PH_KP_L"..i,KP,x+5.8,y+1.2,1.9,K.USER,"CenterCenter",kv[2],nil,gp,gc,nil,L.BOLD)
    end
end
L.text("PH_KP_HINT3",KP,0,-5.6,1.6,K.LIGHT,"CenterCenter","TAP FORMAT: CHANGE    < >: MOVE    2 4 6 8: N W E S",nil,L.gate({{"PH_MODE",2.9,3.1}}))
L.text("PH_KP_HINT1",KP,0,-5.6,1.6,K.LIGHT,"CenterCenter","TYPE 3 DIGITS    < >: -1 / +1",nil,L.gate({{"PH_MODE",.9,1.1}}))
-- (the keypad bottom, under the keys, is left for the BACK / OK bar)

-- Course deviation bar (any point with a course): dots every 1/4 of full
-- scale, the needle shows where the course is; TO / FR and the full scale.
local cx,cy=cfg.cdi.x,cfg.cdi.y
local H=cfg.cdi.half
local CD=L.node("PH_CDI",NAV,nil,L.gate({{"PH_CDI_ON",.5,1.5},{"PH_MODE",-.1,1.1},{"PH_KP_ON",-.5,.5}}))
L.poly("PH_CDI_BG",CD,L.rrect_pts(cx,cy,2*H+16,5.4,2.7,4),K.CDI_BG)
for k=-4,4 do
    if k~=0 then L.poly("PH_CDI_D"..(k+5),CD,L.circle_pts(cx+k*H/4,cy,0.48,8),K.CDI_DOT) end
end
L.line("PH_CDI_C",CD,{{cx,cy-2.1,cx,cy-1.2},{cx,cy+1.2,cx,cy+2.1}},0.4,K.CDI_DOT,nil,nil,nil,0)
local needle=L.mover("PH_CDI_N",CD,"PH_CDI_X",nil,nil,{cx,cy})
L.poly("PH_CDI_NB",needle,{{-0.55,2.25},{0.55,2.25},{0.55,-2.25},{-0.55,-2.25}},K.OBS)
L.text("PH_CDI_TO",CD,cx-H-6.6,cy,1.9,K.CDI_DOT,"CenterCenter","TO",nil,L.gate({{"PH_CDI_FROM",-.5,.5}}))
L.text("PH_CDI_FR",CD,cx-H-6.6,cy,1.9,K.RED,"CenterCenter","FR",nil,L.gate({{"PH_CDI_FROM",.5,1.5}}))
L.ptext("PH_CDI_SC",CD,cx+H+7.4,cy,1.6,K.CDI_DOT,"RightCenter","%s","PH_CDI_S")

-- A user point is active: tag at the top of the map (no screen or menu open),
-- between the compass and the menu button.
local UA=L.node("PH_UA",NAV,nil,L.gate({{"PH_USR_ON",.5,1.5},{"PH_MODE",-.1,.1},{"PH_MENU_ON",-.5,.5}}))
L.poly("PH_UA_BG",UA,L.rrect_pts(0,65.6,42,5.0,2.5,4),{10,12,16,210})
L.ptext("PH_UA_T",UA,0,65.6,1.8,K.USER,"CenterCenter","%s","PH_USR_S",nil,nil,L.BOLD)

-- Menu: title bar and up to cfg.menu.rows rows of label (left) and value
-- (right, cyan); the menu top is PH_MENU_Y, the highlight PH_MENU_HY.
local MC=cfg.menu
local MN=L.node("PH_MENU",NAV,nil,L.gate({{"PH_MENU_ON",.5,1.5}}))
local MT=L.mover("PH_MENU_POS",MN,nil,"PH_MENU_Y")
L.poly("PH_MENU_TB",MT,L.rrect_pts(0,-MC.title/2,64,MC.title,1.6,3),{30,34,42,240})
L.ptext("PH_MENU_TT",MT,-29.5,-MC.title/2,2.4,K.MODE_TITLE,"LeftCenter","%s","PH_MENU_T_S",nil,nil,L.BOLD)
L.text("PH_MENU_TH",MT,29.5,-MC.title/2,1.6,K.LIGHT,"RightCenter","^ v SELECT  OK  HOLD OK: CLOSE")
for i=1,MC.rows do
    local pg,cg=L.gate({{"PH_MENU_N",i-.5,99}})
    L.poly("PH_MENU_BG"..i,MT,{{-32,MC.row_y(i)+MC.row/2},{32,MC.row_y(i)+MC.row/2},{32,MC.row_y(i)-MC.row/2},{-32,MC.row_y(i)-MC.row/2}},
        (i%2==0) and {14,16,20,236} or {20,23,28,236},pg,cg)
end
local hl=L.mover("PH_MENU_HL",MT,nil,"PH_MENU_HY")
L.poly("PH_MENU_HLB",hl,L.rrect_pts(0,0,63,MC.row-0.6,1.0,2),{60,210,240,95})
L.poly("PH_MENU_HLM",hl,{{-31.5,-(MC.row-0.6)/2},{-30.3,-(MC.row-0.6)/2},{-30.3,(MC.row-0.6)/2},{-31.5,(MC.row-0.6)/2}},K.HILITE)
for i=1,MC.rows do
    L.ptext("PH_MENU_L"..i,MT,-29.2,MC.row_y(i),2.35,K.WHITE,"LeftCenter","%s","PH_MENU_"..i.."_S",nil,nil,L.BOLD)
    -- value: text, or a number (a true course, "%03.0f") in its own element
    L.ptext("PH_MENU_V"..i,MT,29.5,MC.row_y(i),2.2,K.USER,"RightCenter","%s","PH_MENU_"..i.."_V",{{"PH_MENU_"..i.."_K",-.5,.5}},nil,L.BOLD)
    L.ptext("PH_MENU_VN"..i,MT,29.5,MC.row_y(i),2.2,K.USER,"RightCenter","%03.0f","PH_MENU_"..i.."_N",{{"PH_MENU_"..i.."_K",.5,1.5}},nil,L.BOLD)
end

-- Touch buttons (3D model; the device turns clicks on them into keys).
-- Every polygon is wound clockwise, like the rest of the page.
-- Map cursor arrows (PH_DPAD_ON): up over the middle, left / down / right below.
local DP=cfg.dpad
local DPN=L.node("PH_DPAD",NAV,nil,L.gate({{"PH_DPAD_ON",.5,1.5}}))
local pads={{"U",0,DP.up,{{0,1.5},{2.4,-1.2},{-2.4,-1.2}}},{"L",-21.9,DP.low,{{-1.5,0},{1.2,2.4},{1.2,-2.4}}},
    {"D",0,DP.low,{{0,-1.5},{-2.4,1.2},{2.4,1.2}}},{"R",21.9,DP.low,{{1.5,0},{-1.2,-2.4},{-1.2,2.4}}}}
for _,d in ipairs(pads) do
    L.poly("PH_DPAD_"..d[1],DPN,L.rrect_pts(d[2],d[3],17,DP.h,1.4,3),{14,16,20,214})
    local tri={}
    for k,v in ipairs(d[4]) do tri[k]={d[2]+v[1],d[3]+v[2]} end
    L.poly("PH_DPAD_"..d[1].."A",DPN,tri,K.HILITE)
end
-- BACK / OK bar (PH_SOFT_ON): a menu or a box is open.
local SF=cfg.soft
local SB=L.node("PH_SOFT",NAV,nil,L.gate({{"PH_SOFT_ON",.5,1.5}}))
L.poly("PH_SOFT_BACK",SB,L.rrect_pts(-21.9,SF.y,21.5,SF.h,1.6,3),{52,57,66,248})
L.poly("PH_SOFT_BACKA",SB,{{-29.6,SF.y},{-27.2,SF.y+1.6},{-27.2,SF.y-1.6}},K.WHITE)
L.text("PH_SOFT_BACKT",SB,-19.6,SF.y,2.6,K.WHITE,"CenterCenter","BACK",nil,nil,nil,nil,L.BOLD)
L.poly("PH_SOFT_OK",SB,L.rrect_pts(21.9,SF.y,21.5,SF.h,1.6,3),K.PANEL_BOX)
L.text("PH_SOFT_OKT",SB,21.9,SF.y,2.8,K.WHITE,"CenterCenter","OK",nil,nil,nil,nil,L.BOLD)

-- Short messages (MARK U3 SAVED, ROUTE WP 3, INVALID ...).
local TO=L.node("PH_TOAST",NAV,nil,L.gate({{"PH_TOAST_ON",.5,1.5}}))
L.poly("PH_TOAST_BG",TO,L.rrect_pts(0,-33.8,56,5.6,2.8,4),{10,12,16,210})
L.ptext("PH_TOAST_T",TO,0,-33.8,2.3,K.WHITE,"CenterCenter","%s","PH_TOAST_S",nil,nil,L.BOLD)
end
