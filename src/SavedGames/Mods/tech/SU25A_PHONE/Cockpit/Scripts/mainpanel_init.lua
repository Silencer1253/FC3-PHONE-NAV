-- Main panel of the plugin: only the 3D phone model (no switches, no click
-- boxes). Positions in the model are cockpit-model axes, like the Su-25A
-- cockpit itself; it sits at the base pose of Indicator/phone_geometry.lua.
shape_name="SU25A_PHONE_MODEL"
local controllers=LoRegisterPanelControls()

-- EDM keys at -1, 0 and 1 represent -5, 0 and 5 degrees.
-- Keep the same radians as the indicator, without additional smoothing.
local span=math.rad(5)
local function shake_axis(name,arg)
    local gauge=CreateGauge("parameter")
    gauge.parameter_name=name
    gauge.arg_number=arg
    gauge.input={-span,0,span}
    gauge.output={-1,0,1}
end
shake_axis("PH_SHK_PITCH",0)
shake_axis("PH_SHK_ROLL",1)
shake_axis("PH_SHK_YAW",2)
need_to_be_closed=true
