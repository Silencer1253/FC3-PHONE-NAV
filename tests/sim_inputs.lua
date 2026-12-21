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
local tables={'/SavedGames/InputCommands/Su-25A/Input/su-25/keyboard/default.lua','/SavedGames/InputCommands/Su-25A/Input/su-25/joystick/default.lua'}
local first=nil
for _,rel in ipairs(tables) do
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
        if not c.name:find('^Su%-25A Phone: ') or c.category~='Su-25A Phone' then errors[#errors+1]=rel..': name/category '..c.name end
    end
    for id,name in pairs(wanted) do if not seen[id] then errors[#errors+1]=rel..': missing '..name..' '..id end end
    print(rel..': '..#t.keyCommands..' commands')
    local text=io.open(root..rel):read('*a')
    if first and text~=first then errors[#errors+1]='keyboard and joystick tables differ' end
    first=text
end
for _,e in ipairs(errors) do print('ERROR',e) end
print(#errors==0 and 'PASS input tables' or 'FAIL input tables')
os.exit(#errors==0 and 0 or 1)
