-- Holder shake under G load. The phone hangs on its arm from the clamp ring
-- on the gun-camera tube; each axis (pitch, roll, yaw about the ring) is a
-- spring-damper (cfg.shake.hz, damping) pulled towards a sag that follows
-- the load: the load factor above 1 g tips the phone (pitch), the lateral
-- load swings it sideways (roll, yaw). A change of load kicks the arm (it
-- rings for a moment), and above buffet_from g or aoa_from degrees angle of
-- attack random kicks make it buzz. Output: PH_SHK_PITCH / ROLL / YAW in
-- radians for both the panel and the indicator. Integrated in substeps.
return function(cfg,P)
local S=cfg.shake
local rad=math.pi/180
local M={level=0}
local out={pitch=P("PH_SHK_PITCH"),roll=P("PH_SHK_ROLL"),yaw=P("PH_SHK_YAW")}
local AX={
    {key="pitch",max=S.max_pitch*rad},
    {key="roll",max=S.max_roll*rad},
    {key="yaw",max=S.max_yaw*rad},
}
local w=2*math.pi*S.hz
local function rnd() return math.random()*2-1 end
local function zero()
    for _,a in ipairs(AX) do a.x,a.v,a.eq=0,0,nil;out[a.key]:set(0) end
end
-- level from the option ("off", "low", "normal", "strong"; default strong)
function M.reset(name)
    M.level=3
    for i,n in ipairs(S.names) do if type(name)=="string" and n==name:upper() then M.level=i-1 end end
    zero()
end
-- dt: s; ny: load factor (g); nz: lateral load (g); aoa: degrees; on: shake allowed now.
function M.update(dt,ny,nz,aoa,on)
    local gain=S.levels[M.level+1] or 0
    if not on or gain<=0 then
        if AX[1].x~=0 or AX[2].x~=0 or AX[3].x~=0 then zero() end
        return
    end
    local dn=ny-1
    local eq={pitch=S.sag_pitch*rad*dn*gain,roll=S.sag_roll*rad*nz*gain,yaw=S.sag_yaw*rad*nz*gain}
    local load=math.max(0,math.abs(dn)-S.buffet_from)
    local buffet=math.min(S.buffet_max,S.buffet_g*load+S.buffet_aoa*math.max(0,aoa-S.aoa_from))*rad*gain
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
        out[a.key]:set(math.floor(a.x*1e6+.5)/1e6)
    end
end
return M
end
