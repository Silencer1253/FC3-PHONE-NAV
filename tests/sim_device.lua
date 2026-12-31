-- Runs the cockpit device in the synthetic world and dumps its parameters.
-- usage: lua5.1 sim_device.lua <out_params.json> <seconds> [command@second[:hold seconds] ...]
-- commands: show screen zoom+ zoom- orient next prev bright layers page cal item left right up down save reset
--           ok back crs cursor mark coord k0 .. k9 (keypad digits)
--           tap<x>/<y> (a click on the screen at x/y phone mm, e.g. tap28.2/61@3: menu button)
-- An arrow with ":<s>" is held: its 'pressed' command is sent every update for <s> seconds.
-- ok is released 0.1 s after the press, or after <s> seconds with ":<s>" (hold 0.6 s = back).
-- PH_TRACE=name,name,... prints those parameters once a second.
local S=dofile((os.getenv('PH_ROOT') or '..')..'/tests/stub_common.lua')
local world=assert(loadfile(S.ROOT..'/tests/world_stub.lua'))(S)
PARAMS={}
function get_aircraft_type() return os.getenv('PH_AIRCRAFT') or 'Su-25' end
local listened={}
-- PH_TEXT_CHECK=<file of "param s|n" lines from text_formats.py>: check every
-- write as DCS keeps it - a text that tonumber() takes becomes a number, and a
-- "%s" text element that gets a number crashes the game (0.5.0 menu "279").
local kinds=nil
if os.getenv('PH_TEXT_CHECK') then
    kinds={}
    for line in io.lines(os.getenv('PH_TEXT_CHECK')) do
        local n,k=line:match('^(%S+)%s+([sn])$')
        if n then kinds[n]=k end
    end
