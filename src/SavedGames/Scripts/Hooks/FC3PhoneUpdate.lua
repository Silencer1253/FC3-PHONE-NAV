-- FC3 Phone Nav: update check when DCS starts.
-- At most once a day it asks GitHub for the latest release and shows a message
-- when that is newer than the installed version. It only informs: nothing is
-- downloaded or installed, and only a plain GET request is sent.
-- Off: check_updates = false in Mods/tech/SU25A_PHONE/phone_user.lua.
local API='https://api.github.com/repos/Silencer1253/SU25A-PHONE-NAV/releases/latest'
local PAGE='https://github.com/Silencer1253/SU25A-PHONE-NAV/releases/latest'
local INTERVAL=24*60*60
local TIMEOUT=20

local lfs=require('lfs')
local log=require('log')
local function say(level,text) log.write('SU25PHONE',level,'update check: '..text) end

-- "1.3.0" or "v1.3.0" -> {1,3,0}; anything else -> nil
local function parts(v)
    if type(v)~='string' then return nil end
    v=v:gsub('^[vV]','')
    if #v>32 or not v:find('^%d[%d%.]*$') or v:find('%.%.') or v:find('%.$') then return nil end
    local t={}
    for n in v:gmatch('%d+') do t[#t+1]=tonumber(n) end
    return t
end
local function newer(a,b)
    a,b=parts(a),parts(b)
    if not a or not b then return false end
    for i=1,math.max(#a,#b) do
        local x,y=a[i] or 0,b[i] or 0
        if x~=y then return x>y end
    end
    return false
end

-- A Lua file read as data: empty environment, only a table can come back.
local function read_table(path)
    local chunk=loadfile(path)
    if not chunk then return {} end
    setfenv(chunk,{})
    local ok,t=pcall(chunk)
    return ok and type(t)=='table' and t or {}
end

local function start()
    local root=lfs.writedir()
    -- dedicated server or no display: nobody to tell
    if DCS and DCS.getConfigValue and (DCS.getConfigValue('servermode')==1 or DCS.getConfigValue('norender')==1
        or DCS.getConfigValue('do_not_emit_modal_warnings')==true) then return end
    local mod=root..'Mods/tech/SU25A_PHONE/'
    local f=io.open(mod..'entry.lua','r')
    if not f then return end                                -- phone removed by hand
    local current=f:read('*a'):match('version%s*=%s*"([^"]+)"')
    f:close()
    -- a test build such as 1.4.0-rc.1 counts as older than release 1.4.0
    local base,suffix=(current or ''):match('^([%d%.]+)(.*)$')
    if not parts(base) then return end
    if read_table(mod..'phone_user.lua').check_updates==false then return end

    local state_path=root..'Config/FC3_PHONE_update.lua'
    local state=read_table(state_path)
    local last,skip=state.last_check,state.skip
    if type(last)~='number' then last=nil end
    if not parts(skip) then skip=nil end
    local now=os.time()
    if last and now>=last and now-last<INTERVAL then return end
    local function save()
        local out=io.open(state_path,'w')
        if not out then return end
        out:write('return {last_check=',string.format('%.0f',now),skip and ',skip="'..skip..'"' or '','}\n')
        out:close()
    end

    local UpdateManager=require('UpdateManager')
    if not DcsWeb or not DcsWeb.send_request or not net or not net.json2lua then
        say(log.INFO,'web API not available')
        return
    end

    local function show(latest)
        local MsgWindow=require('MsgWindow')
        local open,later,ignore='DOWNLOAD PAGE','LATER','SKIP THIS VERSION'
        local box=MsgWindow.info('A new version of FC3 Phone Nav is available.\n\nInstalled: '..current..'\nLatest: '..latest..
            '\n\n'..PAGE..'\n\nTo update, close DCS, run Uninstall.cmd of the installed package,\nthen Install.cmd of the new one.',
            'FC3 Phone Nav update',open,later,ignore)
        function box:onChange(button)
            if button==open and os.open_uri then
                os.open_uri(PAGE)
            elseif button==ignore then
                skip=latest
                save()
            end
        end
        box:setDefaultButton(later)
        box:show()
    end

    DcsWeb.send_request(API)
    local pending                  -- newer version waiting to be shown
    local function poll()
        if not pending then
            local status=DcsWeb.get_status(API)
            if status==102 and os.time()-now<TIMEOUT then return false end
            local body=status==200 and DcsWeb.get_data(API)
            DcsWeb.drop_result(API)
            save()                 -- failed attempts count too, the next one is tomorrow
            if not body then
                say(log.INFO,'no answer, status '..tostring(status))
                return true
            end
            local ok,release=pcall(net.json2lua,body)
            local latest=ok and type(release)=='table' and release.tag_name
            if not parts(latest) then
                say(log.INFO,'unexpected answer')
                return true
            end
            latest=latest:gsub('^[vV]','')
            say(log.INFO,'installed '..current..', latest '..latest)
            local update=newer(latest,base) or suffix~='' and not newer(base,latest)
            if latest==skip or not update then return true end
            pending=latest
        end
        -- never over a running mission
        if DCS and DCS.getModelTime and (DCS.getModelTime() or 0)>0 then return false end
        show(pending)
        return true
    end
    UpdateManager.add(function()
        local ok,done=pcall(poll)
        if ok then return done end
        say(log.WARNING,tostring(done))
        return true
    end)
end

local ok,err=pcall(start)
if not ok then say(log.WARNING,tostring(err)) end
