-- Input tables: parse like DCS does (with _()), check the commands against
-- the device. usage: lua5.1 sim_inputs.lua <package root>
local root=arg[1]
local errors={}
local function load(path)
    local f=assert(loadfile(path))
    setfenv(f,{_=function(s) return s end})
    return f()
end
local device=io.open(root..'/SavedGames/Mods/tech/SU25A_PHONE/Cockpit/Scripts/Systems/phone_device.lua'):read('*a')
local wanted={}
for name,id in device:gmatch('([%u_][%w_]*)=(324%d%d)') do wanted[tonumber(id)]=name end
local dirs={'Su-25A/Input/su-25','Su-25T/Input/su-25T','Su-27/Input/su-27','Su-27/Input/j-11a','Su-33/Input',
    'MiG-29/Input/mig-29','MiG-29/Input/mig-29g','MiG-29/Input/mig-29c'}
local tables={}
for _,d in ipairs(dirs) do for _,k in ipairs({'keyboard','joystick'}) do
    tables[#tables+1]='/SavedGames/InputCommands/'..d..'/'..k..'/default.lua'
end end
local first={}
for _,rel in ipairs(tables) do
    local group=rel:find('/Su-25A/',1,true) and 'Su-25A Phone' or 'FC3 Phone'
    local t=load(root..rel)
    local seen={}
    assert(type(t.keyCommands)=='table',rel)
    for _,c in ipairs(t.keyCommands) do
        if c.cockpit_device_id~=115 then errors[#errors+1]=rel..': device '..tostring(c.cockpit_device_id) end
        for _,k in ipairs({'down','pressed','up'}) do
            if c[k] then
                if seen[c[k]] then errors[#errors+1]=rel..': duplicate '..c[k] end
                seen[c[k]]=true
                if not wanted[c[k]] then errors[#errors+1]=rel..': unknown command '..c[k] end
            end
        end
        if c.name:sub(1,#group+2)~=group..': ' or c.category~=group then errors[#errors+1]=rel..': name/category '..c.name end
    end
    for id,name in pairs(wanted) do if not seen[id] then errors[#errors+1]=rel..': missing '..name..' '..id end end
    print(rel..': '..#t.keyCommands..' commands')
    local text=io.open(root..rel):read('*a')
    if first[group] and text~=first[group] then errors[#errors+1]=rel..': differs from the other '..group..' tables' end
    first[group]=text
end
for _,e in ipairs(errors) do print('ERROR',e) end
print(#errors==0 and 'PASS input tables' or 'FAIL input tables')
os.exit(#errors==0 and 0 or 1)
