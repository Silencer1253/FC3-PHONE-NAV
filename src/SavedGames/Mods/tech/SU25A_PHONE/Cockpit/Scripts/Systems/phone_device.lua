-- Su-25A phone cockpit device (avLuaDevice, id 115). Everything comes from
-- the cockpit Lua itself - no Export.lua, no hooks: position and velocity from
-- get_base_data(), the flight plan from get_mission_route(), the map from the
-- terrain module and the map's towns.lua. 20 updates per second: the map
-- frame (pan, rotation), ownship, course lines and panel readouts; map tiles
-- are built in slices of a few milliseconds per update.
-- Screens of the NAV page (PH_MODE): 0 map, 1 course (CRS) of the active
-- point, 2 map cursor (the map is centred on a point moved with the arrow
-- keys), 3 coordinate editor (DDM / DMS / MGRS; the map follows the typed
-- point); the menu (PH_MENU_ON) lies over them. Five keys work it all.
local dev=GetSelf()
local lfs=require("lfs")
local root=lfs.writedir().."Mods/tech/SU25A_PHONE/"
local scripts=root.."Cockpit/Scripts/"
local cfg=dofile(scripts.."config.lua")
local opt=dofile(scripts.."options.lua")(scripts)
local calibration_path=lfs.writedir().."Config/"..cfg.calibration
-- The 3D model has a fixed base pose before holder shake.
-- no saved offsets or size, and the CAL page is not offered.
local geo,base_scale=dofile(scripts.."geometry.lua")(scripts,calibration_path,opt.model)
local mmk=geo.scale/1000                 -- element metres per phone millimetre
local clock=(os and os.clock) or function() return 0 end
local writes=0
local function log_info(message) if log and log.write then log.write("SU25PHONE",log.INFO,message) end end
-- DCS stores a parameter text that reads as a number ("279", "4", " 12",
-- "1e5", "nan" - anything tonumber() takes) as that number, and a "%s" text
-- element then reads the number as a string pointer and the game crashes
-- (0.5.0: the menu value "279" of COURSE (CRS)). Numbers are therefore shown
-- with numeric text elements ("%.0f", "%03.0f"); any other text that would
-- read as a number gets a "#" in front, and the first few are logged.
local fixed_texts=0
local function safe_text(name,v)
    if type(v)=="string" and tonumber(v)~=nil then
        fixed_texts=fixed_texts+1
        if fixed_texts<=5 then log_info(string.format("text '%s' for %s reads as a number, shown as '#%s'",v,name,v)) end
        return "#"..v
    end
    return v
end
-- Parameter handle that skips writes of an unchanged value (numbers or strings).
local function P(name)
    local h=get_param_handle(name)
    local last
    return {set=function(_,v,force) v=safe_text(name,v);if force or v~=last then last=v;writes=writes+1;h:set(v) end end,
        get=function() return h:get() end}
end
local W=dofile(scripts.."Systems/world.lua")(cfg,log_info)
local pools=dofile(scripts.."Systems/pools.lua")(cfg,P,mmk)
local tiles=dofile(scripts.."Systems/tiles.lua")(cfg,opt,pools,W,log_info,mmk,clock)
local nav=dofile(scripts.."Systems/nav.lua")(cfg,opt,P,W,mmk)
local keys=dofile(scripts.."Systems/keys.lua")()
local coords=dofile(scripts.."Systems/coords.lua")()
local cal=dofile(scripts.."Systems/calibration.lua")(P,calibration_path,
    {base=base_scale,built=geo.scale,w=cfg.phone.case.w,h=cfg.phone.case.h},log_info,opt.model)
-- Shared by the indicator and the animated main panel.
local shake=dofile(scripts.."Systems/shake.lua")(cfg,P,opt.model)
-- Light on the glass from the sun (sky reflection, scratches, sun reflection).
local glassfx=(not opt.model or opt.textures) and dofile(scripts.."Systems/glass.lua")(cfg,P,geo,mmk,opt.model)
local sun_now,sun_lat=nil,math.rad(43)

-- The five keys: the arrows (32472-32475, held 32478-32481) and OK (32482
-- pressed, 32488 released). Everything else is an optional shortcut; the
-- keypad digits 0-9 (32490-32499) type coordinates and courses directly.
local CMD={SHOW=32460,SCREEN=32461,ZOOM_IN=32462,ZOOM_OUT=32463,ORIENT=32464,WP_NEXT=32465,WP_PREV=32466,
    BRIGHT=32467,LAYERS=32468,PAGE=32469,CAL_MODE=32470,CAL_ITEM=32471,LEFT=32472,RIGHT=32473,
    UP=32474,DOWN=32475,CAL_SAVE=32476,CAL_RESET=32477,
    LEFT_HOLD=32478,RIGHT_HOLD=32479,UP_HOLD=32480,DOWN_HOLD=32481,
    OK=32482,BACK=32483,CRS=32484,CURSOR=32485,MARK=32486,COORD=32487,OK_UP=32488,
    K0=32490,K1=32491,K2=32492,K3=32493,K4=32494,K5=32495,K6=32496,K7=32497,K8=32498,K9=32499}
local KEYPAD={}
for d=0,9 do KEYPAD[CMD["K"..d]]=d end
local ARROW={[CMD.LEFT]=1,[CMD.RIGHT]=2,[CMD.UP]=3,[CMD.DOWN]=4}
local ARROW_HOLD={[CMD.LEFT_HOLD]=1,[CMD.RIGHT_HOLD]=2,[CMD.UP_HOLD]=3,[CMD.DOWN_HOLD]=4}

local p={tilt=P("PH_TILT"),dark=P("PH_DARK"),vis=P("PH_VIS"),page=P("PH_PAGE"),screen=P("PH_SCREEN"),dim=P("PH_DIM"),nup=P("PH_NUP"),one=P("PH_ONE"),
    anchor=P("PH_ANCHOR_Y"),rot=P("PH_MAP_ROT"),panx=P("PH_PAN_X"),pany=P("PH_PAN_Y"),arrow=P("PH_ARROW_ROT"),
    crs_on=P("PH_CRS_ON"),crs_x=P("PH_CRS_X"),crs_y=P("PH_CRS_Y"),crs_a=P("PH_CRS_A"),crs_l=P("PH_CRS_L"),
    awp_on=P("PH_AWP_ON"),awp_x=P("PH_AWP_X"),awp_y=P("PH_AWP_Y"),
    scale_l=P("PH_SCALE_L"),scale_s=P("PH_SCALE_S"),loading=P("PH_LOADING"),
    time=P("PH_TIME_S"),batt=P("PH_BATT_S"),bat_lvl=P("PH_BAT_LVL"),gps=P("PH_GPS"),
    light=P("PH_LIGHT"),mount_off=P("PH_MOUNT_OFF"),
    mode=P("PH_MODE"),cursor_on=P("PH_CURSOR_ON"),own_x=P("PH_OWN_X"),own_y=P("PH_OWN_Y"),own_off=P("PH_OWN_OFF"),
    obs_on=P("PH_OBS_ON"),obs_x=P("PH_OBS_X"),obs_y=P("PH_OBS_Y"),obs_a=P("PH_OBS_A"),obs_l=P("PH_OBS_L"),
    obs_stub=P("PH_OBS_STUB"),track_off=P("PH_TRACK_OFF"),
    crsm_t=P("PH_CRSM_T"),crsm_s=P("PH_CRSM_S"),
    cur1=P("PH_CUR1_S"),cur2=P("PH_CUR2_S"),cur3=P("PH_CUR3_S"),cur4=P("PH_CUR4_S"),
    ce_fmt=P("PH_CE_FMT_S"),ce_fmtd=P("PH_CE_FMTD_S"),ce_fsel=P("PH_CE_FSEL"),
    ce_hx=P("PH_CE_HX"),ce_hy=P("PH_CE_HY"),ce_msg=P("PH_CE_MSG_S"),
    toast_on=P("PH_TOAST_ON"),toast_s=P("PH_TOAST_S"),kp_on=P("PH_KP_ON"),kp_hl=P("PH_KP_HL"),
    soft_on=P("PH_SOFT_ON"),dpad_on=P("PH_DPAD_ON")}
