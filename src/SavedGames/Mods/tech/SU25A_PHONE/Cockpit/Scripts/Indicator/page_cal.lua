-- CAL page (PAGE 2): the NAV page stays visible; a cyan frame on the case
-- outline as built, yellow corner marks that follow the SIZE item live (the
-- size itself is applied at the next cockpit load), and the live values.
return function(L,cfg,geo)
local K=cfg.colors
local p,c=L.gate({{"PH_PAGE",1.9,2.1}})
local C=L.node("PH_CAL","PH_PHONE",nil,p,c)
local hw,hh=cfg.phone.case.w/2,cfg.phone.case.h/2
L.line("PH_CAL_FRAME",C,L.outline({{-hw,hh},{hw,hh},{hw,-hh},{-hw,-hh}}),0.6,K.CAL,nil,nil,nil,0.3)
L.line("PH_CAL_CROSS",C,{{-8,0,8,0},{0,-8,0,8}},0.4,K.CAL,nil,nil,nil,0)
-- Corner marks at the pending size: positions are parameters (metres) so
-- they move with the SIZE item before the restart.
local corners={{"PH_CAL_CXN","PH_CAL_CY",-1,1},{"PH_CAL_CX","PH_CAL_CY",1,1},
    {"PH_CAL_CX","PH_CAL_CYN",1,-1},{"PH_CAL_CXN","PH_CAL_CYN",-1,-1}}
for i,k in ipairs(corners) do
    local node=L.mover("PH_CAL_CORNER_"..i,C,k[1],k[2])
    L.line("PH_CAL_CORNER_M"..i,node,{{0,0,0,-k[4]*9},{0,0,-k[3]*9,0}},0.6,K.CAL_MARK,nil,nil,nil,0.3)
end
L.poly("PH_CAL_BOX",C,{{-31,48},{31,48},{31,-30},{-31,-30}},{0,0,0,190})
L.text("PH_CAL_TITLE",C,0,43,3.2,K.CAL_MARK,"CenterCenter","PHONE ALIGN",nil,nil,nil,nil,L.BOLD)
local items={"MOVE","SIZE","DEPTH","ROT","TILT"}
for i,label in ipairs(items) do
    local x=-24+(i-1)*12
    L.text("PH_CAL_ITEM_"..i,C,x,35.5,2.3,K.WHITE,"CenterCenter",label)
    local p2,c2=L.gate({{"PH_CAL_ITEM",i-.1,i+.1}})
    L.line("PH_CAL_ITEM_BOX_"..i,C,L.outline({{x-5.6,38},{x+5.6,38},{x+5.6,33},{x-5.6,33}}),0.4,K.CAL_MARK,p2,c2,nil,0.2)
end
local rows={{"X","X %.1f MM","PH_CAL_DX_MM",-28,26},{"Y","Y %.1f MM","PH_CAL_DY_MM",2,26},
    {"Z","Z %.1f MM","PH_CAL_DZ_MM",-28,19.5},{"S","SIZE %.0f %%","PH_CAL_SCALE_PC",2,19.5},
    {"R","ROT %.1f","PH_CAL_ROLL_DEG",-28,13},{"P","PITCH %.1f","PH_CAL_PITCH_DEG",2,13},
    {"W","YAW %.1f","PH_CAL_YAW_DEG",-28,6.5}}
for _,r in ipairs(rows) do L.ptext("PH_CAL_V_"..r[1],C,r[4],r[5],2.3,K.WHITE,"LeftCenter",r[2],r[3]) end
L.text("PH_CAL_RESTART",C,0,0,2.1,K.AMBER,"CenterCenter","SIZE: RESTART MISSION TO APPLY",nil,L.gate({{"PH_CAL_RESTART",.5,1.5}}))
L.text("PH_CAL_SAVED",C,0,-6.5,2.8,K.GREEN,"CenterCenter","SAVED",nil,L.gate({{"PH_CAL_SAVED",.5,1.5}}))
L.text("PH_CAL_UNSAVED",C,0,-6.5,2.8,K.AMBER,"CenterCenter","NOT SAVED",nil,L.gate({{"PH_CAL_SAVED",-.1,.1}}))
L.text("PH_CAL_HINT1",C,0,-14,2.0,K.CAL,"CenterCenter","OK: NEXT ITEM    ARROWS: ADJUST")
L.text("PH_CAL_HINT2",C,0,-19.5,2.0,K.CAL,"CenterCenter","TAP = 1 STEP   HOLD = REPEAT")
L.text("PH_CAL_HINT3",C,0,-25,2.0,K.CAL_MARK,"CenterCenter","HOLD OK: SAVE AND EXIT")
end
