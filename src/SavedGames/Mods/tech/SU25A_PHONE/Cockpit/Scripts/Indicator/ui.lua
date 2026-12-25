-- Phone chrome: status bar, bottom navigation panel (NAV page), DIAG page,
-- screen-off cover and the brightness overlays. All text that changes comes
-- from string parameters formatted by the device.
return function(L,cfg)
local K=cfg.colors
local PH="PH_PHONE"
local p,c=L.gate({{"PH_PAGE",.9,2.1}})
local NAV=L.node("PH_NAV_UI",PH,nil,p,c)

-- Status bar: clock left, camera hole, signal / GPS / battery right.
local sy=(cfg.status.y0+cfg.status.y1)/2
L.ptext("PH_CLOCK",PH,-30.2,sy,3.1,K.WHITE,"LeftCenter","%s","PH_TIME_S",nil,nil,L.BOLD)
L.poly("PH_CAMERA",PH,L.circle_pts(0,sy+0.2,1.15,12),{24,24,30,255})
L.poly("PH_CAMERA_LENS",PH,L.circle_pts(0,sy+0.2,0.45,8),{40,44,60,255})
-- battery: outline, level bar (stepped by the device: 1..5), nub
local bx=27.6
local vb,ib=L.band(L.rrect_pts(bx,sy,5.6,2.7,0.6,2),L.rrect_pts(bx,sy,4.9,2.0,0.3,2))
L.mesh("PH_BAT_O",PH,vb,ib,K.WHITE)
L.poly("PH_BAT_NUB",PH,{{bx+2.8,sy+0.6},{bx+3.4,sy+0.6},{bx+3.4,sy-0.6},{bx+2.8,sy-0.6}},K.WHITE)
for n=1,5 do
    local x0=bx-2.15+(n-1)*0.88
    local seg={{x0,sy+0.75},{x0+0.72,sy+0.75},{x0+0.72,sy-0.75},{x0,sy-0.75}}
    L.poly("PH_BAT_"..n,PH,seg,K.WHITE,L.gate({{"PH_BAT_LVL",math.max(n,2)-.5,99}}))
    if n==1 then L.poly("PH_BAT_LOW",PH,seg,K.AMBER,L.gate({{"PH_BAT_LVL",.5,1.5}})) end
end
L.ptext("PH_BAT_TXT",PH,24.2,sy,2.4,K.WHITE,"RightCenter","%s","PH_BATT_S")
-- signal bars
for n=1,4 do
    local x0=10.2+(n-1)*1.05
    local h=0.7+n*0.48
    L.poly("PH_SIG_"..n,PH,{{x0,sy-1.1+h},{x0+0.75,sy-1.1+h},{x0+0.75,sy-1.1},{x0,sy-1.1}},n<=3 and K.WHITE or K.LIGHT)
end
-- GPS: green dot with a ring when the fix is good
L.poly("PH_GPS_DOT",PH,L.circle_pts(7.2,sy,0.55,10),K.GREEN,L.gate({{"PH_GPS",.5,1.5}}))
local vg,ig=L.band(L.circle_pts(7.2,sy,1.3,16),L.circle_pts(7.2,sy,0.95,16))
L.mesh("PH_GPS_RING",PH,vg,ig,K.GREEN,L.gate({{"PH_GPS",.5,1.5}}))
L.mesh("PH_GPS_RING_OFF",PH,vg,ig,K.LIGHT,L.gate({{"PH_GPS",-.5,.5}}))

-- Bottom bar (rounded bottom corners like the screen): a light card with the
-- time and distance to go (large) and the arrival time under them. The
-- direction arrow, the point, speed and altitude are over the map (hud.lua).
local P0,P1=cfg.panel.y0,cfg.panel.y1
L.poly("PH_PANEL",NAV,{{-34,P1},{34,P1},{34,P0+3.5},{-34,P0+3.5}},K.PANEL)
L.poly("PH_PANEL_LOW",NAV,L.rrect_pts(0,P0+3.5,68,7,cfg.screen.r,5),K.PANEL)
local by=(P0+P1)/2
L.poly("PH_BAR",NAV,L.rrect_pts(0,by-0.3,65,22.0,4.6,5),K.BAR)
L.poly("PH_BAR_GRIP",NAV,L.rrect_pts(0,P1-2.3,8,0.9,0.45,2),{196,198,206,255})
L.ptext("PH_ETE",NAV,-1.6,by+3.0,6.2,K.BAR_TEXT,"RightCenter","%s","PH_ETE_S",nil,nil,L.BOLD)
L.poly("PH_BAR_DOT",NAV,L.circle_pts(0.3,by+3.0,0.45,8),K.BAR_SUB)
L.ptext("PH_DIST",NAV,2.2,by+3.0,6.2,K.BAR_TEXT,"LeftCenter","%s","PH_DIST_S",nil,nil,L.BOLD)
L.ptext("PH_ETA",NAV,0,by-5.7,3.6,K.BAR_SUB,"CenterCenter","%s","PH_ETA_S",nil,nil,L.BOLD)

-- DIAG page (PAGE 0): raw state for troubleshooting.
p,c=L.gate({{"PH_PAGE",-.1,.1}})
local D=L.node("PH_DIAG",PH,nil,p,c)
L.poly("PH_DIAG_BG",D,{{-34,cfg.status.y0},{34,cfg.status.y0},{34,P0+3.5},{-34,P0+3.5}},{16,18,22,255})
L.poly("PH_DIAG_BG2",D,L.rrect_pts(0,P0+3.5,68,7,cfg.screen.r,5),{16,18,22,255})
L.text("PH_DIAG_TITLE",D,0,64.5,3.0,K.GREEN,"CenterCenter","SU-25A PHONE DIAG V"..cfg.version,nil,nil,nil,nil,L.BOLD)
for i=1,16 do
    L.ptext("PH_DIAG_"..i,D,-31.5,57.5-(i-1)*7.2,2.35,K.WHITE,"LeftCenter","%s","PH_D"..i.."_S")
end
-- numeric line: shows even if string parameters were not displayed
L.ptext("PH_DIAG_N",D,-31.5,-57.5,2.35,K.AMBER,"LeftCenter","UPDATES %.0f","PH_D_COUNT")
L.text("PH_DIAG_HINT",D,0,P0+4.2,2.0,K.LIGHT,"CenterCenter","OK: BACK TO MAP")

-- Screen off: black display; brightness: darkening layers over the screen
-- (the glass reflections come after this, body3d.lua).
-- PH_DIM = brightness level - 1 (cfg.brightness: alpha per level).
local scr=L.rrect_pts(0,0,cfg.screen.w,cfg.screen.h,cfg.screen.r,5)
for i,a in ipairs(cfg.brightness) do
    if a>0 then L.poly("PH_DIM"..(i-1),PH,scr,{0,0,0,a},L.gate({{"PH_DIM",i-1.5,i-.5}})) end
end
L.poly("PH_OFF",PH,scr,K.BLACK,L.gate({{"PH_SCREEN",-.5,.5}}))
end
