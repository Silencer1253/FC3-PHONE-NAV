-- Builds the phone page with stubbed element API and validates the tree.
-- usage: lua5.1 sim_indicator.lua <out_elements.json>   (PH_AIRCRAFT=Su-27 etc., default Su-25)
local S=dofile((os.getenv('PH_ROOT') or '..')..'/tests/stub_common.lua')
local scripts=S.WRITEDIR..'Mods/tech/SU25A_PHONE/Cockpit/Scripts/'
LockOn_Options={script_path=scripts,common_script_path=S.ROOT..'/tests/stubs/common/'}
function get_aircraft_type() return 'F-15C' end
creators,indicators,MainPanel=nil,nil,nil
dofile(scripts..'device_init.lua')
assert(creators==nil and indicators==nil and MainPanel==nil,'device_init must ignore other aircraft')
function get_aircraft_type() return os.getenv('PH_AIRCRAFT') or 'Su-25' end
dofile(scripts..'device_init.lua')
assert(creators[115][1]=='avLuaDevice' and indicators[1][1]=='ccIndicator' and indicators[1][3]==115)
-- 3D model: a main panel whose shape is the phone model, only with model on (the default)
do
    local model=dofile(scripts..'options.lua')(scripts).model
    local shape='none'
    if model then
        assert(type(MainPanel)=='table' and MainPanel[1]=='ccMainPanel' and MainPanel[2]==scripts..'mainpanel_init.lua','main panel for the 3D model')
        local env=setmetatable({LoRegisterPanelControls=function() return {} end,
            CreateGauge=function(kind) assert(kind=="parameter");return {} end},{__index=_G})
        setfenv(assert(loadfile(MainPanel[2])),env)()
        assert(env.need_to_be_closed==true,'main panel: need_to_be_closed')
        local f=io.open(S.WRITEDIR..'Mods/tech/SU25A_PHONE/Shapes/'..env.shape_name..'.edm','rb')
        assert(f,'main panel shape not in the package: '..tostring(env.shape_name));f:close()
        -- click boxes: one element per cell of cfg.click, bound to the phone device
        local ce=setmetatable({},{__index=_G})
        setfenv(assert(loadfile(scripts..'clickabledata.lua')),ce)()
        local K=dofile(scripts..'config.lua').click
        local count=0
        for name,e in pairs(ce.elements) do
            local n=tonumber(name:match('^SU25PHONE%-CLICK%-(%d+)$'))
            assert(n and n>=1 and n<=K.cols*K.rows,'click element '..name)
            assert(e.device==115 and e.action[1]==K.command+n and e.arg[1]==K.arg+n and #e.stop_action==0,'click element '..name)
            count=count+1
        end
        assert(count==K.cols*K.rows,'click elements '..count)
        shape=env.shape_name..', '..count..' click boxes'
    else
        assert(MainPanel==nil,'no main panel with model = false')
    end
    print('PASS device_init: model '..tostring(model)..', main panel '..shape)
end
dofile(scripts..'Indicator/phone_init.lua')
assert(indicator_type==indicator_types.COMMON)
local want=os.getenv('PH_AFTER')=='1' and render_purpose.GENERAL_AFTER_POSTEFFECTS or render_purpose.GENERAL
assert(purposes[1]==want,'purpose')
ELEMENTS={}
local t0=os.clock()
dofile(page_subsets[1])
local dt=os.clock()-t0
local names,errors={},{}
local allowed_props={kind=1,name=1,parent_element=1,collimated=1,init_pos=1,init_rot=1,element_params=1,controllers=1,
    primitivetype=1,vertices=1,indices=1,material=1,additive_alpha=1,h_clip_relation=1,level=1,alignment=1,stringdefs=1,formats=1,value=1,
    tex_coords=1,use_mipfilter=1,z_enabled=1}
local function file_exists(path) local f=io.open(path,'rb');if f then f:close();return true end return false end
local textures={}
local allowed_ctrl={parameter_in_range=4,move_left_right_using_parameter=3,move_up_down_using_parameter=3,
    rotate_using_parameter=3,text_using_parameter=3,set_origin_to_cockpit_shape=1}
local alignments={LeftCenter=1,CenterCenter=1,RightCenter=1}
local counts,clips={},{}
for i,e in ipairs(ELEMENTS) do
    counts[e.kind]=(counts[e.kind] or 0)+1
    if not e.name then errors[#errors+1]='element '..i..' has no name' end
    if names[e.name] then errors[#errors+1]='duplicate name '..tostring(e.name) end
    if e.parent_element and not names[e.parent_element] then errors[#errors+1]='parent not yet defined: '..tostring(e.parent_element)..' for '..e.name end
    names[e.name]=e
    for k,_ in pairs(e) do if not allowed_props[k] then errors[#errors+1]='unexpected property '..k..' on '..e.name end end
    if e.collimated~=false then errors[#errors+1]='collimated not false on '..e.name end
    local np=e.element_params and #e.element_params or 0
    for _,c in ipairs(e.controllers or {}) do
        local n=allowed_ctrl[c[1]]
        if not n then errors[#errors+1]='unknown controller '..tostring(c[1])..' on '..e.name
        elseif #c~=n then errors[#errors+1]='controller '..c[1]..' arity '..#c..' on '..e.name
        elseif c[1]~='set_origin_to_cockpit_shape' and (type(c[2])~='number' or c[2]<0 or c[2]>=np) then
            errors[#errors+1]='controller '..c[1]..' param index '..tostring(c[2])..' out of range ('..np..') on '..e.name end
        if c[1]=='text_using_parameter' and not (e.formats and e.formats[c[3]+1]) then errors[#errors+1]='text controller without format on '..e.name end
    end
    if e.init_pos and (#e.init_pos<2 or #e.init_pos>3) then errors[#errors+1]='init_pos size on '..e.name end
    if e.init_rot then
        local nz=0
        for _,a in ipairs(e.init_rot) do if a~=0 then nz=nz+1 end end
        if nz>1 then errors[#errors+1]='init_rot turns about more than one axis on '..e.name end
    end
    if e.kind=='ceMeshPoly' or e.kind=='ceStringPoly' or e.kind=='ceTexPoly' then
        local r=e.h_clip_relation
        clips[r]=(clips[r] or 0)+1
        if r~=h_clip_relations.NULL and r~=h_clip_relations.COMPARE and r~=h_clip_relations.REWRITE_LEVEL then errors[#errors+1]='clip relation on '..e.name end
        if r~=h_clip_relations.NULL and e.level~=23 then errors[#errors+1]='clip level on '..e.name end
    end
    if e.kind=='ceMeshPoly' then
        if e.primitivetype~='triangles' then errors[#errors+1]='primitive '..tostring(e.primitivetype)..' on '..e.name end
        if #e.indices%3~=0 then errors[#errors+1]='index count not multiple of 3 on '..e.name end
        for _,ix in ipairs(e.indices) do if ix<0 or ix>=#e.vertices then errors[#errors+1]='index out of range on '..e.name;break end end
        if e.material.kind~='material' then errors[#errors+1]='mesh without material on '..e.name end
        if e.additive_alpha~=false then errors[#errors+1]='additive mesh '..e.name end
    elseif e.kind=='ceTexPoly' then
        if #e.indices%3~=0 then errors[#errors+1]='index count not multiple of 3 on '..e.name end
        for _,ix in ipairs(e.indices) do if ix<0 or ix>=#e.vertices then errors[#errors+1]='index out of range on '..e.name;break end end
        if not e.tex_coords or #e.tex_coords~=#e.vertices then errors[#errors+1]='tex_coords do not match vertices on '..e.name end
        for _,uv in ipairs(e.tex_coords or {}) do
            if uv[1]<-0.001 or uv[1]>1.001 or uv[2]<-0.001 or uv[2]>1.001 then errors[#errors+1]='tex_coords outside 0..1 on '..e.name;break end
        end
        local m=e.material
        if m.kind~='material' or type(m.texture)~='string' then errors[#errors+1]='texpoly without texture material on '..e.name
        else
            if m.texture:find('%.%.') then errors[#errors+1]='texture path with .. on '..e.name end
            if textures[m.texture]==nil then textures[m.texture]=file_exists(m.texture) end
            if not textures[m.texture] then errors[#errors+1]='texture file missing: '..m.texture end
        end
        if e.additive_alpha~=false then errors[#errors+1]='additive texpoly '..e.name end
        if e.use_mipfilter~=true then errors[#errors+1]='texpoly without mip filter '..e.name end
    elseif e.kind=='ceStringPoly' then
        if e.material.kind~='font' then errors[#errors+1]='string without font on '..e.name end
        if not alignments[e.alignment] then errors[#errors+1]='alignment '..tostring(e.alignment)..' on '..e.name end
        if (e.value==nil)==(e.formats==nil) then errors[#errors+1]='string needs exactly one of value/formats: '..e.name end
        local txt=e.value or (e.formats and e.formats[1]) or ''
        for ch in txt:gmatch('.') do if ch:byte()>126 or ch:byte()<32 then errors[#errors+1]='non-ASCII text on '..e.name;break end end
    end
end
for _,l in ipairs(S.logs) do print('LOG',l) end
local ntex=0
for _ in pairs(textures) do ntex=ntex+1 end
print(string.format('elements %d (simple %d, mesh %d, texpoly %d, string %d) built in %.2fs; clip NULL %d COMPARE %d REWRITE %d; textures %d',#ELEMENTS,counts.ceSimple or 0,
    counts.ceMeshPoly or 0,counts.ceTexPoly or 0,counts.ceStringPoly or 0,dt,clips[0] or 0,clips[1] or 0,clips[2] or 0,ntex))
for i=1,math.min(#errors,40) do print('ERROR',errors[i]) end
print(#errors==0 and 'PASS indicator tree' or ('FAIL '..#errors..' problems'))
for _,e in ipairs(ELEMENTS) do if e.material then e.color=e.material.color;e.font=e.material.kind=='font';e.texture=e.material.texture;e.material=nil end end
S.write(arg[1] or S.ROOT..'/sim/elements.json',S.json(ELEMENTS))
os.exit(#errors==0 and 0 or 1)
