-- Shared by the cockpit device and the phone page. Lengths in millimetres on
-- the phone (multiplied by the phone scale when built); the screen centre is
-- 0,0 with x to the right and y up. Map frame: x = east, y = north.
local C={version="1.3.0"}

-- Phone and screen (portrait, a 6.7-inch phone in a black case).
C.screen={w=68,h=150,r=6.5}
C.status={y0=69,y1=75}                -- status bar
C.view={x0=-34,x1=34,y0=-49,y1=69}    -- map viewport
C.panel={y0=-75,y1=-49}               -- bottom bar: ETE, distance, ETA (ui.lua)
-- Guidance over the map (hud.lua, car-navigation style): the card at the top
-- (direction arrow, active point, track / bearing; the menu button at its
-- right), the speed disc at the top left with the altitude pill under it.
C.card={y0=50.5,y1=67.5}
C.menu_btn={x=27.3,y=59.0,r=4.3}
C.speed={x=-24.5,y=42.0,r=6.9}
C.alt={x=-21.9,y=30.6,w=22,h=6.4}
-- Tilted view: rear elevation, nose up, about 9.6 mm across.
-- Both views use the same compass ring (letters stay upright).
C.ownship={scale=0.665,ring=9.4}
C.tilt=math.rad(50)
C.foreshorten=math.cos(C.tilt)
C.view.h=C.view.y1-C.view.y0          -- 118 mm
C.view.cy=(C.view.y0+C.view.y1)/2     -- 10 mm
-- Ownship position on the screen: low in track-up (look ahead), centred in north-up.
C.anchor_track=C.view.y0+0.27*C.view.h
C.anchor_north=C.view.cy
C.anchor_tilt=C.view.y0+0.22*C.view.h

-- Zoom: kilometres shown over the viewport height.
C.zooms={2.5,5,10,20,40,80,160}
C.default_zoom=4
-- Tiles: half a viewport high, 32 x 32 cells (33 x 33 terrain samples).
C.tile_mm=C.view.h/2                  -- 59 mm on the screen at every zoom
C.cells=32
C.cell_mm=C.tile_mm/C.cells           -- 1.84 mm
-- Contour base interval per zoom (m); doubled/stepped up per tile when too dense.
C.contour_base={20,50,100,200,250,500,1000}
C.contour_steps={1,2,2.5,5,10,20,25,50,100,200}   -- multiples of 10 m used when stepping up
C.river_max_spacing=170               -- rivers only drawn with samples closer than this (m)
-- Grid: line spacing chosen so that 3-7 lines cross the viewport width.
C.grid_steps={250,500,1000,2000,5000,10000,20000,50000}

-- Work per cockpit update (s of Lua time) for map building.
C.budget=0.0025
C.update_dt=0.05

-- Element pools: page builds them, device fills them. Lengths and widths mm.
--  square: map-aligned water squares, side = size * cell (+overlap)
--  chord : fixed-length line (contours, shore)
--  vp    : variable-length line, class S covers lengths S..2S with two meshes
C.pools={
    {id="WQ",kind="square",sizes={1,2,4,8,16,32},counts={420,180,90,44,24,28},color="WATER"},
    {id="SH",kind="chord",length=2.6,width=0.42,count=360,color="SHORE",band=1.8,band_color="WATER"},
    {id="CT",kind="chord",length=2.6,width=0.20,count=900,color="CONTOUR"},
    {id="CI",kind="chord",length=2.6,width=0.40,count=220,color="CONTOUR_I"},
    {id="GR",kind="vp",classes={25,75},counts={8,64},width=0.16,color="GRID"},
    {id="RW",kind="vp",classes={0.6,1.8,5.4,16.2,48.6},counts={16,16,16,16,8},width=1.0,color="RUNWAY"},
    {id="RT",kind="vp",classes={1.5,4.5,13.5,40.5,121.5},counts={16,16,16,16,16},width=0.75,color="ROUTE"},
}
C.towns_max=140        -- town dots
C.town_labels=56       -- town name slots
C.fields_max=40        -- airfield symbols + names
C.wp_max=40            -- route waypoint markers
C.label_cell={25,9}    -- town label declutter cell (mm)
C.label_chars=18
C.user_points=9        -- temporary points (mark, map cursor, coordinates): U1..U9
C.cdi={half=16,x=4,y=-40.6}   -- course deviation bar: half width (mm), centre on the screen
C.cursor_step=1.2      -- map cursor step (mm on the screen; 4 steps per update when held long)
C.coord_slot=4.3       -- coordinate editor: width of a character slot (mm)
-- Menu (main menu and point menus): rows, row height and title bar (mm), the
-- top of the main menu and of the point menu on the screen (mm).
C.menu={rows=19,row=5.6,title=5.6,main_top=67.5,point_top=1.0}
-- Screen brightness: alpha of the black layer over the screen per level
-- (level 1 = full brightness), and the name the menu shows.
C.brightness={0,64,128,153,184,209,227,240}
C.brightness_names={"100%","75%","50%","40%","28%","18%","11%","6%"}
-- Holder shake under G load (Systems/shake.lua): the phone swings on its arm
-- about the clamp ring on the tube (C.phone.tube), a spring-damper per axis.
-- Angles in degrees; sag per g of load factor above 1 (pitch) and per g of
-- lateral load (roll, yaw); buffet kicks above buffet_from g and above
-- aoa_from degrees angle of attack. Speed buffet is an approximation:
-- ramp by IAS (km/h) or Mach, whichever is further into its range.
-- min_speed (m/s) rejects unreliable load and AoA readings at rest.
C.shake={hz=2.6,damping=0.14,sag_pitch=-0.32,sag_roll=0.9,sag_yaw=0.6,jerk=1.0,
    buffet_from=1.5,buffet_g=0.10,buffet_aoa=0.05,aoa_from=12,buffet_max=0.8,
    min_speed=15,ias_from=780,ias_full=900,mach_from=0.72,mach_full=0.82,buffet_speed=0.55,
    max_pitch=4.0,max_roll=2.5,max_yaw=2.0,
    levels={0,0.6,1.0,1.6},names={"OFF","LOW","NORMAL","STRONG"}}