-- Editor slots: a digit is a number (PH_CE_n_N, kind 1), any other character text (PH_CE_n_S, kind 0).
local ce_slot,ce_deg,ce_num,ce_kind={},{},{},{}
for n=1,28 do
    ce_slot[n]=P("PH_CE_"..n.."_S");ce_deg[n]=P("PH_CE_"..n.."_D")
    ce_num[n]=P("PH_CE_"..n.."_N");ce_kind[n]=P("PH_CE_"..n.."_K")
end
local up={}
for i=1,cfg.user_points do up[i]={on=P("PH_UP_"..i.."_ON"),x=P("PH_UP_"..i.."_X"),y=P("PH_UP_"..i.."_Y")} end
local diag={}
for i=1,16 do diag[i]=P("PH_D"..i.."_S") end
local diag_count=P("PH_D_COUNT")

local visible,screen_on,page,north_up,zoom,dim=true,true,1,opt.north_up,cfg.default_zoom,0
-- brightness: dim = level - 1 (cfg.brightness); OK on the menu row or the key: one step darker, then back to full
local BRIGHT=#cfg.brightness
local function bright_step() dim=(dim+1)%BRIGHT end
local mode=0                          -- 0 map, 1 course box, 2 map cursor, 3 coordinate editor
local cursor={x=0,z=0,on=false}       -- the map is centred on it while on
local editor,editor_from=nil,0        -- coordinate editor state, mode it was opened from
local coord_fmt=opt.coord_format
local toast_until=0                   -- end of the message on the screen (s of device time)
local magvar={ok=false,v=0,ref_h=nil,ref_v=nil}   -- magnetic variation (bearings="magnetic")
local crs_buf=""                      -- course digits typed so far (keypad)
local menu={on=false,kind=nil,title="",rows={},sel=1,confirm=nil}   -- main menu / point menu
local kp_until=0                      -- end of the keypad key flash (s of device time)
local sensors,loaded,counter=nil,false,0
local own={x=0,z=0,alt=0,gs=0,trk=0,hdg=0,ok=false}
local perf={t=0,n=0,max=0,next=nil}
local reported={}
local battery0=nil

local function acquire() local ok,v=pcall(get_base_data);sensors=ok and v or nil end
local function call(method)
    if not sensors or type(sensors[method])~="function" then return nil end
    local ok,a,b,c=pcall(sensors[method],sensors)
    if ok then return a,b,c end
end
local function num(v) return type(v)=="number" and v==v and math.abs(v)<1e9 end
local view={rot=0,panx=0,pany=0,ay=0,scale=1}
function view.reset()
    view.tilt=opt.view=="2.5d"
    view.dark=opt.theme=="dark"
    view.top_north=opt.north_up
    north_up=view.top_north and not view.tilt
    view.scale=view.tilt and cfg.foreshorten or 1
end
local function anchor_y() return (cursor.on and cfg.view.cy) or (north_up and cfg.anchor_north) or (view.tilt and cfg.anchor_tilt) or cfg.anchor_track end
local function refresh()
    local cal_on=cal.is_active()
    p.vis:set((visible or cal_on) and 1 or 0)
    p.page:set(cal_on and 2 or page)
    p.screen:set((screen_on or cal_on) and 1 or 0)
    p.dim:set(dim)
    p.tilt:set(view.tilt and 1 or 0)
    p.dark:set(view.dark and 1 or 0)
    p.nup:set(north_up and 1 or 0)
    p.anchor:set(anchor_y()*mmk)
    p.mode:set(mode)
    p.cursor_on:set(cursor.on and 1 or 0)
    -- the keypad: coordinate editor; with the 3D model (clicks) also the course box
    p.kp_on:set(((mode==3 or (mode==1 and opt.model)) and not menu.on) and 1 or 0)
    -- touch buttons (3D model): BACK / OK while a menu or a box is open, arrows of the map cursor
    local touch=opt.model and visible and screen_on and page==1 and not cal_on
    p.soft_on:set((touch and (menu.on or mode>=1)) and 1 or 0)
    p.dpad_on:set((touch and mode==2 and not menu.on) and 1 or 0)
end
local function toast(text,seconds)
    p.toast_s:set(text);p.toast_on:set(1)
    toast_until=counter*cfg.update_dt+(seconds or 3)
end
-- Clip off: hide map pieces that are not wholly inside the viewport.
local function inside(x,y,r)
    local u,v=x+view.panx,y+view.pany
    local c,s=math.cos(view.rot),math.sin(view.rot)
    local sx,sy=(u*c-v*s)/mmk,(u*s+v*c)*view.scale/mmk+view.ay
    local rm=r/mmk
    return sx-rm>=cfg.view.x0 and sx+rm<=cfg.view.x1 and sy-rm>=cfg.view.y0 and sy+rm<=cfg.view.y1
end
if not opt.clip then pools.set_culling(inside) end

