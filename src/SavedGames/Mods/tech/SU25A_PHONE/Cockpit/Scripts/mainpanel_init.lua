-- Main panel of the plugin: only the 3D phone model (no switches, no click
-- boxes). Positions in the model are cockpit-model axes, like the Su-25A
-- cockpit itself; it sits at the base pose of Indicator/phone_geometry.lua.
shape_name="SU25A_PHONE_MODEL"
local controllers=LoRegisterPanelControls()
need_to_be_closed=true