-- 3D panel contract with tools/mount_edm.py. A 5 degree input gives
-- 4 mm of in-plane movement or 5 degrees of roll about the clamp.
C.mount={span=math.rad(5),travel=0.004,range=0.4,first_arg=1100}
function C.menu.row_y(i) return -C.menu.title-(i-0.5)*C.menu.row end

-- Clicks on the screen (3D model only): a grid of click boxes, phone mm
-- (screen centre 0, x right, y up). Column edges x, rows of cell mm down from
-- top; the boxes are the connectors SU25PHONE-CLICK-n of the model
-- (tools/build_phone_model.py, depth mm in front of the glass) and the
-- elements of clickabledata.lua (device command and panel argument
-- command + n, arg + n). The device turns a click into the key of what is
-- shown under it. Columns follow the keypad (edges at +-9.75) and the
-- buttons on the right (x 24..32.4).
C.click={x={-34,-9.75,9.75,23.5,34},top=67.5,cell=2.8,rows=42,depth=1.0,command=32600,arg=3000}
C.click.cols=#C.click.x-1
-- Touch buttons (3D model, drawn by modes.lua, read by the device): the
-- BACK / OK bar at the bottom of the map while a menu or a box is open (BACK
-- over the left column, OK over the two right ones; clicks below zone), and
-- the arrows of the map cursor (rows at y up and low; clicks in up_zone and
-- low_zone, each tap moves the cursor step cursor steps).
C.soft={y=-45.2,h=6.4,zone=-41.75}
C.dpad={up=-20.2,low=-27.6,h=6.6,up_zone={-24.9,-16.5},low_zone={-31.9,-24.9},step=4}
function C.click.centre(n)
    local K=C.click
    local col=(n-1)%K.cols+1
    local row=math.floor((n-1)/K.cols)+1
    local xs=K.edges and K.edges(row) or K.x
    return (xs[col]+xs[col+1])/2,K.top-(row-0.5)*K.cell,col,row
end

