-- Guidance over the map in the style of a car navigation app (screen space,
-- NAV page). Drawn after the map and before modes.lua, so the boxes and menus
-- lie over it. The card at the top: direction arrow to the active point
-- (relative to the track), the point, track / bearing or course and cross
-- track, the menu button (OK) at cfg.menu_btn. The speed disc at the top left
-- with the altitude under it (map screen only). The map orientation under the
-- zoom buttons. ETE, distance and ETA are in the bottom bar (ui.lua).
return function(L,cfg,opt)
local K=cfg.colors
local p,c=L.gate({{"PH_PAGE",.9,2.1}})
local H=L.node("PH_HUD","PH_PHONE",nil,p,c)
-- card, speed and altitude only on the map screen with no menu open (the
-- boxes and menus cover that part of the screen and show their own values)
local G=L.node("PH_HUD_MAP",H,nil,L.gate({{"PH_MODE",-.1,.1},{"PH_MENU_ON",-.5,.5}}))

-- Card.
local CD=cfg.card
local cy=(CD.y0+CD.y1)/2
L.poly("PH_CARD_SH",G,L.rrect_pts(0.3,cy-0.5,66,CD.y1-CD.y0,3.2,4),K.SHADOW)
L.poly("PH_CARD",G,L.rrect_pts(0,cy,66,CD.y1-CD.y0,3.2,4),K.CARD)
local ax=-26.9
local dir=L.turn("PH_DIR_T",G,"PH_REL_ROT",1,{{"PH_DIR_ON",.5,1.5}},{ax,cy})
L.poly("PH_DIR_HEAD",dir,{{0,5.5},{4.0,1.0},{-4.0,1.0}},K.WHITE)
L.poly("PH_DIR_SHAFT",dir,{{-1.35,1.1},{1.35,1.1},{1.35,-4.9},{-1.35,-4.9}},K.WHITE)
do
    -- (a gate list must be the last argument, or Lua keeps only its first value)
    local gp,gc=L.gate({{"PH_DIR_ON",-.5,.5}})
    L.text("PH_DIR_NONE",G,ax,cy,1.95,K.CARD_SUB,"CenterCenter","NO ROUTE",nil,gp,gc,nil,L.BOLD)
end
local tx=-20
L.ptext("PH_LEG_DISTANCE",G,tx,cy+3.2,4.35,K.WHITE,"LeftCenter","%s","PH_DIST_S",{{"PH_DIR_ON",.5,1.5}},nil,L.BOLD)
L.ptext("PH_WP_TXT",G,21.0,cy+3.2,2.4,K.WHITE,"RightCenter","%s","PH_WP_S",nil,nil,L.BOLD)
L.ptext("PH_L3",G,tx,cy-3.6,2.8,K.CARD_SUB,"LeftCenter","%s","PH_L3_S",nil,nil,L.BOLD)
-- menu button
local MB=cfg.menu_btn
L.poly("PH_MB_B",G,L.circle_pts(MB.x,MB.y,MB.r,28),K.CARD_BTN)
L.line("PH_MB_S",G,{{MB.x-2.2,MB.y+1.5,MB.x+2.2,MB.y+1.5},{MB.x-2.2,MB.y,MB.x+2.2,MB.y},{MB.x-2.2,MB.y-1.5,MB.x+2.2,MB.y-1.5}},0.6,K.WHITE,nil,nil,nil,0)

-- Speed disc and altitude pill.
local SP=L.node("PH_SPD",G)
local S=cfg.speed
L.poly("PH_SPD_SH",SP,L.circle_pts(S.x+0.3,S.y-0.5,S.r+0.2,32),K.SHADOW)
L.poly("PH_SPD_BG",SP,L.circle_pts(S.x,S.y,S.r,32),K.BUTTON)
local vs,is=L.band(L.circle_pts(S.x,S.y,S.r,32),L.circle_pts(S.x,S.y,S.r-0.45,32))
L.mesh("PH_SPD_RIM",SP,vs,is,K.BUTTON_EDGE)
L.ptext("PH_SPD_V",SP,S.x,S.y+1.3,5.4,K.SPEED,"CenterCenter","%.0f","PH_GS_N",nil,nil,L.BOLD)
L.text("PH_SPD_U",SP,S.x,S.y-3.5,1.9,K.BAR_SUB,"CenterCenter",(opt.units=="imperial") and "kt" or "km/h",nil,nil,nil,nil,L.BOLD)
local A=cfg.alt
L.poly("PH_ALT_SH",SP,L.rrect_pts(A.x+0.3,A.y-0.4,A.w,A.h,A.h/2,4),K.SHADOW)
L.poly("PH_ALT_BG",SP,L.rrect_pts(A.x,A.y,A.w,A.h,A.h/2,4),K.BUTTON)
L.text("PH_ALT_L",SP,A.x-A.w/2+1.5,A.y,1.8,K.BAR_SUB,"LeftCenter","ALT",nil,nil,nil,nil,L.BOLD)
L.ptext("PH_ALT",SP,A.x+A.w/2-1.3,A.y,3.3,K.BAR_TEXT,"RightCenter","%s","PH_ALT_S",nil,nil,L.BOLD)

-- Map orientation, under the zoom buttons.
for _,o in ipairs({{"T","TRK UP",-.5,.5},{"N","N UP",.5,1.5}}) do
    local gp,gc=L.gate({{"PH_NUP",o[3],o[4]},{"PH_TILT",-.5,.5}})
    L.text("PH_ORI_"..o[1],H,28.2,4.6,1.9,K.ICON,"CenterCenter",o[2],nil,gp,gc,nil,L.BOLD)
end
local gp,gc=L.gate({{"PH_TILT",.5,1.5}})
L.text("PH_ORI_TILT",H,28.2,4.6,1.9,K.ICON,"CenterCenter","2.5D",nil,gp,gc,nil,L.BOLD)
end
