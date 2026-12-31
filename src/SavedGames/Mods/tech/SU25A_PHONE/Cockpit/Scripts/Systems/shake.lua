-- Holder shake under G load. The phone hangs on its arm from the clamp ring
-- on the gun-camera tube; each axis (pitch, roll, yaw about the ring) is a
-- spring-damper (cfg.shake.hz, damping) pulled towards a sag that follows
-- the load: the load factor above 1 g tips the phone (pitch), the lateral
-- load swings it sideways (roll, yaw). A change of load kicks the arm (it
-- rings for a moment). High load, AoA, IAS or Mach add buffet in flight.
-- The indicator reads radians. For the EDM, encode the same sample in
-- [0.1,0.9] with 0.5 at rest, away from either end of a panel gauge.
return function(cfg,P,model)
local S=cfg.shake
local rad=math.pi/180
local M={level=0}
local AX={
    {key="pitch",max=S.max_pitch*rad},
    {key="roll",max=S.max_roll*rad},
    {key="yaw",max=S.max_yaw*rad},
}
local w=2*math.pi*S.hz
for _,a in ipairs(AX) do
    a.display=P("PH_SHK_"..a.key:upper())
    if model then a.panel=P("PH_MNT_"..a.key:upper()) end
end
local function publish(a,value,force)
    a.display:set(value,force)
    if a.panel then a.panel:set(0.5+cfg.mount.range*value/cfg.mount.span,force) end
end
local function rnd() return math.random()*2-1 end
local armed=nil
local function zero()
    armed=nil
    -- On a transition publish a complete neutral pose to both consumers,
    -- including axes that rounded to zero on the preceding tick.
    for _,a in ipairs(AX) do
        a.x,a.v,a.eq=0,0,nil
        publish(a,0,true)
    end
end
-- level from the option ("off", "low", "normal", "strong"; default normal)
function M.reset(name)
    M.level=2
    for i,n in ipairs(S.names) do if type(name)=="string" and n==name:upper() then M.level=i-1 end end
    zero()
end
function M.cycle()
    M.level=(M.level+1)%#S.levels
    if M.level==0 then zero() end
end
local function ramp(value,lo,hi)
    return math.max(0,math.min(1,(value-lo)/(hi-lo)))
end
-- IAS in m/s. Ground speed is never used to estimate buffet intensity.
function M.update(dt,own,on)
    local gain=S.levels[M.level+1] or 0
    if not on or gain<=0 or own.wow or own.stationary then
        -- Clear velocity and previous equilibrium even at a zero crossing.
        armed=nil
        if AX[1].eq~=nil then zero() end
        return
    end
    local pulse=false
    if S.sonic_kick then
        local mach=own.mach
        if not mach then armed=nil
        elseif armed==nil then armed=mach<1
        elseif mach<0.97 then armed=true
        elseif armed and mach>=1 then
            armed=false
            pulse=true
            AX[1].v=AX[1].v-S.sonic_kick*rad*gain*w
        end
    end
    local ny,nz,aoa=own.ny,own.nz,own.aoa
    local dn=ny-1
    local eq={pitch=S.sag_pitch*rad*dn*gain,roll=S.sag_roll*rad*nz*gain,yaw=S.sag_yaw*rad*nz*gain}
    local load=math.max(0,math.abs(dn)-S.buffet_from)
    local speed=math.max(ramp((own.ias or 0)*3.6,S.ias_from,S.ias_full),
                         ramp(own.mach or 0,S.mach_from,S.mach_full))
    local buffet=math.min(S.buffet_max,S.buffet_g*load+S.buffet_aoa*math.max(0,aoa-S.aoa_from)
                          +S.buffet_speed*speed)*rad*gain
    for i,a in ipairs(AX) do
        local e=eq[a.key]
        if a.eq then a.v=a.v+S.jerk*(e-a.eq)*w end     -- a change of load kicks the arm
        a.eq=e
        if buffet>0 then a.v=a.v+buffet*rnd()*w*(i==1 and 1 or 0.6) end
        local n=5
        local h=dt/n
        for _=1,n do
            a.v=a.v+(-w*w*(a.x-e)-2*S.damping*w*a.v)*h
            a.x=a.x+a.v*h
        end
        -- the arm's stop: the phone bounces back off it
        if a.x>a.max then a.x,a.v=a.max,-0.3*math.abs(a.v) elseif a.x<-a.max then a.x,a.v=-a.max,0.3*math.abs(a.v) end
        -- whole microradians: unchanged values are not written again
        publish(a,math.floor(a.x*1e6+.5)/1e6)
    end
    return pulse
end
return M
end