-- Colours (RGBA).
C.colors={
    PAPER={235,241,247,255}, WATER={168,212,241,255}, SHORE={70,144,196,255},
    CONTOUR={199,207,202,255}, CONTOUR_I={160,176,168,255}, GRID={192,207,223,255},
    RUNWAY={88,88,98,255}, ROUTE={214,32,44,255}, COURSE={196,38,186,255},
    TOWN={240,196,86,255}, TOWN_EDGE={176,128,40,255}, TOWN_TEXT={44,38,32,255},
    FIELD={150,40,140,255}, FIELD_TEXT={104,34,132,255},
    WP_FILL={255,255,255,255}, WP_TEXT={190,24,36,255},
    OWN={32,118,232,255}, OWN_EDGE={255,255,255,255}, TRACK={70,70,82,255},
    STATUS={10,10,12,255}, PANEL={30,31,35,255}, PANEL_BOX={22,128,76,255},
    WHITE={244,244,246,255}, LIGHT={176,178,184,255}, GREEN={118,222,148,255},
    AMBER={244,170,48,255}, RED={230,60,60,255}, BLACK={8,8,10,255},
    CASE={40,42,45,255}, CASE_EDGE={62,64,68,255}, BEZEL={7,7,9,255},
    CLAMP={74,76,80,255}, CLAMP_DARK={46,47,51,255}, MOUNT={40,41,45,255},
    BUTTON={250,250,250,255}, BUTTON_EDGE={160,160,168,255}, ICON={60,62,70,255},
    CAL={70,215,235,255}, CAL_MARK={235,215,60,255},
    USER={34,196,226,255}, USER_EDGE={12,64,84,255}, OBS={196,38,186,255},
    MODE_BG={14,16,20,226}, MODE_TITLE={120,220,240,255}, HILITE={60,210,240,255},
    CDI_BG={250,250,250,214}, CDI_DOT={60,62,70,255},
    KEY_BG={44,49,58,240},      -- keypad key
    KEY_HIT={60,210,240,150},   -- keypad key just used
    -- guidance card, speed disc, bottom bar (hud.lua, ui.lua)
    CARD={53,72,90,247}, CARD_BOX={24,150,88,255}, CARD_SUB={178,190,206,255}, CARD_BTN={62,70,86,255},
    SPEED={28,112,228,255}, BAR={250,250,252,255}, BAR_TEXT={20,22,28,255}, BAR_SUB={108,112,122,255},
    SHADOW={0,0,0,60},
    -- active leg (green ribbon) and its point
    GO={18,203,125,255}, GO_EDGE={17,119,89,255},
    -- ownship: Su-25A from above, compass ring
    PLANE={212,217,222,255}, PLANE_WING={192,199,206,255}, PLANE_DARK={118,126,136,255},
    PLANE_EDGE={32,36,44,255}, PLANE_HALO={255,255,255,225}, CANOPY={52,116,186,255},
    RING={58,62,72,200}, RING_FILL={40,105,155,54}, RING_N={224,40,40,255},
}
C.colors.SCALE={8,8,10,255}
-- Only elements using these tokens need a second material.
C.dark={
    PAPER={24,34,49}, WATER={11,24,39}, SHORE={53,113,156},
    CONTOUR={61,72,84}, CONTOUR_I={87,96,107}, GRID={52,65,83},
    RUNWAY={175,184,199}, ROUTE={81,226,153}, GO={22,211,132}, GO_EDGE={12,112,87},
    TOWN_TEXT={202,213,227}, FIELD={217,146,246}, FIELD_TEXT={233,193,255},
    WP_FILL={20,44,48}, WP_TEXT={186,255,212}, USER_EDGE={167,232,246},
    TRACK={176,201,222}, RING={209,224,239}, RING_FILL={31,88,125,105}, RING_N={255,101,100},
    BUTTON={33,47,67}, BUTTON_EDGE={73,95,122}, ICON={210,224,243},
    CARD={4,10,21,251}, CARD_BTN={43,61,82}, SPEED={107,188,255},
    BAR={28,40,57}, BAR_TEXT={231,239,250}, BAR_SUB={163,182,207}, SCALE={200,218,237},
    PLANE_HALO={9,18,28,210}, CANOPY={75,171,239},
}
-- 3D phone and holder (Indicator/body3d.lua). Millimetres in the phone frame:
-- x right, y up, z away from the pilot (0 = front glass, + = towards the
-- back). Every part is a stack of slices parallel to the screen, drawn from
-- the back to the front, so the case has a thickness and a raised lip and
-- the holder stands out of it when the head moves (TrackIR / VR).
C.phone={
    case={w=80,h=165,r=11},            -- case outline at its widest
    glass={w=74.5,h=159.5,r=9.5},      -- front glass (black border around the display)
    lip={w=73,h=158,r=8.6},            -- opening of the raised front lip of the case
    -- case slices {z, inset of the outline, shade}: back face, rounded back
    -- edge, straight wall, then the lip rings in front of the glass
    body={{9.5,3.6,.52},{9.1,2.5,.57},{8.6,1.6,.63},{8.0,0.9,.69},{7.3,0.4,.74},{6.5,0.12,.78},
        {5.5,0,.80},{4.5,0,.80},{3.5,0,.81},{2.5,0,.82},{1.5,0,.83},{0.5,0,.85}},
    rim={{-0.4,0.15,.90},{-0.8,0.45,.94},{-1.2,0.9,.98},{-1.5,1.6,1.0}},
    -- holder: vertical clamp with a spine behind the phone, jaws over the
    -- top and bottom edges, a ball joint and an arm to a clamp ring on the
    -- tube at the right of the ASP-17 sight head (as in BV1QG41157mD)
    jaw={w=32,h=8.8,lip=3.0,front=-2.9},
    spine={w=24,z0=9.8,z1=13.2},
    ball={x=6,y=95.6,z=11.6,r=5.6},
    -- tube (cockpit model, Cockpit_SU-25.edm): centre and radius in the phone
    -- frame at the default pose, direction of its axis
    tube={x=37.5,y=124.2,z=78.3,r=13.0,dir={0.988,-0.146,-0.042}},
    ring={w=12,r_in=13.6,r_out=17.0},
    arm={r=4.0,step=1.25},
    texture_shell="su25phone_shell.tga",
    -- planar texture mapping of the shell texture {x0, y_top, width, height}
    shell_map={-48,146,96,246},
    glass_map={-37.5,80,75,160},
    -- body brightness per ambient light level (device PH_LIGHT 0 day, 1 dusk, 2 night)
    light={1.0,0.55,0.22},
}
-- 3D phone local depths in mm, positive away from the pilot. The existing
-- black face of the EDM case is the backing. build_lens.py reads lens_z.
C.stack={
    backing_z=2.3992, display_z=1.3992, lens_z=-0.6008, dirt_z=-0.7008,
    dirt_alpha={1,20,36,54,74,96}, -- ambient darkness through direct sun
}
-- Drawn phone only (body3d.lua draws it, Systems/glass.lua drives it):
-- no baked reflection. A faint even sky reflection by day, fine scratches
-- that light up only in direct sun, and the sun's own reflection (sharp spot
-- with a soft halo) where the mirror angle from the eye puts it on the glass.
-- Each effect is a few stepped copies (alpha per level, level 0 = off).
C.glass_fx={
    veil={0,4,7,11},                       -- sky reflection, white
    scratch={0,30,55,85,120,165},          -- multiplies the scratch texture
    glare={0,45,85,135,195,255},           -- multiplies the glare sprite
    glare_r=36,                            -- glare sprite half size (mm)
    texture_scratch="su25phone_glass_scratch.tga",
    texture_glare="su25phone_glare.tga",
    -- default eye (connector head_cpt) in pose axes: x right, y up, z forward (m)
    eye={0,0.034,0.095},
    -- the pilot shades the glass: cones round the head and the chest as seen
    -- from the phone {drop below the eye (m), radius (deg)}
    shade={{0,13},{0.30,24}},
    -- sign of getRoll (1: positive = right wing down)
    roll_sign=1,
}

