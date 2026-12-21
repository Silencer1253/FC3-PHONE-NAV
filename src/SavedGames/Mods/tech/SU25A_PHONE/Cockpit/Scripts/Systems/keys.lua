-- The four arrow keys of the phone (left / right / up / down), shared by the
-- CAL page, the course (CRS) setting, the map cursor and the coordinate
-- editor. Each 'down' event is one step; while a key is held DCS sends
-- 'pressed' events: after `delay` s steps repeat every `interval` s (0 =
-- every update) and, if `fast` is set, become n = 4 steps after `fast` s.
-- interval and fast may also be tables {left, right, up, down}.
-- They stop as soon as the events stop arriving. After the handler changes
-- (a key opened another screen) a key still held does nothing until it is
-- pressed again, so the new screen does not start moving by itself.
return function()
local M={}
local GAP=0.15
local clock,press,blocked=0,{},{}
local handler,given,set=nil,nil,{delay=0.40,interval=0,fast=1.5}
-- fn(direction, n): direction 1 left, 2 right, 3 up, 4 down; n steps.
-- Setting the same handler with the same options table again changes nothing.
function M.set_handler(fn,options)
    if fn==handler and options==given then return end
    handler,given=fn,options
    set={delay=0.40,interval=0,fast=1.5}
    for k,v in pairs(options or {}) do set[k]=v end
    press={}
    blocked={true,true,true,true}
end
function M.handler() return handler end
local function step(direction,n) if handler then handler(direction,n) end end
function M.down(direction)
    blocked[direction]=false
    if not handler then return end
    local s=press[direction]
    -- a 'pressed' event can arrive just before the 'down' of the same press
    if s and s.by=="pressed" and clock-s.start<=0.06 then s.by="down";s.last=clock;return end
    press[direction]={start=clock,last=clock,rep=clock,by="down"}
    step(direction,1)
end
function M.held(direction)
    if not handler or blocked[direction] then return end
    local s=press[direction]
    if not s or clock-s.last>GAP then
        press[direction]={start=clock,last=clock,rep=clock,by="pressed"}
        step(direction,1)
        return
    end
    s.last=clock
    local held=clock-s.start
    local interval,fast=set.interval,set.fast
    if type(interval)=="table" then interval=interval[direction] end
    if type(fast)=="table" then fast=fast[direction] end
    if held>=set.delay and clock-s.rep>=interval-1e-9 and clock>s.rep then
        s.rep=clock
        step(direction,(fast and held>fast) and 4 or 1)
    end
end
function M.tick(dt) clock=clock+dt end
function M.reset() press={} end
return M
end
