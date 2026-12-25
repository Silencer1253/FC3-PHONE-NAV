-- Element helpers for the phone page. Geometry is given in millimetres on the
-- phone and converted with the phone scale. Element types and controllers are
-- the ones used by the F-15C DL overlay (ceSimple, ceMeshPoly, ceStringPoly;
-- parameter_in_range, move_*_using_parameter, rotate_using_parameter,
-- text_using_parameter, set_origin_to_cockpit_shape); text from string
-- parameters ("%s") and the stencil clip (REWRITE_LEVEL / COMPARE) are used
-- as in the Community A-4E-C cockpit. Textured polygons (ceTexPoly with
-- per-vertex tex_coords, MakeMaterial with the full path of a TGA file) are
-- used as in ED's own Combined Arms sight indicators.
local L={count=0}
local materials,fonts={},{}
local function key(c) return c[1]..','..c[2]..','..c[3]..','..c[4] end
function L.mat(c) local k=key(c);if not materials[k] then materials[k]=MakeMaterial(nil,c) end;return materials[k] end
function L.font(c) local k=key(c);if not fonts[k] then fonts[k]=MakeFont({used_DXUnicodeFontData='font_arial_17'},c) end;return fonts[k] end
-- scale: phone scale (1 = as designed); clip: use the stencil; level: stencil value.
-- texdir: folder of the texture files (full path, ending with a slash).
function L.setup(scale,clip,level,texdir)
    L.scale=scale;L.k=scale/1000;L.clip=clip;L.level=level or 23;L.texdir=texdir or ''
end
function L.m(v) return v*L.k end
function L.alpha(c,a) return {c[1],c[2],c[3],a} end

local function apply_clip(e,mode)
    if mode=='mask' and L.clip then e.h_clip_relation=h_clip_relations.REWRITE_LEVEL;e.level=L.level
    elseif mode=='map' and L.clip then
        e.h_clip_relation=h_clip_relations.COMPARE;e.level=L.level
        -- No depth test: the 2.5D ground plane reaches behind the glass, where
        -- the phone model / black glass would hide it. The screen mask keeps
        -- its depth test, so cockpit parts in front still cover the map.
        e.z_enabled=false
    elseif mode=='clip2' and L.clip then
        -- second stencil level (L.stencil(...,1)): the glass outline
        e.h_clip_relation=h_clip_relations.COMPARE;e.level=L.level+1
    else e.h_clip_relation=h_clip_relations.NULL end
end
local function base(e,name,parent,pos,params,controllers)
    e.name=name;e.parent_element=parent;e.collimated=false
    if pos then e.init_pos=pos end
    if params and #params>0 then e.element_params=params;e.controllers=controllers end
    L.count=L.count+1
end
-- Gate list {{param,lo,hi},...} -> element_params, controllers.
function L.gate(list)
    local params,controllers={},{}
    for i,g in ipairs(list or {}) do params[i]=g[1];controllers[i]={'parameter_in_range',i-1,g[2],g[3]} end
    return params,controllers