-- Parameter names shared by the page and the device.
--  pool piece: PH_<id><class>_<i>_<field>  (class omitted for chord pools)
function C.pname(id,cls,i,field) return "PH_"..id..(cls or "").."_"..i.."_"..field end
-- Independent records even when two aircraft share the D1 left-hand pose.
C.aircraft=get_aircraft_type and get_aircraft_type() or "Su-25"
C.shape="SU25A_PHONE_MODEL"
C.calibration="SU25A_PHONE_calibration.lua"
C.override="geometry_user.lua"
local function left_mount()
    return {x=-0.122,y=-0.072,z=0.600,roll=0,yaw=-18,pitch=8,scale=1}
end
local poses={["Su-27"]=left_mount(),["J-11A"]=left_mount(),["Su-33"]=left_mount()}
poses["Su-33"].x=-0.156 -- clear the HUD side lamps
poses["Su-25T"]=left_mount()
poses["Su-25T"].x=-0.119
poses["Su-25T"].y=-0.106
poses["Su-25T"].z=0.530
local fulcrum={["MiG-29A"]=true,["MiG-29G"]=true,["MiG-29S"]=true}
if fulcrum[C.aircraft] then
    poses[C.aircraft]=left_mount()
    poses[C.aircraft].z=0.480
end
C.pose=poses[C.aircraft]
if C.pose then
    -- Su-25A IAS/Mach thresholds fall inside normal fighter cruise.
    if C.aircraft~="Su-25T" then
        C.shake.buffet_speed=0
        C.shake.sonic_kick=0.65 -- degrees before gain
    end
    C.shape=fulcrum[C.aircraft] and "FC3_PHONE_MIG29" or C.aircraft=="Su-25T" and "FC3_PHONE_SU25T" or C.aircraft=="Su-33" and "FC3_PHONE_SU33" or "FC3_PHONE_LEFT"
    C.calibration="FC3_PHONE_"..C.aircraft.."_calibration.lua"
    C.override="geometry_"..C.aircraft.."_user.lua"
    C.phone.tube={x=0,y=0,z=36.1,r=13,dir={1,0,0}}
    C.menu_btn.y=42.3
    C.glass_fx.eye=fulcrum[C.aircraft] and {0,-0.00825238,0.04931428} or {0,-0.01319838,0.16324128}
    -- The circle reaches x=23. At the front of the box the D1 left
    -- eye projects its edge near x=22.08. Add margin in these rows only.
    local K=C.click
    local wide={K.x[1],K.x[2],K.x[3],21.8,K.x[5]}
    function K.edges(row)
        local cy=K.top-(row-0.5)*K.cell
        if math.abs(cy-C.menu_btn.y)<=C.menu_btn.r+K.cell/2 then return wide end
        return K.x
    end
end
return C
