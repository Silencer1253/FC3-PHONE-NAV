-- Su-25A phone: one COMMON indicator placed in the cockpit by the page itself
-- (set_origin_to_cockpit_shape). Purpose GENERAL draws it with the cockpit,
-- like the module screens that clip with the stencil; phone_user.lua
-- {after_posteffects=true} draws it after post-processing instead.
dofile(LockOn_Options.common_script_path.."devices_defs.lua")
local opt=dofile(LockOn_Options.script_path.."options.lua")(LockOn_Options.script_path)
indicator_type=indicator_types.COMMON
if opt.after_posteffects then purposes={render_purpose.GENERAL_AFTER_POSTEFFECTS}
else purposes={render_purpose.GENERAL} end
init_pageID=1
page_subsets={[1]=LockOn_Options.script_path.."Indicator/phone_page.lua"}
pages={[1]={1}}
