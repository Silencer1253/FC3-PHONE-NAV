dofile(LockOn_Options.script_path.."devices.lua")
local aircraft=get_aircraft_type()
if log and log.write then log.write("SU25PHONE",log.INFO,"FC3 device_init aircraft="..tostring(aircraft)) end
if aircraft=="Su-25" or aircraft=="Su-25A" or aircraft=="Su-27" or aircraft=="J-11A" or aircraft=="Su-33" or aircraft=="Su-25T"
    or aircraft=="MiG-29A" or aircraft=="MiG-29G" or aircraft=="MiG-29S" then
    creators=creators or {}
    indicators=indicators or {}
    creators[devices.SU25PHONE]={"avLuaDevice",LockOn_Options.script_path.."Systems/phone_device.lua"}
    indicators[#indicators+1]={"ccIndicator",LockOn_Options.script_path.."Indicator/phone_init.lua",devices.SU25PHONE}
    -- Airframe-specific 3D phone as the shape of a main
    -- panel, as RedK0d's FC3 Clickable adds its click boxes; off with
    -- model = false in phone_user.lua. Only one plugin's main panel can be
    -- used for the Su-25, so the model and RedK0d's click boxes exclude each other.
    local opt=dofile(LockOn_Options.script_path.."options.lua")(LockOn_Options.script_path)
    if opt.model then
        MainPanel={"ccMainPanel",LockOn_Options.script_path.."mainpanel_init.lua",{}}
    end
end
