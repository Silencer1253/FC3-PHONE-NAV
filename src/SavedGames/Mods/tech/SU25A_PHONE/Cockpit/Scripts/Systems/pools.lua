-- Device side of the element pools built by Indicator/map.lua: free lists,
-- parameter writes (only on change), and groups - everything one map tile
-- or one layer owns - that are released together. Positions and lengths are
-- metres in the map frame (element units), angles radians (counter-clockwise,
-- 0 = the piece points north/up).
return function(cfg,P,mmk)
local M={stats={}}
local defs,order={},{}
local function make(key,id,cls,count,kind,size)
    local d={key=key,id=id,cls=cls,count=count,kind=kind,size=size,free={},h={},active={},pos={},used=0,peak=0,fail=0}
    for i=count,1,-1 do d.free[#d.free+1]=i end
    defs[key]=d;order[#order+1]=d
    return d
end
local vp={}
for _,def in ipairs(cfg.pools) do
    if def.kind=="square" then
        for s,size in ipairs(def.sizes) do make(def.id..s,def.id,s,def.counts[s],"square",size*cfg.cell_mm) end
    elseif def.kind=="chord" then make(def.id,def.id,nil,def.count,"chord",def.length)
    else
        vp[def.id]={classes=def.classes,keys={}}
        for c,S in ipairs(def.classes) do make(def.id..c,def.id,c,def.counts[c],"vp",S);vp[def.id].keys[c]=def.id..c end
    end
end
make("TD","TD",nil,cfg.towns_max,"dot",2.5)
make("TL","TL",nil,cfg.town_labels,"label",30)
make("FL","FL",nil,cfg.fields_max,"field",12)
make("WP","WP",nil,cfg.wp_max,"dot",4)
M.defs=defs

local function handle(d,i,field)
    local hs=d.h[i]
    if not hs then hs={};d.h[i]=hs end
    local x=hs[field]
    if not x then x=P(cfg.pname(d.id,d.cls,i,field));hs[field]=x end
    return x
end
-- Allocate a slot of pool `key` for `group`; nil when the pool is empty.
local function alloc(group,key)
    local d=defs[key]
    local n=#d.free
    if n==0 then d.fail=d.fail+1;return nil end
    local i=d.free[n];d.free[n]=nil
    d.used=d.used+1;if d.used>d.peak then d.peak=d.used end
    d.active[i]=true
    group[#group+1]=key;group[#group+1]=i
    return d,i
end
local visible_now=nil   -- culling mode only: function(x,y,r) -> bool
local function show(d,i,x,y,r)
    d.pos[i]={x,y,r}
    handle(d,i,"ON"):set((visible_now==nil or visible_now(x,y,r)) and 1 or 0)
end
function M.square(group,size_index,x,y)
    local d,i=alloc(group,"WQ"..size_index)
    if not d then return false end
    handle(d,i,"X"):set(x);handle(d,i,"Y"):set(y)
    local half=d.size*mmk/2
    show(d,i,x+half,y+half,half*1.42)
    return true
end
function M.chord(group,id,x,y,a)
    local d,i=alloc(group,id)
    if not d then return false end
    handle(d,i,"X"):set(x);handle(d,i,"Y"):set(y);handle(d,i,"A"):set(a)
    local h=d.size*mmk/2
    show(d,i,x-math.sin(a)*h,y+math.cos(a)*h,h)
    return true
end
-- Any-length line from (x1,y1) to (x2,y2) with the classes of pool `id`:
-- class S draws S..2S, so a line needs at most two pieces of one class
-- (classes 3x apart), or more pieces of the largest class.
function M.line(group,id,x1,y1,x2,y2)
    local v=vp[id]
    local dx,dy=x2-x1,y2-y1
    local len=math.sqrt(dx*dx+dy*dy)
    if len<1e-9 then return true end
    local mm=len/mmk
    local c=1
    for k=#v.classes,1,-1 do if v.classes[k]<=mm then c=k;break end end
    local S=v.classes[c]
    local n=mm<S and 1 or math.ceil(mm/(2*S))
    local a=-math.atan2(dx,dy)
    local piece=math.max(len/n,S*mmk)
    local ok=true
    for j=0,n-1 do
        local d,i=alloc(group,v.keys[c])
        if not d then ok=false;break end
        local x,y=x1+dx*j/n,y1+dy*j/n
        handle(d,i,"X"):set(x);handle(d,i,"Y"):set(y);handle(d,i,"A"):set(a);handle(d,i,"L"):set(piece)
        show(d,i,x+dx/n/2,y+dy/n/2,piece/2)
    end
    return ok
end
-- Point symbols: towns, airfields (with name), waypoints (with number).
function M.point(group,key,x,y,text)
    local d,i=alloc(group,key)
    if not d then return false end
    handle(d,i,"X"):set(x);handle(d,i,"Y"):set(y)
    if key=="TL" or key=="FL" then handle(d,i,"S"):set(tostring(text or ""))
    elseif key=="WP" then handle(d,i,"N"):set(text or 0) end
    show(d,i,x,y,d.size*mmk/2)
    return true
end
function M.release(group)
    for k=1,#group,2 do
        local d,i=defs[group[k]],group[k+1]
        if d.active[i] then
            handle(d,i,"ON"):set(0)
            d.active[i]=nil;d.pos[i]=nil
            d.free[#d.free+1]=i;d.used=d.used-1
        end
    end
    for k=#group,1,-1 do group[k]=nil end
end
-- Culling (only when the stencil clip is off): hide every piece that is
-- not entirely inside the viewport. fn(x,y,r) works in map-frame metres.
function M.set_culling(fn) visible_now=fn end
function M.cull()
    if not visible_now then return end
    for _,d in ipairs(order) do
        for i,_ in pairs(d.active) do
            local p=d.pos[i]
            if p then handle(d,i,"ON"):set(visible_now(p[1],p[2],p[3]) and 1 or 0) end
        end
    end
end
-- Usage per pool family: used now, peak, refused allocations.
function M.summary(ids)
    local out={}
    for _,id in ipairs(ids) do
        local used,count,fail=0,0,0
        for _,d in ipairs(order) do if d.id==id then used=used+d.used;count=count+d.count;fail=fail+d.fail end end
        out[#out+1]=string.format("%s %d/%d%s",id,used,count,fail>0 and ("!"..fail) or "")
    end
    return table.concat(out," ")
end
function M.total_fail() local f=0;for _,d in ipairs(order) do f=f+d.fail end;return f end
return M
end
