-- Light on the phone glass, worked out from the sun each update instead of a
-- baked reflection texture (cfg.glass_fx; drawn by Indicator/body3d.lua).
--   PH_GL_VEIL   even reflection of the bright sky (day > dusk > night)
--   PH_GL_SCR    fine scratches scattering direct sunlight on the glass
--   PH_GL_GLARE  the sun's own reflection, at PH_GL_X / PH_GL_Y (element m)
-- Sun: the same simple sun as the ambient light of the case (equinox, solar
-- noon 12:30 local time; cockpit scripts do not get the mission date), turned
-- into the cockpit with heading, pitch and roll. The glass is lit when the
-- sun is in front of it, above the cockpit sill and not behind the pilot
-- (cones round the head and the chest as seen from the phone). The sun's
-- reflection sits where the mirror direction from the default eye meets it;
-- its strength follows the Fresnel reflectance of glass (Schlick, n = 1.5).
return function(cfg,P,geo,mmk,native)
local FX=cfg.glass_fx
local M={}
local p={veil=P("PH_GL_VEIL"),scr=P("PH_GL_SCR"),glare=P("PH_GL_GLARE"),x=P("PH_GL_X"),y=P("PH_GL_Y")}
local GW,GH=cfg.phone.glass.w/2,cfg.phone.glass.h/2
local function dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function unit(a)
    local l=math.sqrt(dot(a,a))
    if l<1e-9 then return {0,0,0} end
    return {a[1]/l,a[2]/l,a[3]/l}
end
local function smooth(a,b,x)
    local t=math.max(0,math.min(1,(x-a)/(b-a)))
    return t*t*(3-2*t)
end
local function step(v,n) return math.max(0,math.min(n-1,math.floor(v*(n-1)+0.5))) end
M.state={elev=0,lit=0,glare=0,x=0,y=0,sn=0}

-- Sun direction east-north-up from the time of day (s) and latitude (rad).
function M.sun(now,lat)
    local H=math.rad(((now/3600)%24-12.5)*15)
    return {-math.sin(H),-math.sin(lat)*math.cos(H),math.cos(lat)*math.cos(H)}
end

-- Sun in the cockpit frame (x right, y up, z forward) for a true heading
-- (rad, clockwise from north), pitch (rad, nose up +) and roll (rad, right
-- wing down +).
function M.to_cockpit(s,hdg,pitch,roll)
    local sh,ch=math.sin(hdg),math.cos(hdg)
    local sp,cp=math.sin(pitch),math.cos(pitch)
    local sr,cr=math.sin(roll),math.cos(roll)
    local f={sh*cp,ch*cp,sp}
    local r0={ch,-sh,0}
    local u0={-sh*sp,-ch*sp,cp}
    local r={r0[1]*cr-u0[1]*sr,r0[2]*cr-u0[2]*sr,r0[3]*cr-u0[3]*sr}
    local u={u0[1]*cr+r0[1]*sr,u0[2]*cr+r0[2]*sr,u0[3]*cr+r0[3]*sr}
    return {dot(s,r),dot(s,u),dot(s,f)}
end

local function off()
    p.veil:set(0);p.scr:set(0);p.glare:set(0)
    M.state.lit,M.state.glare=0,0
end

-- now: s of the day; lat: rad; hdg/pitch/roll: rad; cal_pitch: deg (CAL
-- offset, top away +); on: phone shown with its screen.
function M.update(now,lat,hdg,pitch,roll,cal_pitch,on)
    if not on then off();return end
    local s=M.sun(now,lat)
    local elev=math.deg(math.asin(math.max(-1,math.min(1,s[3]))))
    local c=M.to_cockpit(s,hdg,pitch,(FX.roll_sign or 1)*roll)
    -- phone axes in the cockpit: x right, y up the screen, n out of the glass
    local a=math.rad(geo.pitch+(cal_pitch or 0))
    local px,py,pn={1,0,0},{0,math.cos(a),math.sin(a)},{0,math.sin(a),-math.cos(a)}
    if cfg.pose and geo.yaw and geo.yaw~=0 then
        local angle=math.rad(geo.yaw)
        local co,si=math.cos(angle),math.sin(angle)
        for _,axis in ipairs({px,py,pn}) do
            axis[1],axis[3]=axis[1]*co+axis[3]*si,axis[3]*co-axis[1]*si
        end
    end
    local S={dot(c,px),dot(c,py),dot(c,pn)}
    -- default eye from the glass centre (m), in the phone frame
    local d={FX.eye[1]-geo.x,FX.eye[2]-geo.y,FX.eye[3]-geo.z}
    local E={dot(d,px),dot(d,py),dot(d,pn)}
    -- daylight, sky brightness
    local day=smooth(-2,6,elev)
    local sky=smooth(-6,12,elev)
    -- direct sun on the glass: in front of it, above the sill, not behind the pilot
    local open=smooth(-0.22,-0.06,c[2])
    local shade=0
    local Sd=unit(S)
    for _,cone in ipairs(FX.shade) do
        local dc={d[1],d[2]-cone[1],d[3]}
        local q=unit({dot(dc,px),dot(dc,py),dot(dc,pn)})
        local ang=math.deg(math.acos(math.max(-1,math.min(1,dot(Sd,q)))))
        shade=math.max(shade,1-smooth(cone[2]-4,cone[2]+4,ang))
    end
    local sun=day*open*(1-shade)
    local sn=math.max(0,S[3])
    local lit=sun*sn
    -- The EDM supplies all reflections. Only vary the visibility of the
    -- single surface mask here, including while the display is asleep.
    if native then
        p.scr:set(step(math.max(lit^0.7,0.12*sky),#cfg.stack.dirt_alpha))
        M.state.elev,M.state.lit=elev,lit
        return
    end
    -- what the glass mirrors towards the eye (centre of the glass): with the
    -- phone facing the pilot that is the pilot (dark), tilted up the canopy sky
    local m={-E[1],-E[2],E[3]}
    local mc_up=unit(m)
    mc_up=mc_up[1]*px[2]+mc_up[2]*py[2]+mc_up[3]*pn[2]
    local veil=sky*(0.25+0.75*smooth(-0.05,0.45,mc_up))
    p.veil:set(step(veil,#FX.veil))
    M.state.mirror_up=mc_up
    p.scr:set(step(math.max(lit^0.7,0.12*sky),#FX.scratch))
    -- the sun's reflection: where the mirror direction from the eye is the sun
    local g=0
    local gx,gy=0,0
    if sn>0.03 and sun>0 then
        gx=E[1]*1000+E[3]*1000*S[1]/S[3]
        gy=E[2]*1000+E[3]*1000*S[2]/S[3]
        local R=FX.glare_r
        if math.abs(gx)<GW+R*0.6 and math.abs(gy)<GH+R*0.6 then
            local F=0.04+0.96*(1-sn)^5
            g=sun*math.min(1,0.6+0.4*(F-0.04)/0.2)
        end
    end
    p.glare:set(step(g,#FX.glare))
    if g>0 then p.x:set(gx*mmk);p.y:set(gy*mmk) end
    M.state.elev,M.state.lit,M.state.glare,M.state.x,M.state.y,M.state.sn=elev,lit,g,gx,gy,S[3]
end
return M
end