end
local text_bad,text_seen,text_writes,text_max={},{},0,{len=0}
function get_param_handle(name)
    return {set=function(_,v)
        if kinds then
            text_writes=text_writes+1
            local t=type(v)
            local kept=t
            if t=='string' and tonumber(v)~=nil then kept='number' end
            local k=kinds[name]
            local bad
            if t~='number' and t~='string' then bad='value of type '..t
            elseif k=='s' and kept=='number' then bad='CRASH: "%s" text gets a number ('..tostring(v)..')'
            elseif k=='n' and kept=='string' then bad='numeric element gets text "'..v..'"'
            elseif t=='number' and (v~=v or v==math.huge or v==-math.huge) then bad='number '..tostring(v) end
            if t=='string' and #v>text_max.len then text_max={len=#v,name=name,v=v} end
            if bad and not text_seen[name..bad] then
                text_seen[name..bad]=true
                text_bad[#text_bad+1]=string.format('t=%.2f %s: %s',world.t or 0,name,bad)
            end
        end
        PARAMS[name]=v
    end,get=function() return PARAMS[name] or 0 end}
end
function GetSelf() return {listen_command=function(_,c) listened[#listened+1]=c end} end
function make_default_activity(dt) assert(dt==0.05) end
dofile(S.WRITEDIR..'Mods/tech/SU25A_PHONE/Cockpit/Scripts/Systems/phone_device.lua')
post_initialize()
local cfg=dofile(S.WRITEDIR..'Mods/tech/SU25A_PHONE/Cockpit/Scripts/config.lua')
local CK=cfg.click
assert(#listened==39+CK.cols*CK.rows,'listened '..#listened)
-- a click at x/y phone mm: the cell of cfg.click under it
local function cell_at(x,y)
    local col
    for c=1,CK.cols do if x>=CK.x[c] and x<CK.x[c+1] then col=c end end
    local row=math.floor((CK.top-y)/CK.cell)+1
    assert(col and row>=1 and row<=CK.rows,'no click box at '..x..'/'..y)
    return (row-1)*CK.cols+col
end
local CMD={show=32460,screen=32461,['zoom+']=32462,['zoom-']=32463,orient=32464,next=32465,prev=32466,bright=32467,
    layers=32468,page=32469,cal=32470,item=32471,left=32472,right=32473,up=32474,down=32475,save=32476,reset=32477,
    ok=32482,back=32483,crs=32484,cursor=32485,mark=32486,coord=32487}
for d=0,9 do CMD['k'..d]=32490+d end
local OK_UP=32488
local HOLD={left=32478,right=32479,up=32480,down=32481}
for _,c in pairs(CMD) do local found=false;for _,l in ipairs(listened) do if l==c then found=true end end;assert(found,'not listened '..c) end
for _,c in pairs(HOLD) do local found=false;for _,l in ipairs(listened) do if l==c then found=true end end;assert(found,'not listened '..c) end
do local found=false;for _,l in ipairs(listened) do if l==OK_UP then found=true end end;assert(found,'not listened OK up') end
local out=arg[1] or S.ROOT..'/sim/params.json'
local seconds=tonumber(arg[2]) or 20
local schedule={}
for i=3,#arg do
    local tx,ty,tt=arg[i]:match('^tap([%-%d%.]+)/([%-%d%.]+)@([%d%.]+)$')
    if tx then
        schedule[#schedule+1]={t=tonumber(tt),cmd=CK.command+cell_at(tonumber(tx),tonumber(ty)),name='tap'}
    else
    local c,t,h=arg[i]:match('^([%w%+%-]+)@([%d%.]+):([%d%.]+)$')
    if not c then c,t=arg[i]:match('^([%w%+%-]+)@([%d%.]+)$') end
    assert(c and CMD[c],'bad command '..arg[i])
    assert(not h or HOLD[c] or c=='ok','only arrows and ok can be held: '..arg[i])
    schedule[#schedule+1]={t=tonumber(t),cmd=CMD[c],name=c,hold=h and tonumber(h),hcmd=HOLD[c]}
    end
end
-- PH_FUZZ=<seed>: random keys - presses, holds, OK taps and long presses, digits, shortcuts.
local fuzz=tonumber(os.getenv('PH_FUZZ') or '')
local fz={seed=fuzz or 1,ok_up=nil,hold=nil,hold_until=0,count=0}
local function frnd() fz.seed=(fz.seed*1103515245+12345)%2147483648;return fz.seed/2147483648 end
local FUZZ_KEYS={'left','right','up','down','left','right','up','down','ok','ok','ok','back','crs','cursor','mark','coord',
    'k0','k1','k2','k3','k4','k5','k6','k7','k8','k9','next','prev','zoom+','zoom-','orient','bright','layers','page'}
local function fuzz_step(t)
    if fz.ok_up and t>=fz.ok_up then SetCommand(OK_UP,1);fz.ok_up=nil end
    if fz.hold then if t<=fz.hold_until then SetCommand(HOLD[fz.hold],1) else fz.hold=nil end end
    if fz.ok_up or fz.hold or frnd()>0.12 then return end
    if frnd()<0.3 then SetCommand(CK.command+math.floor(frnd()*CK.cols*CK.rows)+1,1);fz.count=fz.count+1;return end
    local name=FUZZ_KEYS[math.floor(frnd()*#FUZZ_KEYS)+1]
    fz.count=fz.count+1
    SetCommand(CMD[name],1)
    if name=='ok' then fz.ok_up=t+((frnd()<0.25) and 0.8 or 0.1)
    elseif HOLD[name] and frnd()<0.2 then fz.hold=name;fz.hold_until=t+frnd()*2 end
end
local trace={}
for name in (os.getenv('PH_TRACE') or ''):gmatch('[^,]+') do trace[#trace+1]=name end
local t0=os.clock()
local slow=0
for n=1,math.floor(seconds*20+.5) do
    world.t=n*0.05
    for _,s in ipairs(schedule) do
        if not s.done and world.t>=s.t-1e-9 then s.done=true;SetCommand(s.cmd,1)
        elseif s.done and s.name=='ok' and not s.released and world.t>=s.t+(s.hold or 0.1)-1e-9 then
            s.released=true;SetCommand(OK_UP,1)
        elseif s.done and s.hold and s.hcmd and world.t<=s.t+s.hold+1e-9 then SetCommand(s.hcmd,1) end
    end
    if fuzz then fuzz_step(world.t) end
    local c0=os.clock()
    update()
    local dt=(os.clock()-c0)*1000
    if dt>slow then slow=dt end
    if #trace>0 and n%(tonumber(os.getenv("PH_TRACE_N") or 20))==0 then
        local t={}
        for _,name in ipairs(trace) do t[#t+1]=name..'='..tostring(PARAMS[name]) end
        print(string.format('T %5.1f %s',world.t,table.concat(t,' | ')))
    end
end
local spent=os.clock()-t0
for _,l in ipairs(S.logs) do print('LOG',l) end
print(string.format('simulated %.1f s in %.2f s CPU (%.2f ms per update, slowest %.1f ms); terrain calls %d',
    seconds,spent,spent*1000/(seconds*20),slow,world.calls()))
S.write(out,S.json(PARAMS))
if fuzz then print('FUZZ seed '..fuzz..': '..fz.count..' keys') end
if kinds then
    for i=1,math.min(#text_bad,30) do print('TEXTCHECK',text_bad[i]) end
    print(string.format('TEXTCHECK %s: %d writes, %d problems; longest text %d (%s "%s")',#text_bad==0 and 'PASS' or 'FAIL',
        text_writes,#text_bad,text_max.len,tostring(text_max.name),tostring(text_max.v)))
end
local count=0
for _ in pairs(PARAMS) do count=count+1 end
print('params '..count)
for _,k in ipairs({'PH_VIS','PH_PAGE','PH_LOADING','PH_TIME_S','PH_BATT_S','PH_WP_S','PH_DIST_S','PH_ETE_S','PH_GS_S','PH_ALT_S','PH_L3_S','PH_ETA_S','PH_SCALE_S','PH_MAP_ROT','PH_PAN_X','PH_PAN_Y','PH_LIGHT','PH_MOUNT_OFF',
    'PH_MODE','PH_CURSOR_ON','PH_CRSM_S','PH_CUR1_S','PH_CUR2_S','PH_CUR3_S','PH_CUR4_S','PH_CE_FMT_S','PH_CE_MSG_S','PH_TOAST_ON','PH_TOAST_S',
    'PH_OBS_ON','PH_OBS_A','PH_OBS_L','PH_CDI_ON','PH_CDI_X','PH_CDI_FROM','PH_CDI_S','PH_USR_ON','PH_USR_S','PH_CRS_ON','PH_OWN_X','PH_OWN_Y','PH_OWN_OFF',
    'PH_MENU_ON','PH_MENU_T_S','PH_MENU_N','PH_SCREEN','PH_CAL_ITEM','PH_CE_FSEL','PH_KP_ON','PH_KP_HL'}) do
    print(string.format('%-14s %s',k,tostring(PARAMS[k])))
end
local ce={}
for line=0,1 do
    local t={}
    for col=1,14 do
        local n=line*14+col
        local ch
        if PARAMS['PH_CE_'..n..'_K']==1 then ch=string.format('%.0f',PARAMS['PH_CE_'..n..'_N'] or -1)
        elseif PARAMS['PH_CE_'..n..'_D']==1 then ch='o'
        else ch=((PARAMS['PH_CE_'..n..'_S'] or '')=='' and '_' or PARAMS['PH_CE_'..n..'_S']) end
        t[#t+1]=ch
    end
    ce[#ce+1]=table.concat(t)
end
print('EDITOR '..ce[1]..' / '..ce[2])
if PARAMS['PH_MENU_ON']==1 then
    -- element metres per mm from the menu top (main menu 67.5 mm, point menu 1.0 mm)
    local mmk=(PARAMS['PH_MENU_Y'] or 0)/((PARAMS['PH_MENU_T_S']=='MENU') and 67.5 or 1.0)
    for i=1,(PARAMS['PH_MENU_N'] or 0) do
        print(string.format('MENU %2d %s %-30s %s',i,(math.abs((PARAMS['PH_MENU_HY'] or 0)-(-5.6-(i-0.5)*5.6)*mmk)<1e-6) and '>' or ' ',
            tostring(PARAMS['PH_MENU_'..i..'_S']),(PARAMS['PH_MENU_'..i..'_K']==1) and string.format('%03.0f',PARAMS['PH_MENU_'..i..'_N']) or tostring(PARAMS['PH_MENU_'..i..'_V'])))
    end
end
for i=1,9 do if PARAMS['PH_UP_'..i..'_ON'] then print(string.format('USER %d on=%s x=%.4f y=%.4f',i,tostring(PARAMS['PH_UP_'..i..'_ON']),PARAMS['PH_UP_'..i..'_X'] or 0,PARAMS['PH_UP_'..i..'_Y'] or 0)) end end
for i=1,16 do if PARAMS['PH_D'..i..'_S'] then print('DIAG',PARAMS['PH_D'..i..'_S']) end end
