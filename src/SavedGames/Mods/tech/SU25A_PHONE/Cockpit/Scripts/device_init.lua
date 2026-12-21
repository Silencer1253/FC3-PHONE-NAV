dofile(LockOn_Options.script_path.."devices.lua")
local aircraft=get_aircraft_type()
if aircraft=="Su-25" or aircraft=="Su-25A" then
    creators={[devices.SU25PHONE]={"avLuaDevice",LockOn_Options.script_path.."Systems/phone_device.lua"}}
    indicators={{"ccIndicator",LockOn_Options.script_path.."Indicator/phone_init.lua",devices.SU25PHONE}}
    -- 3D phone model (Shapes/SU25A_PHONE_MODEL.edm) as the shape of a main
    -- panel, as RedK0d's FC3 Clickable adds its click boxes; off with
    -- model = false in phone_user.lua. Only one plugin's main panel can be
    -- used for the Su-25, so the model and RedK0d's click boxes exclude each other.
    local opt=dofile(LockOn_Options.script_path.."options.lua")(LockOn_Options.script_path)
    if opt.model then
        MainPanel={"ccMainPanel",LockOn_Options.script_path.."mainpanel_init.lua",{}}
    end
end
