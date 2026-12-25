-- Map content around the ownship. Tiles (half a viewport square, 32 x 32
-- cells) are sampled from the terrain module and turned into water squares
-- (quadtree of the water cells), shore and contour lines (marching squares,
-- resampled into fixed-length chords), town dots and declutterd town names.
-- Layers over the whole area - grid, airfields, route - are rebuilt on a
-- zoom change or after the ownship has moved far. All positions are in the
-- map frame: X east, Y north, element metres from the zoom's origin O.
-- Work is sliced: M.work(budget) stops after `budget` seconds of Lua time.
return function(cfg,opt,pools,W,log_info,mmk,clock)
local M={contours=opt.contours,stats={tiles_built=0,tile_ms=0,samples=0,sample_ms=0,failed=0}}
local N=cfg.cells
local NP=N+1
local zi,Z,k,e,T,d,Ox,Oz
local tiles,ntiles={},0
local label_owner={}
local layers={grid={},fields={},route={},dirty=true,ax=nil,az=nil}
local warned={}
local function warn(key,msg) if not warned[key] then warned[key]=true;log_info(msg) end end
local SC=nil
for _,p in ipairs(cfg.pools) do if p.id=="CT" then SC=p.length end end
local caps,SH=nil,nil
caps={}
for _,p in ipairs(cfg.pools) do
    if p.id=="SH" then SH=p.length;caps.SH=math.floor(p.count/5) end
    if p.id=="CT" or p.id=="CI" then caps[p.id]=math.floor(p.count/9) end
end

function M.zoom() return zi,Z,k,e end
function M.origin() return Ox,Oz end
-- Map-frame position of a world point.
local function X(z) return (z-Oz)*e end
local function Y(x) return (x-Ox)*e end
M.X,M.Y=X,Y

local function release_tile(t)
    pools.release(t.group)
    for key,owner in pairs(label_owner) do if owner==t.key then label_owner[key]=nil end end
end
function M.clear()
    for key,t in pairs(tiles) do release_tile(t);tiles[key]=nil end
    ntiles=0
    pools.release(layers.grid);pools.release(layers.fields);pools.release(layers.route)
    label_owner={}
    layers.dirty=true