local function centre() if cursor.on then return cursor.x,cursor.z end return own.x,own.z end
local function set_zoom(index)
    zoom=math.max(1,math.min(#cfg.zooms,index))
    if loaded then local cx,cz=centre();tiles.set_zoom(zoom,cx,cz) end
end

------------------------------------------------------------------ screens
-- The phone is worked with five keys: four arrows and OK (hold OK 0.6 s =
-- back; the optional BACK key does the same). On the map OK opens the menu,
-- up/down zoom and left/right step through the points. Every other key is an
-- optional shortcut. Screens (mode): 0 map, 1 course box, 2 map cursor,
-- 3 coordinate editor; a menu (the main menu, or the point menu of the
-- cursor and of the editor) lies over the screen it was opened from.
local function short(name,n) return W.clean(name or "",n or 8,true) end
-- What is under the map cursor (within 3.2 mm on the screen): a user point,
-- a route waypoint, an airfield or a town.
local function near(x,z)
    local _,_,k=tiles.zoom()
    if not k then return nil end
    local r=3.2/k
    local best,bd=nil,r*r
    local c,s=math.cos(view.rot),math.sin(view.rot)
    local function try(px,pz,item)
        local u,v=pz-z,px-x
        local d=(u*c-v*s)^2+((u*s+v*c)*view.scale)^2
        if d<bd then best,bd=item,d end
    end
    for i=1,cfg.user_points do local u=nav.user[i];if u then try(u.x,u.z,{kind="usr",i=i,name="U"..i}) end end
    if best then return best end
    for i=2,#W.route do local w=W.route[i];try(w.x,w.z,{kind="rte",i=i,name="WP "..(i-1)..(w.name and (" "..w.name) or "")}) end
    if best then return best end
    for _,f in ipairs(W.fields) do try(f.x,f.z,{kind="field",name=f.name}) end
    r=r/view.scale
    for _,t in ipairs(W.towns_in(x-r,z-r,x+r,z+r)) do try(t.x,t.z,{kind="town",name=t.name}) end
    return best
end
local update_handler                    -- picks what the arrows do (below)
local function set_mode(m) mode=m;update_handler() end
local function set_orient(n)
    if view.tilt then return end
    north_up=n
    view.top_north=n
end
function view.toggle()
    view.tilt=not view.tilt
    view.scale=view.tilt and cfg.foreshorten or 1
    north_up=not view.tilt and view.top_north
end
local function set_contours(on)
    tiles.contours=on
    if loaded then tiles.rebuild(centre()) end
end
local function bearing_text(x,z)
    local dx,dz=x-own.x,z-own.z
    return string.format("BRG %03d%s  %s",nav.show(math.atan2(dz,dx)),nav.unit(),nav.dist_text(math.sqrt(dx*dx+dz*dz)))
end

-- course box -------------------------------------------------------------
local crs_prev=nil                      -- {kind, i, v}: the course when the box opened (v false: none)
local function crs_text()
    local w=nav.current()
    if not w then return end
    p.crsm_t:set(("INBOUND COURSE  "..w.tag..(w.name and (" "..w.name) or "")):sub(1,34))
    if crs_buf~="" then p.crsm_s:set("CRS "..crs_buf..string.rep("_",3-#crs_buf))
    else p.crsm_s:set(w.crs_v and string.format("CRS %03d%s",w.crs_v,nav.unit()) or "CRS ---") end
end
-- Keypad: three digits set the course (a shorter entry is taken by OK).
local function crs_apply_buf()
    if crs_buf=="" then return end
    local v=tonumber(crs_buf)
    crs_buf=""
    if v>360 then toast("COURSE 000-360",1.5) else nav.set_crs(v%360) end
end
local function crs_digit(d)
    crs_buf=crs_buf..d
    if #crs_buf==3 then crs_apply_buf() end
    crs_text()
end
local function crs_nudge(d,n)
    local w=nav.current()
    if not w then return end
    crs_buf=""
    local v=w.crs_v or nav.show(math.atan2(w.z-own.z,w.x-own.x))
    if d==1 then v=v-n elseif d==2 then v=v+n elseif d==3 then v=v+10 else v=v-10 end
    nav.set_crs(v%360)
    crs_text()
end
local function crs_open()
    local w=nav.current()
    if not w then toast("NO ACTIVE POINT");return end
    crs_prev={kind=w.kind,i=w.i,v=w.crs_v or false}
    crs_buf=""
    if not w.crs_v then nav.set_crs(nav.show(math.atan2(w.z-own.z,w.x-own.x))) end
    cursor.on=false
    set_mode(1);crs_text()
end
local function crs_keep()
    crs_apply_buf()
    local w=nav.current()
    set_mode(0)
    if w and w.crs_v then toast(string.format("%s COURSE %03d%s",w.tag,w.crs_v,nav.unit())) end
end
local function crs_cancel()
    crs_buf=""
    local w=nav.current()
    if w and crs_prev and crs_prev.kind==w.kind and crs_prev.i==w.i then
        nav.set_crs(crs_prev.v or nil)
        toast(crs_prev.v and "COURSE UNCHANGED" or "NO COURSE")
    end
    set_mode(0)
end

-- map cursor -------------------------------------------------------------
local function cursor_nudge(d,n)
    local _,_,k=tiles.zoom()
    if not k then return end
    local mm=cfg.cursor_step*n
    local sx,sy=0,0
    if d==1 then sx=-mm elseif d==2 then sx=mm elseif d==3 then sy=mm else sy=-mm end
    sy=sy/view.scale -- inverse pitch at the fixed crosshair
    -- screen = R(rot) * map  ->  map = R(-rot) * screen (map x east, y north)
    local c,s=math.cos(view.rot),math.sin(view.rot)
    cursor.z=cursor.z+(c*sx+s*sy)/k
    cursor.x=cursor.x+(-s*sx+c*sy)/k
end
local function cursor_text()
    p.cur1:set(bearing_text(cursor.x,cursor.z))
    local lat,lon=W.to_geo(cursor.x,cursor.z)
    p.cur2:set(lat and coords.ddm_text(lat,lon) or "LAT/LON ?")
    p.cur3:set(lat and ("MGRS "..coords.mgrs_text(lat,lon)) or "")
    local n=near(cursor.x,cursor.z)
    p.cur4:set(n and ("AT "..n.name):sub(1,30) or "")
end
local function cursor_open(x,z)
    cursor.x,cursor.z,cursor.on=x or own.x,z or own.z,true
    set_mode(2);cursor_text()
end
local function cursor_close() cursor.on=false;set_mode(0) end

-- coordinate editor -------------------------------------------------------
-- The FORMAT field comes before the first character: left from the first
-- character (or right from the last) selects it, up/down change the format.
local fmt_sel=false
local function editor_msg()
    local lat,lon=coords.value(editor)
    if lat then
        local x,z=W.to_world(lat,lon)
        if x then
            cursor.x,cursor.z,cursor.on=x,z,true
            p.ce_msg:set("-> "..bearing_text(x,z))
        else p.ce_msg:set("NO COORDINATE CONVERSION") end
    else
        p.ce_msg:set("CHECK "..tostring(lon or "VALUE"))
    end
end
local function editor_show()
    local st=editor
    for line=1,2 do
        for col=1,14 do
            local n=(line-1)*14+col
            local ch=st.lines[line][col] or ""
            local digit=ch:match("^%d$")
            if digit then ce_num[n]:set(tonumber(digit));ce_kind[n]:set(1);ce_slot[n]:set("");ce_deg[n]:set(0)
            elseif ch=="o" then ce_kind[n]:set(0);ce_slot[n]:set("");ce_deg[n]:set(1)
            else ce_kind[n]:set(0);ce_slot[n]:set(ch);ce_deg[n]:set(0) end
        end
    end
    local line,col=coords.selected(st)
    p.ce_hx:set((-cfg.coord_slot*6.5+(col-1)*cfg.coord_slot)*mmk)
    p.ce_hy:set(((line==1) and 51.6 or 43.6)*mmk)
    p.ce_fsel:set(fmt_sel and 1 or 0)
    p.ce_fmt:set(st.fmt)
    p.ce_fmtd:set(st.fmt=="MGRS" and "ZONE BAND SQUARE" or "LAT / LON")
    editor_msg()
end
local function cycle_format(d)
    local i=1
    for k,f in ipairs(coords.formats) do if f==editor.fmt then i=k end end
    local st=coords.reformat(editor,coords.formats[(i-1+d)%#coords.formats+1])
    if st==editor then toast("CHECK "..tostring(select(2,coords.value(editor)) or "VALUE"));return end
    editor=st;coord_fmt=editor.fmt
end
-- Keypad on the screen: keys 1..9, 10 "<", 11 "0", 12 ">" light up when used.
local function flash(i)
    p.kp_hl:set(i)
    kp_until=counter*cfg.update_dt+0.25
end
local function coord_nudge(d,n)
    if d==1 then flash(10) elseif d==2 then flash(12) end
    if fmt_sel then
        if d==3 then cycle_format(1) elseif d==4 then cycle_format(-1)
        elseif d==2 then fmt_sel=false;editor.sel=1
        else fmt_sel=false;editor.sel=#editor.edit end
    elseif d==1 and editor.sel==1 then fmt_sel=true
    elseif d==2 and editor.sel==#editor.edit then fmt_sel=true
    elseif d==1 then coords.move(editor,-1) elseif d==2 then coords.move(editor,1)
    elseif d==3 then coords.change(editor,1) else coords.change(editor,-1) end
    editor_show()
end
local function editor_open()
    local x,z=centre()
    local lat,lon=W.to_geo(x,z)
    if not lat then toast("NO COORDINATE CONVERSION");return end
    editor_from=(mode==2) and 2 or 0
    editor=coords.editor(coord_fmt,lat,lon)
    fmt_sel=false
    cursor.on=true
    set_mode(3);editor_show()
end
local function editor_digit(d)
    flash(d==0 and 11 or d)
    if fmt_sel then toast("FORMAT: UP / DOWN",1.5);return end
    local ok,why=coords.type(editor,d)
    if not ok then toast(why,1.5) end
    editor_show()
end
-- World x, z of the typed text, or nil and the reason.
local function editor_point()
    local lat,lon=coords.value(editor)
    if not lat then return nil,lon end
    local x,z=W.to_world(lat,lon)
    if not x then return nil,"CONVERSION" end
    return x,z
end

-- points -----------------------------------------------------------------
local function go_user(i,text) nav.go_user(i);toast(text or ("DIRECT U"..i)) end
local function mark_present()
    if not own.ok then return end
    local i=nav.add_user(own.x,own.z,"MARK")
    toast("MARK U"..i.." SAVED")
end
local function save_cursor_point()
    local n=near(cursor.x,cursor.z)
    if n and n.kind=="usr" then toast(n.name.." ALREADY SAVED");return end
    local i=nav.add_user(cursor.x,cursor.z,n and short(n.name) or nil)
    toast("U"..i.." SAVED")
end
local function go_cursor_point()
    local n=near(cursor.x,cursor.z)
    if n and n.kind=="usr" then go_user(n.i)
    elseif n and n.kind=="rte" then nav.go_route(n.i);toast("DIRECT "..n.name)
    else
        local i=nav.add_user(cursor.x,cursor.z,n and short(n.name) or nil)
        go_user(i,"U"..i.." SET - DIRECT")
    end
    cursor_close()
end
local function resume_route()
    if not nav.resume_route() then return false end
    local w=nav.current()
    toast(w and ("ROUTE "..w.tag) or "ROUTE")
    return true
end
-- Points the arrows / NEXT POINT step through: route points 2..n, or the user points.
local function point_count()
    if nav.kind=="usr" then
        local n=0
        for i=1,cfg.user_points do if nav.user[i] then n=n+1 end end
        return n
    end
    return math.max(0,#W.route-1)
end
local function point_toast()
    local w=nav.current()
    toast(w and (w.tag..(w.name and (" "..w.name) or "")) or "NO ROUTE",1.5)
end

-- menu --------------------------------------------------------------------
-- One list for the main menu and the point menus: up/down select, OK or
-- right takes the row, left or hold OK closes. A row is {label, fn, value,
-- confirm}: with confirm the first OK only asks for a second one. A number
-- value (a course) is shown by its own numeric element (PH_MENU_i_N, kind 1).
local MR=cfg.menu.rows
local pm={on=P("PH_MENU_ON"),n=P("PH_MENU_N"),y=P("PH_MENU_Y"),hy=P("PH_MENU_HY"),t=P("PH_MENU_T_S"),s={},v={},num={},kind={}}
for i=1,MR do
    pm.s[i]=P("PH_MENU_"..i.."_S");pm.v[i]=P("PH_MENU_"..i.."_V")
    pm.num[i]=P("PH_MENU_"..i.."_N");pm.kind[i]=P("PH_MENU_"..i.."_K")
end
local function menu_show()
    pm.on:set(menu.on and 1 or 0)
    if not menu.on then return end
    pm.t:set(menu.title)
    pm.n:set(#menu.rows)
    pm.y:set(((menu.kind=="main") and cfg.menu.main_top or cfg.menu.point_top)*mmk)
    for i=1,MR do
        local r=menu.rows[i]
        local label,value="",""
        if r then
            label=(menu.confirm==i) and (r.confirm or "OK AGAIN TO CONFIRM") or r.label
            value=r.value or ""
        end
        pm.s[i]:set(label:sub(1,32))
        if type(value)=="number" then pm.num[i]:set(value);pm.kind[i]:set(1);pm.v[i]:set("")
        else pm.kind[i]:set(0);pm.v[i]:set(value) end
    end
    pm.hy:set(cfg.menu.row_y(menu.sel)*mmk)
end
local function menu_close()
    if not menu.on then return end
    menu.on,menu.confirm=false,nil
    menu_show();update_handler()
end
local function menu_open(kind,title,rows)
    menu.on,menu.kind,menu.title,menu.rows,menu.sel,menu.confirm=true,kind,title,rows,1,nil
    menu_show();update_handler()
end
local main_rows
local function menu_take()
    local r=menu.rows[menu.sel]
    if not r then return end
    if r.confirm and menu.confirm~=menu.sel then menu.confirm=menu.sel;menu_show();return end
    menu.confirm=nil
    r.fn()
    if menu.on then                     -- a setting row: the menu stays, with the new value
        if menu.kind=="main" then menu.rows=main_rows() end
        menu.sel=math.min(menu.sel,#menu.rows)
        menu_show()
    end
end
local function menu_nudge(d,n)
    local count=#menu.rows
    if count==0 then return end
    if d==3 then menu.sel=(menu.sel-2)%count+1;menu.confirm=nil
    elseif d==4 then menu.sel=menu.sel%count+1;menu.confirm=nil
    elseif d==2 then menu_take();return
    else menu_close();return end
    menu_show()
end
main_rows=function()
    local rows={}
    local function add(label,fn,value,confirm) rows[#rows+1]={label=label,fn=fn,value=value,confirm=confirm} end
    if loaded and own.ok then
        add("GO TO MAP POINT",function() menu_close();cursor_open() end)
        add("GO TO COORDINATES",function() menu_close();editor_open() end)
        add("MARK PRESENT POSITION",function() menu_close();mark_present() end)
        local w=nav.current()
        if w and point_count()>=2 then           -- setting rows: the menu stays, showing the new point
            add("NEXT POINT",function() nav.step(1);point_toast() end,w.tag)
            add("PREVIOUS POINT",function() nav.step(-1);point_toast() end,w.tag)
        end
        if w then
            -- true course: a number (numeric element, "%03.0f"); magnetic: "279M" is text
            local value="OFF"
            if w.crs_v then value=(nav.unit()=="") and w.crs_v or string.format("%03d%s",w.crs_v,nav.unit()) end
            add("COURSE (CRS) "..w.tag,function() menu_close();crs_open() end,value)
            if w.crs_v then add("CLEAR COURSE "..w.tag,function() nav.set_crs(nil);menu_close();toast("COURSE CLEARED") end) end
        end
        if nav.kind=="usr" and #W.route>=2 then add("BACK TO ROUTE",function() menu_close();resume_route() end) end
    end
    add("MAP VIEW",view.toggle,view.tilt and "2.5D" or "TOP")
    add("ORIENTATION",function() set_orient(not north_up) end,view.tilt and "TRK LOCK" or (north_up and "NORTH UP" or "TRACK UP"))
    add("THEME",function() view.dark=not view.dark end,view.dark and "DARK" or "LIGHT")
    add("CONTOUR LINES",function() set_contours(not tiles.contours) end,tiles.contours and "ON" or "OFF")
    add("BRIGHTNESS (OK: DARKER)",function() bright_step() end,cfg.brightness_names[dim+1])
    add("MOUNT SHAKE",function()
        shake.cycle()
        log_info("mount shake "..cfg.shake.names[shake.level+1]..(opt.model and " (EDM planar)" or " (drawn)"))
    end,cfg.shake.names[shake.level+1])
    add("DIAG PAGE",function() menu_close();page=0;update_handler() end)
    if not opt.model then
    add("PHONE POSITION (CAL)",function() menu_close();cal.set_active(true);update_handler() end)
    end
    if not opt.model and not cal.is_default() then
        add("RESET PHONE POSITION",function() cal.reset();cal.save();menu_close();toast("PHONE POSITION RESET") end,nil,"OK AGAIN: RESET POSITION")
    end
    add("SCREEN OFF",function() menu_close();screen_on=false;update_handler() end)
    add("HIDE PHONE",function() menu_close();visible=false;update_handler() end)
    return rows
end
local function cursor_menu()
    local n=near(cursor.x,cursor.z)
    local rows={}
    local function add(label,fn) rows[#rows+1]={label=label,fn=fn} end
    if n and (n.kind=="usr" or n.kind=="rte") then
        add("GO TO "..n.name,function() menu_close();go_cursor_point() end)
    else
        add("GO DIRECT"..(n and (" "..short(n.name,12)) or ""),function() menu_close();go_cursor_point() end)
        add("SAVE AS NEW POINT",function() menu_close();save_cursor_point() end)
    end
    add("ENTER COORDINATES",function() menu_close();editor_open() end)
    add("BACK TO CURSOR",function() menu_close() end)
    menu_open("point","MAP POINT",rows)
end
local function editor_menu()
    local x,z=editor_point()
    if not x then toast("CHECK "..tostring(z or "VALUE"));return end
    local rows={}
    local function add(label,fn) rows[#rows+1]={label=label,fn=fn} end
    add("GO DIRECT",function()
        menu_close();coord_fmt=editor.fmt
        local i=nav.add_user(x,z,"COORD")
        go_user(i,"U"..i.." COORD - DIRECT")
        cursor_close()
    end)
    add("SAVE AS NEW POINT",function()
        menu_close();coord_fmt=editor.fmt
        local i=nav.add_user(x,z,"COORD")
        toast("U"..i.." SAVED")
    end)
    add("ADJUST ON MAP",function() menu_close();cursor_open(x,z) end)
    add("BACK TO EDITOR",function() menu_close() end)
    menu_open("point","COORDINATES",rows)
end

-- map screen and the arrow keys --------------------------------------------
local function map_nudge(d,n)
    if d==3 then set_zoom(zoom-1) elseif d==4 then set_zoom(zoom+1)
    elseif d==1 then nav.step(-1);point_toast() else nav.step(1);point_toast() end
end
local OPT_MAP={interval=0.35,fast=false}
local OPT_CRS={interval={0,0,0.2,0.2},fast={1.5,1.5,false,false}}
local OPT_EDIT={interval=0.15,fast=false}
local OPT_MENU={interval={1e9,1e9,0.18,0.18},fast=false}
update_handler=function()
    if cal.is_active() then keys.set_handler(cal.nudge)
    elseif not visible or not screen_on or page~=1 then keys.set_handler(nil)
    elseif menu.on then keys.set_handler(menu_nudge,OPT_MENU)
    elseif mode==1 then keys.set_handler(crs_nudge,OPT_CRS)
    elseif mode==2 then keys.set_handler(cursor_nudge)
    elseif mode==3 then keys.set_handler(coord_nudge,OPT_EDIT)
    else keys.set_handler(map_nudge,OPT_MAP) end
end

-- OK and back ---------------------------------------------------------------
-- A key pressed while the phone is hidden or its screen is off only wakes it.
local function wake()
    if not visible then visible=true;update_handler();return true end
    if not screen_on then screen_on=true;update_handler();return true end
    return false
end
local function press_ok()
    if wake() then return end
    if cal.is_active() then cal.next_item();return end
    if page~=1 then page=1;update_handler();return end
    if menu.on then menu_take();return end
    if mode==1 then crs_keep()
    elseif mode==2 then cursor_menu()
    elseif mode==3 then editor_menu()
    else menu_open("main","MENU",main_rows()) end
end
local function press_back()
    if wake() then return end
    if cal.is_active() then cal.set_active(false);update_handler();toast("PHONE POSITION SET");return end
    if page~=1 then page=1;update_handler();return end
    if menu.on then menu_close();return end
    if mode==1 then crs_cancel()
    elseif mode==2 then cursor_close()
    elseif mode==3 then if editor_from==2 then set_mode(2);cursor_text() else cursor_close() end
    else resume_route() end
end
-- Keypad digit: types into the coordinate editor or the course box.
local function press_digit(d)
    if wake() then return end
    if cal.is_active() or page~=1 or menu.on then return end
    if mode==3 then editor_digit(d)
    elseif mode==1 then crs_digit(d)
    else toast("KEYPAD: COORDINATES OR COURSE",1.5) end
end
-- Clicks on the screen (3D model; clickabledata.lua): cell n of cfg.click is
-- a point of the screen (phone mm), turned into the key of what is shown
-- there. A click on the hidden or dark phone only wakes it, as a key does.
local CK=cfg.click
local CLICKS=CK.cols*CK.rows
local BOX_BOTTOM={48.0,46.5,32.4}       -- course, cursor and coordinate boxes (modes.lua)
local SOFT,DPAD=cfg.soft,cfg.dpad
local function near(x,y,cx,cy) return math.abs(x-cx)<=5.6 and math.abs(y-cy)<=5.6 end
local function within(y,zone) return y>zone[1] and y<=zone[2] end
local function tap(n)
    local x,y=CK.centre(n)
    if wake() then return end
    if cal.is_active() then return end
    if page~=1 then press_ok();return end                   -- DIAG page: OK = back to the map
    -- BACK / OK bar (shown while a menu or a box is open): BACK left, OK right
    if (menu.on or mode>=1) and y<=SOFT.zone then
        if x<CK.x[2] then press_back() elseif x>CK.x[3] then press_ok() end
        return
    end
    if menu.on then
        local M=cfg.menu
        local top=(menu.kind=="main") and M.main_top or M.point_top
        local r=math.floor((top-M.title-y)/M.row)+1
        if math.abs(x)<=32 and y<=top-M.title and r>=1 and r<=#menu.rows then
            if menu.sel~=r then menu.sel=r;menu.confirm=nil end
            menu_take()                                    -- a row asking for confirmation takes a second click
        elseif not (math.abs(x)<=32 and y<=top and y>top-M.title) then
            menu_close()                                   -- a click beside the menu closes it
        end
        return
    end
    if (mode==3 or mode==1) and y<=-4 then                  -- keypad: 1 2 3 / 4 5 6 / 7 8 9 / < 0 >
        local col=(x<CK.x[2]) and 1 or ((x<CK.x[3]) and 2 or 3)
        local row=math.max(0,math.min(3,math.floor((-11-y)/8.9+0.5)))
        local i=row*3+col
        if i<=9 then press_digit(i) elseif i==11 then press_digit(0)
        else flash(i);keys.down(i==10 and 1 or 2) end
        return
    end
    if mode==2 then                                         -- cursor arrows: up / left down right
        local d=nil
        if within(y,DPAD.up_zone) then if x>=CK.x[2] and x<CK.x[3] then d=3 end
        elseif within(y,DPAD.low_zone) then d=(x<CK.x[2]) and 1 or ((x<CK.x[3]) and 4 or 2) end
        if d then cursor_nudge(d,DPAD.step);cursor_text();return end
    end
    if near(x,y,28.2,22.0) then set_zoom(zoom-1);return end  -- zoom + / - (every screen)
    if near(x,y,28.2,11.5) then set_zoom(zoom+1);return end
    if mode==3 and y>=56.3 and y<62.0 then                  -- the FORMAT field: next format
        fmt_sel=false;cycle_format(1);editor_show();return
    end
    if mode==1 or mode==2 then
        if math.abs(x)<=32 and y>=BOX_BOTTOM[mode] then press_ok() end   -- the course / cursor box: OK
        return
    end
    if mode==3 then return end                              -- the characters: the keys or the keypad
    -- Keep the card shortcut. Only the map owns the relocated button.
    local mb=cfg.menu_btn
    if y>=cfg.card.y0 or (CK.edges and x>=mb.x-mb.r and math.abs(y-mb.y)<=mb.r+CK.cell/2) then press_ok() end
end

-- OK: short press on release, hold 0.6 s = back (fired while still held).
local okkey={down=false,t=0,done=false}
local LONG=0.6
local function device_time() return counter*cfg.update_dt end
local function ok_tick()
    if okkey.down and not okkey.done and device_time()-okkey.t>=LONG-1e-9 then
        okkey.done=true
        press_back()
        return true
    end
end

-- Read-only test instrumentation. No mission coordinates or typed digits.
make_default_activity(cfg.update_dt)
function post_initialize()
    counter=0;loaded=false;perf.next=nil;reported={}
    visible,screen_on,page=true,true,1
    view.reset()
    dim=math.max(0,math.min(BRIGHT-1,(opt.brightness or 3)-1))
    shake.reset(opt.shake)
    mode,cursor.on,editor,coord_fmt,toast_until=0,false,nil,opt.coord_format,0
    menu.on,menu.confirm,crs_prev,fmt_sel,crs_buf,kp_until=false,nil,nil,false,"",0
    p.kp_hl:set(0)
    okkey.down,okkey.done=false,false
    magvar.ok,magvar.v,magvar.ref_h=false,0,nil
    p.toast_on:set(0);p.obs_on:set(0);p.own_off:set(0)
    for i=1,cfg.user_points do up[i].on:set(0) end
    zoom=math.max(1,math.min(#cfg.zooms,opt.zoom or cfg.default_zoom))
    tiles.contours=opt.contours
    p.one:set(1);p.loading:set(1);p.crs_on:set(0);p.awp_on:set(0);p.gps:set(0);p.light:set(0)
    p.time:set("--:--");p.batt:set("");p.scale_s:set("");p.scale_l:set(0)
    -- texts start empty (a parameter never written is the number 0)
    for _,h in ipairs({p.crsm_t,p.crsm_s,p.cur1,p.cur2,p.cur3,p.cur4,p.ce_fmt,p.ce_fmtd,p.ce_msg,p.toast_s,pm.t}) do h:set("") end
    for n=1,28 do ce_kind[n]:set(0);ce_slot[n]:set("");ce_deg[n]:set(0) end
    for i=1,MR do pm.kind[i]:set(0);pm.s[i]:set("");pm.v[i]:set("") end
    cal.initialize()
    menu_show()
    update_handler()
    refresh()
    acquire()
    for _,command in pairs(CMD) do dev:listen_command(command) end
    for n=1,CLICKS do dev:listen_command(CK.command+n) end
    p.mount_off:set(cal.at_base() and 0 or 1)
    log_info(string.format("device initialized v%s; aircraft=%s; device=115 commands=32460-32499 and clicks %d-%d; scale %.2f (base %.2f); clip %s; units %s; coordinates %s; bearings %s; textures %s; night body %s; %s",
        cfg.version,cfg.aircraft,CK.command+1,CK.command+CLICKS,geo.scale,base_scale,tostring(opt.clip),opt.units,opt.coord_format,opt.bearings,tostring(opt.textures),tostring(opt.night_body),
        opt.model and "3D model on (position fixed, CAL off)" or ("holder arm "..(cal.at_base() and "shown" or "hidden (CAL offsets)"))))
end

function SetCommand(command,value)
    if value<=0.5 then return end
    local direction=ARROW[command]
    if direction then
        if not wake() then keys.down(direction) end
        refresh();return
    end
    direction=ARROW_HOLD[command]
    if direction then keys.held(direction);refresh();return end
    if command==CMD.OK then okkey.down,okkey.t,okkey.done=true,device_time(),false;return end
    if KEYPAD[command] then press_digit(KEYPAD[command]);refresh();return end
    if command>CK.command and command<=CK.command+CLICKS then
        tap(command-CK.command)
        if menu.on and menu.kind=="main" then menu.rows=main_rows();menu.sel=math.min(menu.sel,#menu.rows);menu_show() end
        update_handler();refresh();return
    end
    if command==CMD.OK_UP then
        local tap=okkey.down and not okkey.done
        okkey.down=false
        if tap then press_ok() end
        refresh();return
    end
    -- optional shortcut keys
    local ready=loaded and own.ok and page==1 and not cal.is_active()
    if command==CMD.SHOW then visible=not visible
    elseif command==CMD.SCREEN then screen_on=not screen_on
    elseif command==CMD.ZOOM_IN then set_zoom(zoom-1)
    elseif command==CMD.ZOOM_OUT then set_zoom(zoom+1)
    elseif command==CMD.ORIENT then set_orient(not north_up)
    elseif command==CMD.WP_NEXT then nav.step(1);point_toast()
    elseif command==CMD.WP_PREV then nav.step(-1);point_toast()
    elseif command==CMD.BRIGHT then bright_step();toast("BRIGHTNESS "..cfg.brightness_names[dim+1],1.2)
    elseif command==CMD.LAYERS then set_contours(not tiles.contours)
    elseif command==CMD.PAGE then menu_close();page=(page==1) and 0 or 1;cursor.on=false;mode=0
    elseif command==CMD.CAL_MODE then
        if opt.model then toast("3D MODEL: POSITION FIXED");return end
        menu_close();cal.set_active(not cal.is_active());cursor.on=false;mode=0
        log_info("calibration mode="..tostring(cal.is_active()))
    elseif command==CMD.BACK then press_back()
    elseif command==CMD.CRS then
        if mode==1 then crs_keep() elseif ready then menu_close();crs_open() end
    elseif command==CMD.CURSOR then
        if mode==2 then menu_close();cursor_close()
        elseif mode==3 then menu_close();set_mode(2);cursor_text()
        elseif ready then menu_close();cursor_open() end
    elseif command==CMD.COORD then
        if mode==3 then menu_close();cycle_format(1);editor_show()
        elseif ready then menu_close();editor_open() end
    elseif command==CMD.MARK then
        if ready then if mode==2 then save_cursor_point() else mark_present() end end
    elseif command==CMD.CAL_ITEM then if cal.is_active() then cal.next_item() end
    elseif command==CMD.CAL_SAVE then if cal.is_active() then cal.save() end
    elseif command==CMD.CAL_RESET then if cal.is_active() then cal.reset() end
    end
    if menu.on and menu.kind=="main" then menu.rows=main_rows();menu.sel=math.min(menu.sel,#menu.rows);menu_show() end
    update_handler()
    refresh()
end

-- Magnetic variation (bearings="magnetic"): true heading minus the magnetic
-- heading of the base data. It is used only once the sign convention of
-- getMagneticHeading is proven: read the other way round (like getHeading)
-- the difference would be 2 x heading - variation, so a small difference
-- (<= 25 deg) on a heading 35..145 or 215..325 deg, or the same difference
-- (within 2 deg) on two headings 30..150 deg apart (not reciprocal: read the
-- other way round, 3 and 183 deg would agree), proves it. Until then, or if
-- it never is, the phone stays true (DIAG page: VAR ?).
local function wrap(a) return (a+math.pi)%(2*math.pi)-math.pi end
local function update_var()
    if opt.bearings~="magnetic" then return end
    local m=call("getMagneticHeading")
    if not num(m) then return end
    local v=wrap(own.hdg-m)
    if math.abs(v)>math.rad(25) then
        if not magvar.ok then magvar.ref_h=nil end
        return
    end
    if magvar.ok then magvar.v=magvar.v+0.05*wrap(v-magvar.v);return end
    local h=math.deg(own.hdg)%180
    local proven=h>=35 and h<=145
    local dh=magvar.ref_h and math.abs(wrap(own.hdg-magvar.ref_h))
    if not proven and dh and dh>=math.rad(30) and dh<=math.rad(150) then
        proven=math.abs(wrap(v-magvar.ref_v))<=math.rad(2)
    end
    if proven then
        magvar.ok,magvar.v=true,v
        log_info(string.format("magnetic variation %+.1f deg: bearings shown magnetic",math.deg(v)))
    elseif not magvar.ref_h or math.abs(wrap(own.hdg-magvar.ref_h))>=math.rad(30) then
        magvar.ref_h,magvar.ref_v=own.hdg,v
    end
end
local function weight_on_wheel(method)
    local v=call(method)
    return v==true or (num(v) and v>0)
end
local function read_own()
    local x,y,z=call("getSelfCoordinates")
    if not (num(x) and num(y) and num(z)) then own.ok=false;return false end
    local vx,vy,vz=call("getSelfVelocity")
    if not (num(vx) and num(vz)) then vx,vz=0,0 end
    own.x,own.alt,own.z=x,y,z
    own.gs=math.sqrt(vx*vx+vz*vz)
    -- Use motion over the ground, including dives. Wind alone cannot
    -- enable shake on a parked aircraft during sensor initialization.
    own.stationary=own.gs<cfg.shake.min_speed and (not num(vy) or math.abs(vy)<cfg.shake.min_speed)
    local h=call("getHeading")
    if num(h) then own.hdg=(-h)%(2*math.pi) end   -- getHeading turns the other way (A-4E-C nav.lua)
    own.trk=own.gs>15 and math.atan2(vz,vx)%(2*math.pi) or own.hdg
    -- load factor (g, 1 in level flight), lateral load (g), angle of attack (deg) for the holder shake
    local ny,nz,aoa=call("getVerticalAcceleration"),call("getLateralAcceleration"),call("getAngleOfAttack")
    own.g_ok=num(ny)
    own.ny=own.g_ok and math.max(-6,math.min(14,ny)) or 1
    own.nz=num(nz) and math.max(-4,math.min(4,nz)) or 0
    own.aoa=num(aoa) and math.max(-30,math.min(60,math.deg(aoa))) or 0
    local ias,mach=call("getIndicatedAirSpeed"),call("getMachNumber")
    own.ias=num(ias) and ias>=0 and ias or nil
    own.mach=num(mach) and mach>=0 and mach or nil
    own.wow=weight_on_wheel("getWOW_LeftMainLandingGear") or weight_on_wheel("getWOW_RightMainLandingGear")
        or weight_on_wheel("getWOW_NoseLandingGear")
    if glassfx then
        -- attitude for the light on the glass (radians; level if not given)
        local pt,rl=call("getPitch"),call("getRoll")
        own.pitch=num(pt) and pt or 0
        own.roll=num(rl) and rl or 0
    end
    own.ok=true
    update_var()
    nav.var,nav.mag=magvar.ok and magvar.v or 0,magvar.ok
    return true
end

local function scale_bar(k)
    local steps,unit
    if opt.units=="imperial" then
        steps={0.05,0.1,0.2,0.5,1,2,5,10,20,50};unit=1852
    else
        steps={0.05,0.1,0.2,0.5,1,2,5,10,20,50};unit=1000
    end
    local pick=steps[#steps]
    for _,s in ipairs(steps) do if s*unit*k>=10 then pick=s;break end end
    p.scale_l:set(pick*unit*k*mmk)
    local text
    if opt.units=="imperial" then text=(pick<1 and string.format("%.2g NM",pick) or string.format("%g NM",pick))
    elseif pick<1 then text=string.format("%.0f m",pick*1000) else text=string.format("%g km",pick) end
    p.scale_s:set(text)
end

-- Screen position (mm) of a map-frame point.
local function screen(mx,my)
    local u,v=mx+view.panx,my+view.pany
    local c,s=math.cos(view.rot),math.sin(view.rot)
    return (u*c-v*s)/mmk,(u*s+v*c)*view.scale/mmk+view.ay
end
local function in_view(sx,sy,m)
    return sx>=cfg.view.x0+m and sx<=cfg.view.x1-m and sy>=cfg.view.y0+m and sy<=cfg.view.y1-m
end
-- Part [t0, t1] (mm) of the ray (sx,sy) + t (ux,uy), t >= 0, inside the
-- viewport less a margin; nil if the ray misses it.
local function clip_ray(sx,sy,ux,uy,m)
    local t0,t1=0,1e9
    local function edge(pos,d,lo,hi)
        if math.abs(d)<1e-9 then return pos>=lo and pos<=hi end
        local a,b=(lo-pos)/d,(hi-pos)/d
        if a>b then a,b=b,a end
        if a>t0 then t0=a end
        if b<t1 then t1=b end
        return t0<=t1
    end
    if not edge(sx,ux,cfg.view.x0+m,cfg.view.x1-m) then return nil end
    if not edge(sy,uy,cfg.view.y0+m,cfg.view.y1-m) then return nil end
    return t0,t1
end
-- User point marker with its label to the right (labels stay upright).
local function marker_in_view(sx,sy)
    return sx>=cfg.view.x0+3 and sx<=cfg.view.x1-9 and sy>=cfg.view.y0+3 and sy<=cfg.view.y1-3
end
local function update_map()
    local zi,Z,k,e=tiles.zoom()
    local rot=north_up and 0 or own.trk
    local X,Y=tiles.X(own.z),tiles.Y(own.x)
    local CX,CY=X,Y
    if cursor.on then CX,CY=tiles.X(cursor.z),tiles.Y(cursor.x) end
    p.rot:set(rot);p.panx:set(-CX);p.pany:set(-CY)
    p.arrow:set(rot-own.trk)
    view.rot,view.panx,view.pany=rot,-CX,-CY
    view.ay=anchor_y()
    p.anchor:set(view.ay*mmk)
    -- ownship on the screen (at the anchor unless the map follows the cursor)
    local ox,oy=screen(X,Y)
    p.own_x:set(ox*mmk);p.own_y:set((oy-view.ay)*mmk/view.scale)
    local own_off=cursor.on and not opt.clip and not in_view(ox,oy,cfg.ownship.ring+1.8)
    p.own_off:set(own_off and 1 or 0)
    -- no stencil: the dashed track line (31 mm) must stay inside the viewport
    local track_off=false
    if not opt.clip and not own_off then
        local a=rot-own.trk
        local t0,t1=clip_ray(ox,oy,-math.sin(a),math.cos(a)*view.scale,0.6)
        track_off=not t0 or t0>0 or t1<31
    end
    p.track_off:set(track_off and 1 or 0)
    scale_bar(k)
    -- user points
    for i=1,cfg.user_points do
        local u=nav.user[i]
        if u then
            local ux,uy=tiles.X(u.z),tiles.Y(u.x)
            up[i].x:set(ux);up[i].y:set(uy)
            local sx,sy=screen(ux,uy)
            up[i].on:set((opt.clip or marker_in_view(sx,sy)) and 1 or 0)
        else up[i].on:set(0) end
    end
    -- inbound course line through the active point
    local cur=nav.current()
    if cur and cur.crs then
        local px,py=tiles.X(cur.z),tiles.Y(cur.x)
        local bx,by=-math.sin(cur.crs),-math.cos(cur.crs)      -- back along the course (map east, north)
        p.obs_a:set(-math.atan2(bx,by))
        local t0,len,on,stub=0,200,1,1
        if not opt.clip then
            -- no stencil: only the part inside the viewport (the line may start at its edge)
            local sx,sy=screen(px,py)
            local c,s=math.cos(rot),math.sin(rot)
            local a,b=clip_ray(sx,sy,bx*c-by*s,(bx*s+by*c)*view.scale,0.6)
            if a and b-a>2 then t0,len=a,b-a else on=0 end
            stub=(t0==0 and in_view(sx,sy,16)) and 1 or 0
        end
        p.obs_x:set(px+bx*t0*mmk);p.obs_y:set(py+by*t0*mmk)
        p.obs_l:set(len*mmk);p.obs_on:set(on);p.obs_stub:set(stub)
    else
        p.obs_on:set(0)
    end
    -- direct line to the active point (not with a course) and its ring
    local w=cur
    if w then
        local tx,ty=tiles.X(w.z),tiles.Y(w.x)
        local dx,dy=tx-X,ty-Y
        local len=math.sqrt(dx*dx+dy*dy)
        local lim=219*mmk
        if not opt.clip and len>0 then
            -- no stencil: stop the line at the viewport edge (screen space, mm)
            local c,s=math.cos(rot),math.sin(rot)
            local ux,uy=(dx*c-dy*s)/len,(dx*s+dy*c)*view.scale/len
            local ay=view.ay
            local t=1e9
            if ux>1e-6 then t=math.min(t,(cfg.view.x1-0.6)/ux) elseif ux<-1e-6 then t=math.min(t,(cfg.view.x0+0.6)/ux) end
            if uy>1e-6 then t=math.min(t,(cfg.view.y1-0.6-ay)/uy) elseif uy<-1e-6 then t=math.min(t,(cfg.view.y0+0.6-ay)/uy) end
            lim=math.max(0,t)*mmk
        end
        p.crs_x:set(X);p.crs_y:set(Y);p.crs_a:set(-math.atan2(dx,dy));p.crs_l:set(math.min(len,lim))
        p.crs_on:set((len>0.5*mmk and not w.crs and not (cursor.on and not opt.clip)) and 1 or 0)
        p.awp_x:set(tx);p.awp_y:set(ty);p.awp_on:set(1)
    else
        p.crs_on:set(0);p.awp_on:set(0)
    end
end

-- Ambient light for the case and holder (indicator elements are not lit by
-- the cockpit): 0 day, 1 dusk, 2 night from the sun elevation at the
-- aircraft. The mission date is not available to cockpit scripts, so the
-- sun is taken at the equinox with solar noon at 12:30 local time.
local light=0
local function ambient(now)
    if not opt.night_body or not own.ok then return 0 end
    local lat=math.rad(43)
    local ok,la=pcall(W.to_geo,own.x,own.z)
    if ok and num(la) then lat=math.rad(la) end
    local hour_angle=math.rad(((now/3600)%24-12.5)*15)
    local e=math.deg(math.asin(math.max(-1,math.min(1,math.cos(lat)*math.cos(hour_angle)))))
    if e>4 then return 0 elseif e>-5 then return 1 end
    return 2
end

local function status(now)
    p.time:set(nav.hhmm(now))
    light=ambient(now)
    p.light:set(light)
    -- a phone battery that runs down slowly during the flight
    local model=get_model_time and select(2,pcall(get_model_time)) or 0
    if type(model)~="number" then model=0 end
    if not battery0 then battery0=78+math.floor((now%997)/997*18) end
    local level=math.max(5,battery0-math.floor(model/210))
    p.batt:set(string.format("%d%%",level))
    p.bat_lvl:set(math.ceil(level/20))
    p.gps:set(own.ok and 1 or 0)
end

local function fill_diag(ms)
    local zi,Z=tiles.zoom()
    local done,pending=tiles.count()
    local st=tiles.stats
    local lat,lon=nil,nil
    if own.ok then lat,lon=W.to_geo(own.x,own.z) end
    local agl="?"
    if W.T and own.ok then
        local ok,h=pcall(W.T.GetHeight,own.x,own.z)
        if ok and num(h) then agl=string.format("%.0f",own.alt-h) end
    end
    local lines={
        string.format("MAP %s  ZOOM %s KM",W.name~="" and W.name:upper():sub(1,14) or "?",tostring(Z)),
        string.format("TERRAIN %s  CLIP %s  %s",W.T and "OK" or "NO",opt.clip and "ON" or "OFF",opt.after_posteffects and "AFTER" or "GENERAL"),
        string.format("TOWNS %d  FIELDS %d  ROUTE %d",#W.towns,#W.fields,#W.route),
        string.format("TILES %d DONE %d WAIT  FAIL %d",done,pending,st.failed),
        string.format("TILE %.1f MS  SAMPLE %.1f US",st.tiles_built>0 and st.tile_ms/st.tiles_built or 0,st.samples>0 and st.sample_ms*1000/st.samples or 0),
        pools.summary({"WQ","SH"}),
        pools.summary({"CT","CI"}),
        pools.summary({"GR","RW","RT"}),
        pools.summary({"TD","TL","FL","WP"}),
        own.ok and string.format("X %.0f  Z %.0f",own.x,own.z) or "NO POSITION",
        lat and string.format("LAT %.4f  LON %.4f",lat,lon) or "LAT/LON ?",
        string.format("GS %.0f  TRK %03.0f  HDG %03.0f",own.gs*3.6,math.deg(own.trk),math.deg(own.hdg)),
        string.format("ALT %.0f M  AGL %s M  %s",own.alt,agl,
            opt.bearings~="magnetic" and "TRUE" or (magvar.ok and string.format("VAR %+.1f",math.deg(magvar.v)) or "VAR ?")),
        (function()
            local cur=nav.current()
            local n=0
            for i=1,cfg.user_points do if nav.user[i] then n=n+1 end end
            local tag=cur and ((cur.kind=="rte") and string.format("WP %d/%d",cur.i-1,math.max(0,#W.route-1)) or cur.tag) or "NO POINT"
            return string.format("%s  %s  USR %d  MODE %d%s",tag,nav.wp_dist and nav.dist_text(nav.wp_dist) or "",n,mode,menu.on and "M" or "")
        end)(),
        opt.model and string.format("UPD %.2f  EDM GLASS",ms) or string.format("UPD %.2f L%d M%d SUN %+.0f LIT %.2f GL %.2f",ms,light,cal.at_base() and 1 or 0,
            glassfx.state.elev,glassfx.state.lit,glassfx.state.glare),
        string.format("G %s  LAT %.2f  AOA %.0f  SHAKE %s",own.g_ok and string.format("%.1f",own.ny) or "?",own.nz or 0,own.aoa or 0,
            cfg.shake.names[shake.level+1]),
    }
    for i=1,16 do diag[i]:set(lines[i] or "") end
    diag_count:set(counter)
end

local function step()
    counter=counter+1
    if counter%40==1 then acquire() end
    if not read_own() then p.gps:set(0);return end
    if not loaded then
        W.load(own.x,own.z)
        nav.init()
        loaded=true
        tiles.set_zoom(zoom,own.x,own.z)
    end
    local now=0
    if get_absolute_model_time then
        local ok,t=pcall(get_absolute_model_time)
        if ok and num(t) then now=t end
    end
    if glassfx then
        sun_now=now
        if counter%20==1 then
            local ok,la=pcall(W.to_geo,own.x,own.z)
            if ok and num(la) then sun_lat=math.rad(la) end
        end
    end
    local cx,cz=centre()
    tiles.update_set(cx,cz,north_up or cursor.on,view.tilt,own.trk)
    nav.update(own,now)
    update_map()
    if mode==2 then cursor_text() elseif mode==1 then crs_text() elseif mode==3 and counter%10==0 then editor_msg() end
    pools.cull()
    tiles.work(opt.budget_ms/1000)
    p.loading:set(tiles.pending() and 1 or 0)
    if counter%10==0 then status(now) end
end

function update()
    local c0=clock()
    local ok,err=pcall(step)
    if not ok and not reported.update then
        reported.update=true
        log_info("update error: "..tostring(err))
    end
    keys.tick(cfg.update_dt)
    if ok_tick() then refresh() end
    local ok_shake,err_shake=pcall(shake.update,cfg.update_dt,own,
        ok and visible and own.ok and not cal.is_active())
    if not ok_shake and not reported.shake then reported.shake=true;log_info("shake error: "..tostring(err_shake)) end
    if glassfx then
        local ok_glass,err_glass=pcall(glassfx.update,sun_now or 43200,sun_lat,own.hdg or 0,own.pitch or 0,own.roll or 0,
            cal.values().pitch,visible and own.ok and sun_now~=nil)
        if not ok_glass and not reported.glass then reported.glass=true;log_info("glass light error: "..tostring(err_glass)) end
    end
    p.mount_off:set(cal.at_base() and 0 or 1)
    if toast_until>0 and counter*cfg.update_dt>=toast_until then toast_until=0;p.toast_on:set(0) end
    if kp_until>0 and counter*cfg.update_dt>=kp_until then kp_until=0;p.kp_hl:set(0) end
    local spent=(clock()-c0)*1000
    perf.t,perf.n=perf.t+spent,perf.n+1
    if spent>perf.max then perf.max=spent end
    if page==0 and counter%5==0 then fill_diag(spent) end
    perf.next=perf.next or counter+1200
    if counter>=perf.next then
        local st=tiles.stats
        log_info(string.format("perf: %.2f ms per second (avg %.3f ms per update, max %.1f ms), %d parameter writes per second; tiles built %d (avg %.1f ms), sample %.1f us; pools: %s %s; refused %d",
            perf.t/60,perf.t/math.max(1,perf.n),perf.max,math.floor(writes/60+.5),st.tiles_built,
            st.tiles_built>0 and st.tile_ms/st.tiles_built or 0,st.samples>0 and st.sample_ms*1000/st.samples or 0,
            pools.summary({"WQ","SH","CT","CI"}),pools.summary({"GR","RW","RT","TD","TL","FL","WP"}),pools.total_fail()))
        perf.t,perf.n,perf.max,writes,perf.next=0,0,0,0,counter+1200
    end
end
need_to_be_closed=false
