-- 3D phone and holder. Every part is a stack of slices parallel to the
-- screen (z offsets only, no rotations), drawn from the back to the front.
-- For any eye in front of the phone a slice farther back can never cover a
-- nearer one, so this painter's order is exact: the case keeps its
-- thickness, the lip stands in front of the glass and the holder sticks out
-- when the head moves (TrackIR, VR). Slices are textured (TGA, planar
-- mapped, lit from above) or flat (phone_user.lua textures=false); each one
-- exists once per ambient light level (device parameter PH_LIGHT: 0 day,
-- 1 dusk, 2 night) because indicator elements are not lit by the cockpit.
-- The arm and the clamp ring on the tube at the right of the ASP-17 sight
-- head fit the default pose only; the device hides them (PH_MOUNT_OFF = 1)
-- while the phone is moved away from it with the CAL page.
-- With the 3D model (opt.model, Shapes/SU25A_PHONE_MODEL.edm shown by the
-- MainPanel) the model supplies the backing, holder, case and reflective lens.
-- The page supplies the display surround and the outer surface marks.
--   back(): slices behind the glass (z > 0) and the black glass itself
--   glass(): reflections over the screen (after the screen content)
--   front(): lip rings and jaw lips in front of the glass (z < 0)
return function(L,cfg,opt)
local B={}
local K=cfg.colors
local G=cfg.phone
local PH="PH_PHONE"
local C=G.case
local textured=opt.textures~=false
local slices={}
local function add(part,z,shape,shade,mount)
    slices[#slices+1]={part=part,z=z,shape=shape,shade=shade,mount=mount,n=#slices+1}
end
local function rr(w,h,r,seg) return L.rrect_pts(0,0,w,h,math.max(r,0.6),seg or 7) end
local function rr_at(cx,cy,w,h,r,seg) return L.rrect_pts(cx,cy,w,h,math.max(math.min(r,w/2,h/2),0.3),seg or 3) end
local function len(v) return math.sqrt(v[1]*v[1]+v[2]*v[2]+v[3]*v[3]) end
local function sub(a,b) return {a[1]-b[1],a[2]-b[2],a[3]-b[3]} end
local function mul(a,s) return {a[1]*s,a[2]*s,a[3]*s} end
local function plus(a,b) return {a[1]+b[1],a[2]+b[2],a[3]+b[3]} end
local function dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end

-- Case: back face, rounded back edge, straight wall; lip rings in front of
-- the glass around the opening.
for _,s in ipairs(G.body) do
    add("CASE",s[1],{pts=rr(C.w-2*s[2],C.h-2*s[2],C.r-s[2])},s[3])
end
local opening=rr(G.lip.w,G.lip.h,G.lip.r)
for _,s in ipairs(G.rim) do
    add("RIM",s[1],{outer=rr(C.w-2*s[2],C.h-2*s[2],C.r-s[2]),inner=opening},s[3])
end

-- Drawn fallback has a case only on Flankers.
if not cfg.pose then
-- Holder: spine behind the phone joining the two jaws.
local J,SP=G.jaw,G.spine
local reach=C.h/2+J.h-1.5
do
    local n=4
    for k=0,n do
        local z=SP.z1-(SP.z1-SP.z0)*k/n
        add("SPINE",z,{pts=rr_at(0,0,SP.w,2*reach,4,3)},0.50+0.06*k/n)
    end
end
-- Jaws over the top and bottom edges: body beside the case edge, wider
-- behind the case where they meet the spine, a lip hooking over the front.
for _,side in ipairs({1,-1}) do
    local name=side>0 and "JAWT" or "JAWB"
    local edge=C.h/2
    -- a < b: distances from the centre line (mirrored for the bottom jaw)
    local function band(a,b,inset)
        local lo,hi=a,b
        if side<0 then lo,hi=-b,-a end
        return rr_at(0,(lo+hi)/2,J.w-2*inset,(hi-lo)-2*inset,2.2-inset,3)
    end
    for k,z in ipairs({13.2,12.3,11.4,10.5,9.7}) do
        add(name,z,{pts=band(edge-6,edge+J.h,k==1 and 0.6 or 0)},0.54+0.03*k)
    end
    for k,z in ipairs({8.8,7.9,7.0,6.1,5.2,4.3,3.4,2.5,1.6,0.7}) do
        add(name,z,{pts=band(edge+0.15,edge+J.h,0)},0.70+0.012*k)
    end
    for _,z in ipairs({-0.3,-1.2}) do add(name,z,{pts=band(edge+0.15,edge+J.h,0)},0.84) end
    add(name,-1.75,{pts=band(edge-J.lip,edge+J.h,0)},0.86)
    add(name,-2.25,{pts=band(edge-J.lip,edge+J.h,0.15)},0.90)
    add(name,-2.6,{pts=band(edge-J.lip,edge+J.h,0.45)},0.95)
    add(name,J.front,{pts=band(edge-J.lip,edge+J.h,1.0)},1.0)
end

-- Ball joint on the top jaw (front half; the back half is never seen).
local BA=G.ball
do
    local n=8
    for k=0,n do
        local t=k/n*0.96
        local dz=BA.r*t
        local r=math.sqrt(math.max(BA.r*BA.r-dz*dz,0.04))
        add("BALL",BA.z-dz,{pts=L.circle_pts(BA.x,BA.y,r,18)},0.62+0.36*t)
    end
end

-- Clamp ring on the tube (front half) and the arm from the ball joint.
local T=G.tube
local D=T.dir
do
    local dn=len(D);D={D[1]/dn,D[2]/dn,D[3]/dn}
end
local tc={T.x,T.y,T.z}
local R=G.ring
local function axis_y(x) return T.y+(x-T.x)*D[2]/D[1] end
local x0,x1=T.x-R.w/2,T.x+R.w/2
local function strip(ylo,yhi)
    return {{x0,axis_y(x0)+ylo},{x1,axis_y(x1)+ylo},{x1,axis_y(x1)+yhi},{x0,axis_y(x0)+yhi}}
end
do
    local n=17
    for k=0,n do
        local dz=R.r_out*(n-k)/n*0.985      -- k=0 at the front, n through the tube axis
        local z=T.z-dz
        local ho=math.sqrt(R.r_out*R.r_out-dz*dz)
        if dz<R.r_in then
            local hi=math.sqrt(R.r_in*R.r_in-dz*dz)
            add("RINGT",z,{pts=strip(hi,ho)},0.80+0.10*dz/R.r_in,true)
            add("RINGB",z,{pts=strip(-ho,-hi)},0.46+0.12*dz/R.r_in,true)
        else
            add("RINGF",z,{pts=strip(-ho,ho)},0.86+0.12*(dz-R.r_in)/(R.r_out-R.r_in),true)
        end
    end
end
-- Attachment point on the ring towards the ball joint, a boss there and the arm.
local ballc={BA.x,BA.y,BA.z}
local v=sub(ballc,tc)
local vp=sub(v,mul(D,dot(v,D)))
local u=mul(vp,1/len(vp))
local attach=plus(plus(tc,mul(u,R.r_out-0.5)),mul(D,-(R.w/2-3.5)))
local function rod(part,a,b,r,step,shade,mount,highlight)
    local d=sub(b,a)
    if math.abs(d[3])<1e-3 then return end
    local cos_t=math.abs(d[3])/len(d)
    local ang=math.atan2(d[2],d[1])
    local along=r/math.max(cos_t,0.35)
    -- highlight towards the light (up and a little to the left)
    local px,py=-math.sin(ang),math.cos(ang)
    if px*-0.3+py*1.0<0 then px,py=-px,-py end
    local n=math.max(2,math.floor(math.abs(d[3])/step+0.5))
    for k=0,n do
        local t=k/n
        local c=plus(a,mul(d,t))
        add(part,c[3],{pts=L.ellipse_pts(c[1],c[2],along,r,ang,16)},shade,mount)
        if highlight then
            -- lit side: a narrow ellipse near the rim; where the next slice
            -- does not cover it, the pieces line up into a highlight
            add(part.."H",c[3]-0.01,{pts=L.ellipse_pts(c[1]+px*r*0.52,c[2]+py*r*0.52,along*0.95,r*0.30,ang,12)},shade+0.28,mount)
        end
    end
end
rod("BOSS",plus(attach,mul(u,-2.0)),plus(attach,mul(u,3.5)),5.2,0.9,0.74,true,false)
rod("ARM",ballc,plus(attach,mul(u,1.0)),G.arm.r,G.arm.step,0.64,true,true)

end
table.sort(slices,function(a,b) if a.z~=b.z then return a.z>b.z end return a.n<b.n end)

local base=K.CASE
local function emit(s)
    for lvl,m in ipairs(G.light) do
        local gates={{"PH_LIGHT",lvl-1.5,lvl-0.5}}
        if s.mount then gates[#gates+1]={"PH_MOUNT_OFF",-.5,.5} end
        local params,controllers=L.gate(gates)
        local name="PH_3D_"..s.part.."_"..s.n.."_"..lvl
        local verts,ix
        if s.shape.pts then verts,ix=L.fan(s.shape.pts) else verts,ix=L.band(s.shape.outer,s.shape.inner) end
        local f=s.shade*m
        if textured then
            local c=math.floor(math.min(255,255*f)+0.5)
            L.tmesh(name,PH,verts,ix,s.z,G.texture_shell,G.shell_map,{c,c,c,255},params,controllers)
        else
            local col={math.floor(base[1]*f+0.5),math.floor(base[2]*f+0.5),math.floor(base[3]*f+0.5),255}
            L.zmesh(name,PH,verts,ix,s.z,col,params,controllers)
        end
    end
end
local model=opt.model==true
B.count=model and 0 or #slices
function B.back()
    if not model then for _,s in ipairs(slices) do if s.z>0 then emit(s) end end end
    -- front glass: black border around the display
    local outline=rr(G.glass.w,G.glass.h,G.glass.r)
    if model then
        local v,ix=L.band(outline,rr(cfg.screen.w,cfg.screen.h,cfg.screen.r))
        L.mesh("PH_BEZEL",PH,v,ix,K.BEZEL)
    else
        L.poly("PH_BEZEL",PH,outline,K.BEZEL)
    end
end
-- Light on the glass (cfg.glass_fx, levels set by Systems/glass.lua): an even
-- sky reflection, scratches that catch direct sun, the sun's reflection.
function B.glass()
    local FX=cfg.glass_fx
    if model then
        if not textured then return end
        -- Same outline and UV scale as the EDM lens. No baked highlights.
        -- Attach to the moving frame so screen power and dimming only
        -- affect the display, while hiding the phone hides the marks too.
        local v,ix=L.fan(rr(72,157,8.5,8))
        for i,alpha in ipairs(cfg.stack.dirt_alpha) do
            local p,c=L.gate({{"PH_VIS",.5,1.5},{"PH_GL_SCR",i-1.5,i-.5}})
            L.tmesh("PH_DIRT_"..i,"PH_SHK_BACK",v,ix,cfg.stack.dirt_z,
                FX.texture_scratch,G.glass_map,{242,241,236,alpha},p,c)
        end
        return
    end
    local pts=rr(G.glass.w,G.glass.h,G.glass.r)
    local verts,ix=L.fan(pts)
    for lvl=2,#FX.veil do
        local params,controllers=L.gate({{"PH_GL_VEIL",lvl-1.5,lvl-0.5}})
        L.mesh("PH_GL_VEIL_"..lvl,PH,verts,ix,{236,242,250,FX.veil[lvl]},params,controllers)
    end
    if textured then
        for lvl=2,#FX.scratch do
            local params,controllers=L.gate({{"PH_GL_SCR",lvl-1.5,lvl-0.5}})
            L.tmesh("PH_GL_SCR_"..lvl,PH,verts,ix,0,FX.texture_scratch,G.glass_map,{255,255,255,FX.scratch[lvl]},params,controllers)
        end
    end
    -- the sun's reflection moves over the glass: kept inside it by a second
    -- stencil level (without the stencil it is not drawn)
    if not L.clip then return end
    L.stencil("PH_GL_MASK",PH,verts,ix,1)
    local spot=L.mover("PH_GL_POS",PH,"PH_GL_X","PH_GL_Y")
    local R=FX.glare_r
    local sq={{-R,R},{R,R},{R,-R},{-R,-R}}
    local sv,si=L.fan(sq)
    for lvl=2,#FX.glare do
        local params,controllers=L.gate({{"PH_GL_GLARE",lvl-1.5,lvl-0.5}})
        if textured then
            L.tmesh("PH_GL_GLARE_"..lvl,spot,sv,si,0,FX.texture_glare,{-R,R,2*R,2*R},{255,250,240,FX.glare[lvl]},params,controllers,1)
        else
            -- flat colours: a small bright disc in a wider soft one
            local a=FX.glare[lvl]
            L.poly("PH_GL_HALO_"..lvl,spot,L.circle_pts(0,0,9,24),{255,250,240,math.floor(a*0.12)},params,controllers,"clip2")
            L.poly("PH_GL_CORE_"..lvl,spot,L.circle_pts(0,0,2.2,16),{255,252,246,a},params,controllers,"clip2")
        end
    end
end
function B.front()
    if model then return end
    for _,s in ipairs(slices) do if s.z<=0 then emit(s) end end
end
return B
end
