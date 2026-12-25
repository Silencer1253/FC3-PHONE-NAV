-- The phone app's own navigation, independent of the aircraft systems (like
-- a GPS app). The active point is a route waypoint or a user point (marked,
-- picked on the map or typed in as coordinates). Any point can have an
-- inbound course (CRS): the app then shows the course line through the
-- point, the cross-track error with a deviation bar, and the arrow steers
-- to intercept the course. Route waypoints sequence automatically (capture
-- circle, past the leg, or - with a course - when the TO/FROM flag turns
-- from TO to FROM near the course line, as a GPS does: a course that puts
-- the aircraft on the FROM side right away never sequences the point);
-- user points stay active until another point is chosen or the route is
-- resumed.
-- Track and ground speed from the velocity. Bearings and courses are true,
-- or magnetic with bearings="magnetic" once the device has a checked
-- variation (M.var, M.mag). A course is kept in whole degrees as shown and
-- turned into a true direction with the variation of the moment.
return function(cfg,opt,P,W,mmk)
local M={active=nil,kind="rte",user={},resume=nil,rte_crs={},user_seq=0,var=0,mag=false,to_key=nil,to_seen=false}
local imperial=opt.units=="imperial"
local MAXU=cfg.user_points
local p={
    dir_on=P("PH_DIR_ON"),rel=P("PH_REL_ROT"),wp=P("PH_WP_S"),dist=P("PH_DIST_S"),ete=P("PH_ETE_S"),
    gs=P("PH_GS_N"),alt=P("PH_ALT_S"),l3=P("PH_L3_S"),eta=P("PH_ETA_S"),
    cdi_on=P("PH_CDI_ON"),cdi_x=P("PH_CDI_X"),cdi_from=P("PH_CDI_FROM"),cdi_s=P("PH_CDI_S"),
    usr_on=P("PH_USR_ON"),usr_s=P("PH_USR_S"),
}
local function hhmm(t) t=math.floor(t)%86400;return string.format("%02d:%02d",math.floor(t/3600),math.floor(t/60)%60) end
M.hhmm=hhmm
function M.dist_text(m)
    if imperial then
        local nm=m/1852
        if nm<10 then return string.format("%.1f NM",nm) end
        return string.format("%.0f NM",nm)
    end
    if m<1000 then return string.format("%.0f m",math.floor(m/10+.5)*10) end
    if m<100000 then return string.format("%.1f km",m/1000) end
    return string.format("%.0f km",m/1000)
end
local function xtk_text(m)
    local a=math.abs(m)
    local text
    if imperial then
        local nm=a/1852
        text=nm<1 and string.format("%.2f NM",nm) or string.format("%.1f NM",nm)
    elseif a<995 then text=string.format("%.0f m",math.floor(a/10+.5)*10)
    else text=string.format("%.1f km",a/1000) end
    if not text:find("[1-9]") then return text end      -- shows as zero: no side
    return text..(m>0 and " R" or " L")
end
local function ete_text(s)
    if s>=360000 then return "--:--" end
    s=math.floor(s+.5)
    if s<3600 then return string.format("%02d:%02d",math.floor(s/60),s%60) end
    return string.format("%dh%02d",math.floor(s/3600),math.floor(s/60)%60)
end
local function deg(a) return math.floor((math.deg(a)%360)+.5)%360 end
M.deg=deg
-- Whole degrees as shown (true or magnetic), the unit mark, and back to a true direction.
function M.show(a) return deg(a-M.var) end
function M.unit() return M.mag and "M" or "" end
function M.true_dir(v) return (math.rad(v)+M.var)%(2*math.pi) end

-- Active point as {x, z, name, tag, crs (true, radians), crs_v (degrees as shown), kind, i}.
local function point(kind,i)
    if not i then return nil end
    local v,out
    if kind=="rte" then
        local w=W.route[i]
        if not w then return nil end
        v=M.rte_crs[i]
        out={x=w.x,z=w.z,name=w.name,tag="WP "..(i-1),kind=kind,i=i}
    else
        local u=M.user[i]
        if not u then return nil end
        v=u.crs
        out={x=u.x,z=u.z,name=u.name,tag="U"..i,kind=kind,i=i}
    end
    if v then out.crs_v=v;out.crs=M.true_dir(v) end
    return out
end
M.point=point
function M.current() return point(M.kind,M.active) end
-- Course of the active point in whole degrees as shown (nil clears it).
function M.set_crs(v)
    if v then v=math.floor(v+.5)%360 end
    if M.kind=="rte" then if M.active then M.rte_crs[M.active]=v end
    elseif M.user[M.active] then M.user[M.active].crs=v end
end
function M.init()
    local n=#W.route
    M.kind="rte";M.active=(n>=2) and 2 or nil;M.resume=nil
    M.user={};M.user_seq=0;M.rte_crs={}
    for i,w in ipairs(W.route) do if w.crs then M.rte_crs[i]=w.crs end end