end
-- New zoom (index 1..#zooms): everything is rebuilt around the ownship.
function M.set_zoom(index,own_x,own_z)
    M.clear()
    zi=index;Z=cfg.zooms[zi]
    k=cfg.view.h/(Z*1000)        -- screen mm per world metre
    e=k*mmk                      -- element metres per world metre
    T=Z*1000/2                   -- tile size, metres
    d=T/N                        -- sample spacing
    Ox,Oz=own_x,own_z
end

-- Visible radius around the ownship (world metres) for the anchor in use.
local function radius(north_up,tilted)
    local ay=north_up and cfg.anchor_north or cfg.anchor_track
    local dy=math.max(cfg.view.y1-ay,ay-cfg.view.y0)
    if tilted then dy=cfg.view.h/(2*cfg.foreshorten)+10 end
    local dx=math.max(-cfg.view.x0,cfg.view.x1)+(tilted and 8 or 0)
    return (math.sqrt(dx*dx+dy*dy)+6)/k
end
M.radius=radius

-- Keep the tile set: create what the circle needs, drop what is far.
function M.update_set(own_x,own_z,north_up,tilted,track)
    -- Centre the cache on the visible ground, not on the low aircraft icon.
    local R=radius(north_up,tilted)
    if tilted and not north_up then
        local ahead=(cfg.view.cy-cfg.anchor_tilt+10)/(k*cfg.foreshorten)
        own_x,own_z=own_x+ahead*math.cos(track),own_z+ahead*math.sin(track)
    end
    if R~=M.R then layers.dirty=true end
    local i0,i1=math.floor((own_x-R)/T),math.floor((own_x+R)/T)
    local j0,j1=math.floor((own_z-R)/T),math.floor((own_z+R)/T)
    -- A tile intersects the visible strip only if its centre projects
    -- within the half width plus the projected half diagonal.
    local c,s=math.cos(track or 0),math.sin(track or 0)
    local span=(math.abs(c)+math.abs(s))*T/2
    local function in_strip(x,z,margin)
        if not tilted then return true end
        local u,v=x-own_x,z-own_z
        return math.abs(v*c-u*s)<=42/k+span+margin
           and math.abs(u*c+v*s)<=(cfg.view.h/(2*cfg.foreshorten)+16)/k+span+margin
    end
    local need={}
    for i=i0,i1 do
        for j=j0,j1 do
            local x0,z0=i*T,j*T
            local cx=math.max(x0,math.min(own_x,x0+T))
            local cz=math.max(z0,math.min(own_z,z0+T))
            if (cx-own_x)^2+(cz-own_z)^2<=R*R and in_strip(x0+T/2,z0+T/2,0) then
                local key=i..":"..j
                need[key]=true
                if not tiles[key] then
                    tiles[key]={key=key,i=i,j=j,x0=x0,z0=z0,state=W.T and 0 or 2,row=0,H={},Wt={},group={}}
                    ntiles=ntiles+1
                end
            end
        end
    end
    local R2=(R+T*0.75)^2
    for key,t in pairs(tiles) do
        if not need[key] then
            local cx=t.x0+T/2-own_x
            local cz=t.z0+T/2-own_z
            if cx*cx+cz*cz>R2+T*T/2 or not in_strip(t.x0+T/2,t.z0+T/2,T*.12) then release_tile(t);tiles[key]=nil;ntiles=ntiles-1 end
        end
    end
    -- Share line slots across resident tiles. Reuse freed slots after pans.
    for _,id in ipairs({"CI","CT"}) do
        caps[id]=math.floor(pools.defs[id].count/math.max(9,ntiles))
    end
    -- Layers follow the ownship in big steps.
    if layers.ax and ((own_x-layers.ax)^2+(own_z-layers.az)^2)>(0.3*R)^2 then layers.dirty=true end
    M.own_x,M.own_z,M.R=own_x,own_z,R
end

------------------------------------------------------------------ sampling
local function sample(t,budget,c0)
    local Tm=W.T
    local GetHeight,GetSurface,classify=Tm.GetHeight,Tm.GetSurfaceType,W.classify
    local H,Wt=t.H,t.Wt
    local s0=clock()
    local q=t.row
    local total=NP*NP
    local n=0
    while q<total do
        local i,j=math.floor(q/NP),q%NP
        local x,z=t.x0+i*d,t.z0+j*d
        H[q+1]=GetHeight(x,z) or 0
        Wt[q+1]=classify(GetSurface(x,z))
        q=q+1;n=n+1
        if n%8==0 and clock()-c0>=budget then break end
    end
    M.stats.samples=M.stats.samples+n
    M.stats.sample_ms=M.stats.sample_ms+(clock()-s0)*1000
    t.row=q
    if q>=total then t.state=1 end
end

------------------------------------------------------------------ geometry
-- Marching squares on values f (flat NP x NP, row i = north) at level L.
-- Returns segments as edge-key pairs and an edge -> point table.
local SEG={[1]={3,0},[2]={0,1},[3]={3,1},[4]={1,2},[6]={0,2},[7]={3,2},[8]={3,2},[9]={0,2},
    [11]={1,2},[12]={3,1},[13]={0,1},[14]={3,0}}
local function march(t,f,L,segs,pts)
    local x0,z0=t.x0,t.z0
    local function edge(kind,i,j,fa,fb)
        -- kind 0 = edge along z from (i,j); 1 = edge along x from (i,j)
        local key=kind*NP*NP+i*NP+j
        if not pts[key] then
            local s=(L-fa)/(fb-fa)
            if kind==0 then pts[key]={X(z0+(j+s)*d),Y(x0+i*d)}
            else pts[key]={X(z0+j*d),Y(x0+(i+s)*d)} end
        end
        return key
    end
    -- cell edges: 0 bottom (p00-p01), 1 right (p01-p11), 2 top (p10-p11), 3 left (p00-p10)
    local function E(n,i,j,a,b,c,dd)
        if n==0 then return edge(0,i,j,a,b)
        elseif n==1 then return edge(1,i,j+1,b,c)
        elseif n==2 then return edge(0,i+1,j,dd,c)
        else return edge(1,i,j,a,dd) end
    end
    for i=0,N-1 do
        local r0,r1=i*NP,(i+1)*NP
        for j=0,N-1 do
            local a,b,c,dd=f[r0+j+1],f[r0+j+2],f[r1+j+2],f[r1+j+1]   -- p00 p01 p11 p10
            local idx=(a>=L and 1 or 0)+(b>=L and 2 or 0)+(c>=L and 4 or 0)+(dd>=L and 8 or 0)
            if idx~=0 and idx~=15 then
                if idx==5 or idx==10 then
                    local centre=(a+b+c+dd)/4>=L
                    if (idx==5)==centre then
                        segs[#segs+1]=E(0,i,j,a,b,c,dd);segs[#segs+1]=E(1,i,j,a,b,c,dd)
                        segs[#segs+1]=E(3,i,j,a,b,c,dd);segs[#segs+1]=E(2,i,j,a,b,c,dd)
                    else
                        segs[#segs+1]=E(3,i,j,a,b,c,dd);segs[#segs+1]=E(0,i,j,a,b,c,dd)
                        segs[#segs+1]=E(1,i,j,a,b,c,dd);segs[#segs+1]=E(2,i,j,a,b,c,dd)
                    end
                else
                    local q=SEG[idx]
                    segs[#segs+1]=E(q[1],i,j,a,b,c,dd);segs[#segs+1]=E(q[2],i,j,a,b,c,dd)
                end
            end
        end
    end
end
-- Link segments (edge-key pairs) into polylines of points.
local function link(segs,pts)
    local by={}
    local n=#segs/2
    for s=1,n do
        for q=0,1 do
            local key=segs[2*s-1+q]
            local l=by[key];if not l then l={};by[key]=l end
            l[#l+1]=s
        end
    end
    local used={}
    local lines={}
    local function other(s,key) local a,b=segs[2*s-1],segs[2*s];if a==key then return b end;return a end
    local function walk(s,start)
        local line={}
        local p=pts[start];line[1]=p[1];line[2]=p[2]
        local key=start
        while s and not used[s] do
            used[s]=true
            key=other(s,key)
            p=pts[key];line[#line+1]=p[1];line[#line+1]=p[2]
            local nxt=nil
            for _,c in ipairs(by[key]) do if not used[c] then nxt=c;break end end
            s=nxt
        end
        return line
    end
    -- open lines first (start at an end with one segment), then loops
    for s=1,n do
        if not used[s] then
            for q=0,1 do
                local key=segs[2*s-1+q]
                if #by[key]==1 and not used[s] then lines[#lines+1]=walk(s,key) end
            end
        end
    end
    for s=1,n do if not used[s] then lines[#lines+1]=walk(s,segs[2*s-1]) end end
    return lines
end
-- Fixed-length chords along a polyline (flat x,y list). Returns false when the pool ran out.
local function chords(group,id,line,S,cap)
    local count=0
    local n=#line/2
    if n<2 or not (S>0) then return true,0 end
    local qx,qy=line[1],line[2]
    local samples={qx,qy}
    local acc=0
    local ax,ay=qx,qy
    -- Guard (1.1.1): a non-finite or huge segment must not loop for ever;
    -- samples past the cap are never used.
    local smax=2*cap+4
    for v=2,n do
        local bx,by=line[2*v-1],line[2*v]
        local dx,dy=bx-ax,by-ay
        local seg=math.sqrt(dx*dx+dy*dy)
        if not (seg<1e6) then seg=0 end
        local pos=0
        while seg>0 and acc+(seg-pos)>=S and #samples<smax do
            pos=pos+(S-acc)
            local s=pos/seg
            samples[#samples+1]=ax+dx*s;samples[#samples+1]=ay+dy*s
            acc=0
        end
        acc=acc+(seg-pos)
        ax,ay=bx,by
    end
    local m=#samples/2
    for q=1,m-1 do
        if count>=cap then return true,count end
        local x1,y1,x2,y2=samples[2*q-1],samples[2*q],samples[2*q+1],samples[2*q+2]
        if not pools.chord(group,id,x1,y1,-math.atan2(x2-x1,y2-y1)) then return false,count end
        count=count+1
    end
    if acc>0.3*S and count<cap then
        local ex,ey=line[2*n-1],line[2*n]
        local lx,ly=samples[2*m-1],samples[2*m]
        local dx,dy=ex-lx,ey-ly
        local l=math.sqrt(dx*dx+dy*dy)
        if l>1e-12 then
            if not pools.chord(group,id,ex-dx/l*S,ey-dy/l*S,-math.atan2(dx,dy)) then return false,count end
            count=count+1
        end
    end
    return true,count
end

------------------------------------------------------------------ build
local function build_water(t)
    local Wt=t.Wt
    local river=d<=cfg.river_max_spacing
    local wf={}
    for q=1,NP*NP do local v=Wt[q];wf[q]=(v==1 or (v==2 and river)) and 1 or 0 end
    -- cell mask (water if 3+ corners are water; the wide shore band drawn
    -- under the shore line covers the cut corners) and its summed-area table
    local S={}
    local function sidx(i,j) return i*(N+1)+j+1 end
    for i=0,N do S[sidx(i,0)]=0 end
    for j=0,N do S[sidx(0,j)]=0 end
    local any=false
    for i=1,N do
        local r0,r1=(i-1)*NP,i*NP
        for j=1,N do
            local c=wf[r0+j]+wf[r0+j+1]+wf[r1+j]+wf[r1+j+1]
            local v=c>=3 and 1 or 0
            if v==1 then any=true end
            S[sidx(i,j)]=v+S[sidx(i-1,j)]+S[sidx(i,j-1)]-S[sidx(i-1,j-1)]
        end
    end
    t.water=any
    if not any then return end
    local ok=true
    local function quad(i0,j0,s,si)
        if not ok then return end
        local sum=S[sidx(i0+s,j0+s)]-S[sidx(i0,j0+s)]-S[sidx(i0+s,j0)]+S[sidx(i0,j0)]
        if sum==0 then return end
        if sum==s*s then
            ok=pools.square(t.group,si,X(t.z0+j0*d),Y(t.x0+i0*d))
            return
        end
        local h=s/2
        quad(i0,j0,h,si-1);quad(i0,j0+h,h,si-1);quad(i0+h,j0,h,si-1);quad(i0+h,j0+h,h,si-1)
    end
    quad(0,0,N,6)
    if not ok then warn("WQ","map: water square pool full (zoom "..Z.." km)") end
    -- shore line on the sample water field
    local segs,pts={},{}
    march(t,wf,0.5,segs,pts)
    local lines=link(segs,pts)
    local used=0
    for _,line in ipairs(lines) do
        local okc,n=chords(t.group,"SH",line,SH*mmk,caps.SH-used)
        used=used+n
        if not okc then warn("SH","map: shore pool full (zoom "..Z.." km)");break end
    end
end

local function build_contours(t)
    if not M.contours then return end
    local H=t.H
    local base=cfg.contour_base[zi]
    local lo,hi=1e9,-1e9
    for q=1,NP*NP do local h=H[q];if h<lo then lo=h end;if h>hi then hi=h end end
    if hi-lo<base*0.5 then return end
    -- interval: base x 1, 5, 10, 50 (coarser levels are subsets of finer ones)
    local limits={}
    for _,id in ipairs({"CI","CT"}) do
        limits[id]=math.min(caps[id],#pools.defs[id].free)
    end
    local cap=limits.CT+limits.CI
    if cap==0 then return end
    local per_cell=0.8*d*k/SC
    local interval=nil
    for _,m in ipairs({1,5,10,50}) do
        local I=base*m
        local crossings=0
        for i=0,N-1 do
            local r0,r1=i*NP,(i+1)*NP
            for j=0,N-1 do
                local a,b,c,dd=H[r0+j+1],H[r0+j+2],H[r1+j+2],H[r1+j+1]
                local mn=math.min(a,b,c,dd);local mx=math.max(a,b,c,dd)
                if mx>0.5 then crossings=crossings+math.floor(mx/I)-math.floor(math.max(mn,0.5)/I) end
            end
        end
        if crossings*per_cell<=cap or m==50 then interval=I;break end
    end
    local index=interval*5
    local first=math.max(1,math.ceil(math.max(lo,0.5)/interval))
    local used={CT=0,CI=0}
    for n=first,math.floor(hi/interval) do
        local L=n*interval
        local id=(L%index==0 and used.CI<limits.CI) and "CI" or "CT"
        if used[id]<limits[id] then
            local segs,pts={},{}
            march(t,H,L,segs,pts)
            for _,line in ipairs(link(segs,pts)) do
                local okc,c=chords(t.group,id,line,SC*mmk,limits[id]-used[id])
                used[id]=used[id]+c
                if not okc then warn(id,"map: contour pool full (zoom "..Z.." km)");break end
                if used[id]>=limits[id] then break end
            end
        end
    end
    t.interval=interval
end

local function build_towns(t)
    local list=W.towns_in(t.x0,t.z0,t.x0+T,t.z0+T)
    local cw,ch=cfg.label_cell[1]/k,cfg.label_cell[2]/k
    if Z>=80 then cw,ch=cw*1.5,ch*1.5 end
    for _,town in ipairs(list) do
        local x,y=X(town.z),Y(town.x)
        local key=math.floor(town.z/cw)..":"..math.floor(town.x/ch)
        local labelled=false
        if not label_owner[key] then
            if pools.point(t.group,"TL",x,y,town.name) then label_owner[key]=t.key;labelled=true end
        end
        if labelled or Z<=40 then pools.point(t.group,"TD",x,y) end
    end
end

-- Whole-area layers.
local function build_layers()
    local R=M.R
    local ox,oz=M.own_x,M.own_z
    pools.release(layers.grid);pools.release(layers.fields);pools.release(layers.route)
    -- grid lines (world x/z kilometre grid, like a topographic map)
    local g=cfg.grid_steps[#cfg.grid_steps]
    for _,s in ipairs(cfg.grid_steps) do if s*k>=15 then g=s;break end end
    local r=R
    local x0,x1,z0,z1=ox-r,ox+r,oz-r,oz+r
    for n=math.ceil(x0/g),math.floor(x1/g) do
        pools.line(layers.grid,"GR",X(z0),Y(n*g),X(z1),Y(n*g))
    end
    for n=math.ceil(z0/g),math.floor(z1/g) do
        pools.line(layers.grid,"GR",X(n*g),Y(x0),X(n*g),Y(x1))
    end
    M.grid_step=g
    -- airfields within 2.5 R: ring, name, runways
    local far=(2.5*R)^2
    local nearby={}
    for _,f in ipairs(W.fields) do
        local dd=(f.x-ox)^2+(f.z-oz)^2
        if dd<=far then nearby[#nearby+1]={dd,f} end
    end
    table.sort(nearby,function(a,b) return a[1]<b[1] end)
    for _,item in ipairs(nearby) do
        local f=item[2]
        if not pools.point(layers.fields,"FL",X(f.z),Y(f.x),f.name) then break end
        for _,rw in ipairs(f.runways) do
            pools.line(layers.fields,"RW",X(rw[2]),Y(rw[1]),X(rw[4]),Y(rw[3]))
        end
    end
    -- route: legs clipped to a box around the ownship, numbered waypoints
    local box=2.5*R
    local bx0,bx1,bz0,bz1=ox-box,ox+box,oz-box,oz+box
    local route=W.route
    for i=1,#route-1 do
        local a,b=route[i],route[i+1]
        -- Liang-Barsky in world x/z
        local dx,dz=b.x-a.x,b.z-a.z
        local t0,t1=0,1
        local okl=true
        for _,q in ipairs({{-dx,a.x-bx0},{dx,bx1-a.x},{-dz,a.z-bz0},{dz,bz1-a.z}}) do
            local p,qq=q[1],q[2]
            if p==0 then if qq<0 then okl=false end
            else
                local rr=qq/p
                if p<0 then if rr>t1 then okl=false elseif rr>t0 then t0=rr end
                else if rr<t0 then okl=false elseif rr<t1 then t1=rr end end
            end
        end
        if okl and t1>t0 then
            local ax,az=a.x+dx*t0,a.z+dz*t0
            local cx,cz=a.x+dx*t1,a.z+dz*t1
            pools.line(layers.route,"RT",X(az),Y(ax),X(cz),Y(cx))
        end
    end
    for i,p in ipairs(route) do
        if p.x>=bx0 and p.x<=bx1 and p.z>=bz0 and p.z<=bz1 then
            pools.point(layers.route,"WP",X(p.z),Y(p.x),i-1)
        end
    end
    layers.ax,layers.az=ox,oz
    layers.dirty=false
end

------------------------------------------------------------------ work
local function nearest_pending()
    local best,bd=nil,nil
    for _,t in pairs(tiles) do
        if t.state<2 then
            local cx=t.x0+T/2-M.own_x
            local cz=t.z0+T/2-M.own_z
            local dd=cx*cx+cz*cz
            if not bd or dd<bd then best,bd=t,dd end
        end
    end
    return best
end
function M.pending()
    if layers.dirty then return true end
    for _,t in pairs(tiles) do if t.state<2 then return true end end
    return false
end
function M.work(budget)
    if not zi or not M.own_x then return end
    local c0=clock()
    if layers.dirty then
        local ok,err=pcall(build_layers)
        if not ok then layers.dirty=false;warn("layers","map: layer build failed: "..tostring(err)) end
    end
    if not W.T then return end
    while clock()-c0<budget do
        local t=nearest_pending()
        if not t then break end
        if t.state==0 then
            local ok,err=pcall(sample,t,budget,c0)
            if not ok then
                t.state=2;M.stats.failed=M.stats.failed+1
                warn("sample","map: terrain sampling failed: "..tostring(err))
            end
        else
            -- build in three steps: water + shore, contours, towns
            local b0=clock()
            local step=t.state
            local ok,err=pcall(step==1 and build_water or (step==1.5 and build_contours or build_towns),t)
            if not ok then warn("build"..step,"map: tile build failed: "..tostring(err)) end
            t.build_ms=(t.build_ms or 0)+(clock()-b0)*1000
            if step==1 then t.state=1.5 elseif step==1.5 then t.state=1.75
            else
                t.H,t.Wt=nil,nil
                t.state=2
                M.stats.tiles_built=M.stats.tiles_built+1
                M.stats.tile_ms=M.stats.tile_ms+t.build_ms
            end
        end
    end
end
function M.count()
    local done,pending=0,0
    for _,t in pairs(tiles) do if t.state==2 then done=done+1 else pending=pending+1 end end
    return done,pending
end
-- Rebuild everything at the same zoom (e.g. contours switched on/off).
function M.rebuild(own_x,own_z) if zi then M.set_zoom(zi,own_x,own_z) end end
return M
end
