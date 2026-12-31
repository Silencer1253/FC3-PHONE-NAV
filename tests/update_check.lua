-- Update check hook with stubbed DCS APIs: lua update_check.lua <SavedGames dir> <existing scratch dir>
local src,dir=arg[1],arg[2]:gsub('\\','/')..'/'
local HOOK=src..'/Scripts/Hooks/FC3PhoneUpdate.lua'
local real_open,real_loadfile,real_time=io.open,loadfile,os.time
local fails=0
local function check(name,ok) print((ok and 'PASS ' or 'FAIL ')..name); if not ok then fails=fails+1 end end

-- Mod and state files live in memory; r = what happened.
local function run(o)
    local r={requests=0,shown=0,opened=0,logs={}}
    local files={[dir..'Mods/tech/SU25A_PHONE/entry.lua']='declare_plugin("X", {version = "'..(o.installed or '1.3.0')..'"})',
        [dir..'Mods/tech/SU25A_PHONE/phone_user.lua']=o.user,[dir..'Config/FC3_PHONE_update.lua']=o.state}
    if o.removed then files[dir..'Mods/tech/SU25A_PHONE/entry.lua']=nil end
    local clock=o.now or 1000000
    os.time=function() return clock end
    io.open=function(p,mode)
        if mode=='w' then
            local buf={}
            return {write=function(_,...) for _,s in ipairs{...} do buf[#buf+1]=s end end,close=function() files[p]=table.concat(buf) end}
        end
        if files[p] then return {read=function() return files[p] end,close=function() end} end
    end
    loadfile=function(p) return files[p] and loadstring(files[p]) or nil end
    local poll,box
    package.loaded.lfs={writedir=function() return dir end}
    package.loaded.log={INFO=1,WARNING=2,write=function(_,l,t) r.logs[#r.logs+1]=l..' '..t end}
    package.loaded.UpdateManager={add=function(f) poll=f end}
    package.loaded.MsgWindow={info=function(text) r.text=text; box={setDefaultButton=function() end,show=function() r.shown=r.shown+1 end}; return box end}
    DcsWeb={send_request=function(u) r.requests=r.requests+1; r.url=u end,get_status=function() return o.status or 200 end,
        get_data=function() return 'json' end,drop_result=function() r.dropped=true end}
    if o.noweb then DcsWeb=nil end
    net={json2lua=function() if o.badjson then error('bad') end return o.release or {tag_name=o.latest} end}
    local model=o.mission and 5 or 0
    DCS={getModelTime=function() return model end,getConfigValue=function(k) return o.config and o.config[k] end}
    os.open_uri=function(u) r.opened=r.opened+1; r.page=u end
    real_loadfile(HOOK)()
    r.polls=0
    while poll and r.polls<50 do
        r.polls=r.polls+1
        if o.mission and r.polls==10 then r.shown_in_mission=r.shown; model=0 end
        clock=clock+1
        if poll() then r.done=true break end
    end
    if o.press and box then box:onChange(o.press) end
    r.state=files[dir..'Config/FC3_PHONE_update.lua']
    os.time,io.open,loadfile=real_time,real_open,real_loadfile
    r.warned=table.concat(r.logs,'\n'):find('2 ',1,true)==1
    return r
end

local r=run{latest='1.3.1'}
check('newer release shown once',r.shown==1 and r.done and r.dropped and r.text:find('Latest: 1.3.1',1,true)~=nil)
check('state is written',r.state=='return {last_check=1000000}\n')
check('v prefix and 1.10 > 1.9',run{installed='1.9.0',latest='v1.10'}.shown==1)
for _,v in ipairs{'1.3.0','v1.3','1.2.2','1.0.0'} do check('silent for '..v,run{latest=v}.shown==0) end
for _,v in ipairs{'beta','','1.4.0-rc.1','1..4','1.4.'} do local x=run{latest=v}; check('odd tag ignored "'..v..'"',x.shown==0 and x.done and not x.warned) end
check('test build: its release is newer',run{installed='1.3.0-rc.1',latest='1.3.0'}.shown==1)
check('test build: older release silent',run{installed='1.3.0-rc.1',latest='1.2.2'}.shown==0)
check('answer without a tag',run{release={}}.shown==0)
check('bad JSON',run{badjson=true}.done)
check('within a day: no request',run{latest='1.3.1',state='return {last_check=999000}'}.requests==0)
check('after a day: request',run{latest='1.3.1',state='return {last_check=900000}'}.requests==1)
check('clock set back: request',run{latest='1.3.1',state='return {last_check=2000000}'}.requests==1)
check('damaged state: request',run{latest='1.3.1',state='return os.exit()'}.shown==1)
check('check_updates=false: no request',run{latest='1.3.1',user='return {check_updates=false}'}.requests==0)
check('other user options: request',run{latest='1.3.1',user='return {brightness=2}'}.requests==1)
check('mod removed: no request',run{latest='1.3.1',removed=true}.requests==0)
for k,v in pairs{servermode=1,norender=1,do_not_emit_modal_warnings=true} do check(k..': no request',run{latest='1.3.1',config={[k]=v}}.requests==0) end
check('no web API',run{latest='1.3.1',noweb=true}.shown==0)
r=run{status=404,latest='1.3.1'}; check('HTTP error: silent, recorded',r.shown==0 and r.done and r.state~=nil)
r=run{status=102,latest='1.3.1'}; check('timeout ends the polling',r.done and r.shown==0 and r.polls<=21)
r=run{latest='1.3.1',mission=true}; check('waits for the mission to end',r.shown_in_mission==0 and r.shown==1)
r=run{latest='1.3.1',press='DOWNLOAD PAGE'}
check('download button opens the fixed page',r.opened==1 and r.page=='https://github.com/Silencer1253/SU25A-PHONE-NAV/releases/latest')
r=run{latest='1.3.1',press='LATER'}; check('later opens nothing',r.opened==0 and not r.state:find('skip'))
r=run{latest='1.3.1',press='SKIP THIS VERSION'}; check('skip is saved',r.state=='return {last_check=1000000,skip="1.3.1"}\n')
local s='return {last_check=1,skip="1.3.1"}'
check('skipped version silent',run{latest='1.3.1',state=s}.shown==0)
check('skip survives the next check',run{latest='1.3.1',state=s}.state:find('skip="1.3.1"',1,true)~=nil)
check('version after the skipped one shown',run{latest='1.3.2',state=s}.shown==1)
print('failures: '..fails)
os.exit(fails)
