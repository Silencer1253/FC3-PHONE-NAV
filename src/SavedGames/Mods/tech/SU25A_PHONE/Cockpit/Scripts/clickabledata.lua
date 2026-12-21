-- Clickable phone screen (3D model only: the boxes are the connectors
-- SU25PHONE-CLICK-n of the main panel model Shapes/SU25A_PHONE_MODEL.edm).
-- A grid of cfg.click boxes covers the screen; the device turns a click into
-- the key of what is shown under it: the menu button, zoom + / -, a menu row,
-- a keypad key, or OK on an open course / cursor / coordinate box.
dofile(LockOn_Options.script_path.."devices.lua")
local cfg=dofile(LockOn_Options.script_path.."config.lua")
cursor_mode={CUMODE_CLICKABLE=0,CUMODE_CLICKABLE_AND_CAMERA=1,CUMODE_CAMERA=2}
clickable_mode_initial_status=cursor_mode.CUMODE_CLICKABLE
use_pointer_name=true
local BTN=(type(class_type)=="table" and class_type.BTN) or 1
local K=cfg.click
elements={}
for n=1,K.cols*K.rows do
    elements["SU25PHONE-CLICK-"..n]={class={BTN},hint="Phone",device=devices.SU25PHONE,
        action={K.command+n},stop_action={},arg={K.arg+n},arg_value={1},arg_lim={{0,1}},
        updatable=true,use_release_message={false}}
end