end
function L.param(params,name) params[#params+1]=name;return #params-1 end
function L.node(name,parent,pos_mm,params,controllers,rot)
    local e=CreateElement 'ceSimple'
    base(e,name,parent,pos_mm and {L.m(pos_mm[1]),L.m(pos_mm[2]),L.m(pos_mm[3] or 0)} or nil,params,controllers)
    if rot then e.init_rot=rot end
    Add(e)
    return name
end
-- Node moved by parameters that already hold metres (element units).
function L.mover(name,parent,xparam,yparam,gates,pos_mm)
    local params,controllers=L.gate(gates)
    if xparam then controllers[#controllers+1]={'move_left_right_using_parameter',L.param(params,xparam),1} end
    if yparam then controllers[#controllers+1]={'move_up_down_using_parameter',L.param(params,yparam),1} end
    return L.node(name,parent,pos_mm,params,controllers)
end
-- Node turned by a parameter (radians * gain, counter-clockwise positive).
-- With pos_mm the turn happens in a child of a node placed there, so the
-- result does not depend on the order DCS applies position and rotation.
function L.turn(name,parent,param,gain,gates,pos_mm)
    local params,controllers=L.gate(gates)
    if pos_mm then
        parent=L.node(name.."_AT",parent,pos_mm,params,controllers)
        params,controllers={},{}
    end
    controllers[#controllers+1]={'rotate_using_parameter',L.param(params,param),gain or 1}
    return L.node(name,parent,nil,params,controllers)
end
-- Reuse transforms, geometry and text controllers. Only the coloured leaves
-- are switched, using the same range controller as page visibility.
local variants={}
function L.palette(cfg)
    for key,color in pairs(cfg.dark) do
        color[4]=color[4] or cfg.colors[key][4]
        variants[cfg.colors[key]]=color
    end
end
local function themed(draw,color,params,controllers)
    if not variants[color] then return draw("",color,params,controllers) end
    for i,tint in ipairs({color,variants[color]}) do
        local p,c={unpack(params or {})},{unpack(controllers or {})}
        c[#c+1]={"parameter_in_range",L.param(p,"PH_DARK"),i-1.5,i-0.5}
        draw(i==1 and "" or "_DARK",tint,p,c)
    end
end
-- Mesh from millimetre vertices.
function L.mesh(name,parent,verts,indices,color,params,controllers,clip)
    local v={}
    for i,p in ipairs(verts) do v[i]={L.m(p[1]),L.m(p[2])} end
    themed(function(suffix,tint,p,c)
        local e=CreateElement 'ceMeshPoly'
        base(e,name..suffix,parent,nil,p,c)
        e.primitivetype='triangles';e.vertices=v;e.indices=indices;e.material=L.mat(tint)
        e.additive_alpha=false
        apply_clip(e,clip)
        Add(e)
    end,color,params,controllers)
    return name
end
-- Slices of the 3D body: a mesh in a plane parallel to the screen, z mm
-- behind it (negative = in front of the glass). Flat colour ...
function L.zmesh(name,parent,verts,indices,z,color,params,controllers)
    local e=CreateElement 'ceMeshPoly'
    base(e,name,parent,{0,0,L.m(z)},params,controllers)
    local v={}
    for i,p in ipairs(verts) do v[i]={L.m(p[1]),L.m(p[2])} end
    e.primitivetype='triangles';e.vertices=v;e.indices=indices;e.material=L.mat(color)
    e.additive_alpha=false
    apply_clip(e,nil)
    Add(e)
    return name
end
-- ... or textured: map = {x0, y_top, width, height} (mm) of the texture on
-- the phone plane (planar mapping, v grows downwards as in DCS textures);
-- the material colour multiplies the texture.
local tmats={}
function L.tmat(file,c)
    local k=file..'|'..key(c)
    if not tmats[k] then tmats[k]=MakeMaterial(L.texdir..file,c) end
    return tmats[k]
end
-- level2: clip to the second stencil level (L.stencil(...,1)).
function L.tmesh(name,parent,verts,indices,z,file,map,color,params,controllers,level2)
    local e=CreateElement 'ceTexPoly'
    base(e,name,parent,(z~=0) and {0,0,L.m(z)} or nil,params,controllers)
    local v,uv={},{}
    for i,p in ipairs(verts) do
        v[i]={L.m(p[1]),L.m(p[2])}
        uv[i]={(p[1]-map[1])/map[3],(map[2]-p[2])/map[4]}
    end
    e.vertices=v;e.indices=indices;e.tex_coords=uv;e.material=L.tmat(file,color)
    e.additive_alpha=false;e.use_mipfilter=true
    apply_clip(e,level2 and 'clip2' or nil)
    Add(e)
    return name
end
-- Invisible stencil mask (stencil level L.level + offset), as the masks of
-- ED's HUDs (isvisible = false, REWRITE_LEVEL); it keeps its depth test.
function L.stencil(name,parent,verts,indices,offset)
    local e=CreateElement 'ceMeshPoly'
    base(e,name,parent,nil,nil,nil)
    local v={}
    for i,p in ipairs(verts) do v[i]={L.m(p[1]),L.m(p[2])} end
    e.primitivetype='triangles';e.vertices=v;e.indices=indices;e.material=L.mat({0,0,0,255})
    e.isvisible=false
    e.h_clip_relation=h_clip_relations.REWRITE_LEVEL;e.level=L.level+(offset or 0)
    Add(e)
    return name
end
function L.ellipse_pts(cx,cy,a,b,ang,n)
    local p={}
    local ca,sa=math.cos(ang),math.sin(ang)
    for i=0,n-1 do
        local t=2*math.pi*i/n
        local x,y=a*math.cos(t),b*math.sin(t)
        p[#p+1]={cx+x*ca-y*sa,cy+x*sa+y*ca}
    end
    return p
end
-- Shapes (mm).
function L.circle_pts(cx,cy,r,n)
    local p={}
    for i=0,n-1 do local a=2*math.pi*i/n;p[#p+1]={cx+r*math.sin(a),cy+r*math.cos(a)} end
    return p
end
function L.rrect_pts(cx,cy,w,h,r,seg)
    seg=seg or 5
    r=math.min(r,w/2,h/2)
    local p={}
    local corners={{cx+w/2-r,cy+h/2-r,0},{cx+w/2-r,cy-h/2+r,90},{cx-w/2+r,cy-h/2+r,180},{cx-w/2+r,cy+h/2-r,270}}
    for _,c in ipairs(corners) do
        for i=0,seg do
            local a=math.rad(c[3]+90*i/seg)
            p[#p+1]={c[1]+r*math.sin(a),c[2]+r*math.cos(a)}
        end
    end
    return p
end
-- Convex polygon -> triangle fan.
function L.fan(points)
    local indices={}
    for i=2,#points-1 do indices[#indices+1]=0;indices[#indices+1]=i-1;indices[#indices+1]=i end
    return points,indices
end
-- Band between two polygons with the same number of points (frames, rings).
function L.band(outer,inner)
    local v,ix={},{}
    local n=#outer
    for i=1,n do v[#v+1]=outer[i] end
    for i=1,n do v[#v+1]=inner[i] end
    for i=0,n-1 do
        local j=(i+1)%n
        for _,t in ipairs({i,j,n+j,i,n+j,n+i}) do ix[#ix+1]=t end
    end
    return v,ix
end
-- Segments {x1,y1,x2,y2} -> quads of the given width (butt ends extended by half the width).
function L.stroke(segments,width,ext)
    local verts,indices={},{}
    local e=ext==nil and width/2 or ext
    for _,s in ipairs(segments) do
        local x1,y1,x2,y2=s[1],s[2],s[3],s[4]
        local dx,dy=x2-x1,y2-y1;local len=math.sqrt(dx*dx+dy*dy)
        if len>1e-9 then
            local ux,uy=dx/len,dy/len
            local hx,hy=-uy*width/2,ux*width/2
            local ax,ay,bx,by=x1-ux*e,y1-uy*e,x2+ux*e,y2+uy*e
            local n=#verts
            verts[n+1]={ax+hx,ay+hy};verts[n+2]={bx+hx,by+hy};verts[n+3]={bx-hx,by-hy};verts[n+4]={ax-hx,ay-hy}
            for _,j in ipairs({0,1,2,0,2,3}) do indices[#indices+1]=n+j end
        end
    end
    return verts,indices
end
function L.outline(points)
    local s={}
    for i=1,#points do local a,b=points[i],points[i%#points+1];s[#s+1]={a[1],a[2],b[1],b[2]} end
    return s
end
function L.line(name,parent,segments,width,color,params,controllers,clip,ext)
    local v,ix=L.stroke(segments,width,ext)
    return L.mesh(name,parent,v,ix,color,params,controllers,clip)
end
function L.poly(name,parent,points,color,params,controllers,clip)
    local v,ix=L.fan(points)
    return L.mesh(name,parent,v,ix,color,params,controllers,clip)
end
-- Text. size = character height (mm). DCS draws font_arial_17 with an em
-- about 0.94 x height high and 3.24 x width wide (F-15C DL measurement), so a
-- width of 0.30 x height gives the normal Arial shape.
L.CHAR_W=0.30
L.ONE={{0,0}}
L.BOLD={{-0.06,0},{0.06,0},{0,0}}
function L.text(name,parent,x,y,size,color,alignment,value,format,params,controllers,clip,passes)
    local h=L.m(size)
    local defs={h,h*L.CHAR_W,0,0}
    themed(function(suffix,tint,params,controllers)
        for k,pass in ipairs(passes or L.ONE) do
            local e=CreateElement 'ceStringPoly'
            base(e,name..suffix..'_'..k,parent,{L.m(x+pass[1]),L.m(y+pass[2]),0},params,controllers)
            e.material=L.font(tint)
            e.alignment=alignment or 'LeftCenter';e.stringdefs=defs
            if format then e.formats={format} else e.value=value end
            e.additive_alpha=false
            apply_clip(e,clip)
            Add(e)
        end
    end,color,params,controllers)
end
-- Text from a parameter: format "%s" for string parameters, numeric formats otherwise.
function L.ptext(name,parent,x,y,size,color,alignment,format,param,gates,clip,passes)
    local params,controllers=L.gate(gates)
    controllers[#controllers+1]={'text_using_parameter',L.param(params,param),0}
    L.text(name,parent,x,y,size,color,alignment,nil,format,params,controllers,clip,passes)
end
return L
