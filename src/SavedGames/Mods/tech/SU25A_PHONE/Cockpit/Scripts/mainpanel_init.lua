-- Each phone EDM contains its own neutral pose and 168 click connectors.
local cfg=dofile(LockOn_Options.script_path.."config.lua")
shape_name=cfg.shape
if cfg.pose and log and log.write then
    log.write("SU25PHONE",log.INFO,"FC3 panel init aircraft="..cfg.aircraft.." shape="..shape_name)
end
local controllers=LoRegisterPanelControls()

-- Positive, linear gauges. Keep the zero pose inside the range and the
-- argument numbers outside the stock Su-25 cockpit's 0..1040 block.
local mount=cfg.mount
args_initial_state={}
phone_gauges={}
for i,axis in ipairs({"PITCH","ROLL","YAW"}) do
    local arg=mount.first_arg+i-1
    args_initial_state[arg]=0.5
    local gauge=CreateGauge("parameter")
    gauge.parameter_name="PH_MNT_"..axis
    gauge.arg_number=arg
    gauge.input={0,1}
    gauge.output={0,1}
    phone_gauges[arg]=gauge
end
need_to_be_closed=true