end
-- Next / previous point in the list of the active point.
function M.step(delta)
    if M.kind=="usr" then
        local list={}
        for i=1,MAXU do if M.user[i] then list[#list+1]=i end end
        if #list==0 then return end
        local at=1
        for k,i in ipairs(list) do if i==M.active then at=k end end
        M.active=list[(at-1+delta)%#list+1]
        return
    end
    local n=#W.route
    if n<2 then return end
    M.active=math.max(2,math.min(n,(M.active or 2)+delta))
end
-- New user point (the oldest one is replaced when all slots are used).
function M.add_user(x,z,name)
    M.user_seq=M.user_seq+1
    local slot=nil
    for i=1,MAXU do if not M.user[i] then slot=i;break end end
    if not slot then
        local oldest=nil
        for i=1,MAXU do
            if not (M.kind=="usr" and M.active==i) and (not oldest or M.user[i].seq<M.user[oldest].seq) then oldest=i end
        end
        slot=oldest
    end
    M.user[slot]={x=x,z=z,name=name,seq=M.user_seq}
    return slot
end
function M.go_user(i)
    if not M.user[i] then return end
    if M.kind=="rte" then M.resume=M.active end
    M.kind="usr";M.active=i
end
function M.go_route(i)
    if not W.route[i] then return end
    M.kind="rte";M.active=i;M.resume=nil
end
function M.resume_route()
    if M.kind~="usr" or #W.route<2 then return false end
    M.kind="rte"
    local n=#W.route
    M.active=M.resume or ((n>=2) and 2 or nil)
    if M.active and M.active>n then M.active=(n>=2) and n or nil end
    return true
end
-- Steering for a course: intercept with a look-ahead (gentle near the line,
-- at most 60 degrees). xtk > 0: right of the course.
local function course_state(own,w,c)
    local ux,uz=math.cos(c),math.sin(c)            -- course direction (x north, z east)
    local dx,dz=own.x-w.x,own.z-w.z
    local at=dx*ux+dz*uz                           -- < 0 before the point
    local xtk=-dx*uz+dz*ux
    local look=math.max(1500,own.gs*25)
    local cut=math.atan2(xtk,look)
    local lim=math.rad(60)
    if cut>lim then cut=lim elseif cut<-lim then cut=-lim end
    return at,xtk,c-cut
end
-- own = {x,z,alt,gs,trk}; now = seconds of the day.
function M.update(own,now)
    local route=W.route
    -- speed: a number for the speed disc ("%.0f" element; the unit is drawn by the page)
    if imperial then
        p.gs:set(math.floor(own.gs*1.943844+.5))
        p.alt:set(string.format("%.0f ft",own.alt*3.28084))
    else
        p.gs:set(math.floor(own.gs*3.6+.5))
        p.alt:set(string.format("%.0f m",own.alt))
    end
    local w=M.current()
    p.usr_on:set(M.kind=="usr" and w and 1 or 0)
    if not w then
        p.dir_on:set(0);p.wp:set("");p.dist:set("--");p.ete:set("--:--");p.eta:set("")
        p.l3:set("TRK "..string.format("%03d",M.show(own.trk))..M.unit())
        p.cdi_on:set(0)
        M.wp_dist,M.xtk=nil,nil
        return
    end
    local dx,dz=w.x-own.x,w.z-own.z
    local dist=math.sqrt(dx*dx+dz*dz)
    local at,xtk,steer
    if w.crs then
        at,xtk,steer=course_state(own,w,w.crs)
        -- TO seen for this point and this course (any change of either starts again)
        local key=w.kind..w.i..":"..w.crs_v
        if key~=M.to_key then M.to_key,M.to_seen=key,false end
        if at<0 then M.to_seen=true end
    end
    -- Route sequencing: capture circle, past the leg, or past the point along its course.
    if w.kind=="rte" and w.i<#route then
        local capture=math.max(1500,own.gs*6)
        local passed=false
        if w.crs then
            passed=M.to_seen and at>0 and math.abs(xtk)<math.max(3000,own.gs*30)
        elseif w.i>1 then
            local pw=route[w.i-1]
            local lx,lz=w.x-pw.x,w.z-pw.z
            local ll=lx*lx+lz*lz
            if ll>1 then
                local t=((own.x-pw.x)*lx+(own.z-pw.z)*lz)/ll
                passed=t>1 and dist<math.max(5000,own.gs*20)
            end
        end
        if dist<capture or passed then
            M.active=w.i+1
            return M.update(own,now)
        end
    end
    local brg=math.atan2(dz,dx)
    p.dir_on:set(1)
    p.rel:set(-((steer or brg)-own.trk))
    local label=w.tag..(w.name and (" "..w.name) or "")
    p.wp:set(label:sub(1,12))
    p.usr_s:set(w.kind=="usr" and ("DIRECT "..w.tag..((#route>=2) and "   HOLD OK: ROUTE" or "")) or "")
    p.dist:set(M.dist_text(dist))
    if w.crs then
        p.l3:set(string.format("CRS %03d%s  XTK %s",w.crs_v,M.unit(),xtk_text(xtk)))
        local full=imperial and ((dist>15000) and 1852 or 926) or ((dist>15000) and 2500 or 1000)
        local f=math.max(-1,math.min(1,-xtk/full))
        p.cdi_on:set(1)
        p.cdi_x:set(f*cfg.cdi.half*mmk)
        p.cdi_from:set(at>0 and 1 or 0)
        p.cdi_s:set(imperial and ((full>1000) and "1 NM" or "0.5 NM") or ((full>1000) and "2.5 km" or "1 km"))
    else
        p.l3:set(string.format("TRK %03d%s  BRG %03d%s",M.show(own.trk),M.unit(),M.show(brg),M.unit()))
        p.cdi_on:set(0)
    end
    if own.gs>15 then
        local ete=dist/own.gs
        p.ete:set(ete_text(ete))
        p.eta:set("ETA "..hhmm(now+ete))
    else
        p.ete:set("--:--");p.eta:set("ETA --:--")
    end
    M.wp_dist,M.xtk,M.brg=dist,xtk,brg
end
return M
end
