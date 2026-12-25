# Su-25A Phone Nav 1.2.0 User Guide

Gives the Flaming Cliffs Su-25A cockpit in DCS World "the pilot's own phone": upright in a holder below the ASP-17 sight, running an offline topographic map navigation app, modelled on videos of Russian Su-25 pilots navigating with a phone in combat.

- **Aircraft**: the Flaming Cliffs Su-25A (FC3 bundle or the Su-25 on its own). Not the free Su-25T.
- **Version**: 1.2.0 (2026-12-25).
- **Controls**: click the phone screen with the mouse (press **Alt+C** in DCS for the clickable cockpit), or use keys; both can be mixed. **Key bindings are optional**: the mouse alone does everything (section 3).
- **Functions**: topographic map navigation (sea and land, contour lines, towns, airfields and runways, mission route, automatic waypoint sequencing), inbound course CRS (section 6), temporary points (map cursor, DDM / DMS / MGRS coordinate entry, mark present position; section 7).
- **Compatibility**: a Su-25 can use only one mod's cockpit main panel, so the 3D phone (with its clicks) and mods that make the Su-25 clickable (RedK0d Clickable, Clickable Cockpits Continued) do not work together; see section 11.


## Quick start for 1.2.0

**Close DCS before upgrading** and back up your custom `phone_user.lua`. If you installed a previous release or beta with the installer, run its `Uninstall.cmd` first. Extract the entire new archive, run `Install.cmd` and check both the game and profile folders. For manual installation see section 2.

In the Su-25A cockpit press **Alt+C** and click the guidance card to open the menu. Defaults are the 3D phone, TOP, LIGHT, 100% brightness and STRONG shake. Menu changes last for the current cockpit session.

- Choose **MAP VIEW** for a tilted **2.5D** map with a rear-view Su-25A. ORIENTATION shows TRK LOCK. Return to **TOP** for the small arrow and your previous orientation.
- For night flights choose **THEME** → **DARK**, then use **BRIGHTNESS** to dim the display. One more press at 6% returns to 100%.
- Set **MOUNT SHAKE (G LOAD)** to OFF for a steady mount. Both phone models support shake.
- Cockpit light reflects off the 3D glass. Scratches, dust and smudges share one outer surface and remain visible with SCREEN OFF. Tap the screen to wake it.

For a persistent tilted dark map at 40%, use this example in `Mods/tech/SU25A_PHONE/phone_user.lua` under your DCS profile. Merge fields into a single return table. Existing `model = false` selects the drawn phone and `shake = "normal"` overrides STRONG.

```lua
return { model = true, view = "2.5d", theme = "dark", brightness = 4, shake = "strong" }
```

The map preview uses simulated data. Older screenshots illustrate controls only.

![Su-25A Phone Nav 1.2](../docs/map_1.2.png)

## 1. What it shows

**The phone**: a phone in a black rubber case, upright right below the ASP-17 sight head (as in the video BV1QG41157mD). The phone is a 3D model:

- case, top and bottom jaws, ball-joint arm and the clamp ring on the gun-camera lens tube at the right of the sight are a 3D model (`Shapes/SU25A_PHONE_MODEL.edm`, textures in `Textures/Model`), solid from every angle when you move your head or lean in;
- DCS draws the model as part of the cockpit, with the cockpit lights, shadows and daylight; normal and roughness/metallic maps give the surface its look;
- DCS renders the glass reflections. Screen brightness and theme are independent.

There is also a "drawn phone": `model = false` in phone_user.lua (section 8). It is a stack of a few hundred thin slices (an 11 mm case with a raised rim and a black holder, worn textures 1024 x 2048); its position, angle and size can be adjusted in the cockpit and saved (section 4), but it cannot be clicked.

**The navigation app** (top to bottom):

| Area | Contents |
| --- | --- |
| Status bar | mission local time, GPS fix, signal bars, battery (runs down slowly during the flight, stops at 5%; decoration only) |
| Map | Coastlines, contours, towns, airfields, route and a compass ring around your aircraft |
| Top | Guidance card with target and steering data. Ground speed and altitude on the left, zoom and orientation on the right |
| Bottom | Time remaining (ETE), distance and estimated arrival time (ETA) |

**Map modes**: track up (default; ownship low on the screen, more map ahead) or north up (ownship centred). Seven zoom steps: the screen height covers 2.5 / 5 / 10 / 20 / 40 / 80 / 160 km; default 20 km.

**Waypoints**: the phone navigates on its own; it does not follow the Su-25A's navigation system. It starts with the first waypoint of the mission route (waypoint 1) and steps to the next one inside the capture circle (1.5 km or 6 seconds of flight, whichever is larger) or when the waypoint is passed; you can also step through them yourself (NEXT POINT / PREVIOUS POINT in the menu, or left / right keys). Waypoint numbers are those of the mission editor (the start is 0).

**Inbound course (CRS)**: give the active waypoint an inbound course (for example "into the IP on 270"): a magenta course line through the waypoint with arrows towards it, a deviation bar at the bottom (like an HSI course bar), the cross-track distance XTK in the navigation panel, and the large arrow steers you onto the course line at a sensible angle and then to the waypoint. See section 6.

**Temporary points**: for places off the route (a new target, a diversion field, a rendezvous): pick a point on the map with the cursor or type its coordinates (DDM, DMS or MGRS) and fly direct; or mark the present position. These points are U1-U9 (cyan diamonds), they can have an inbound course too, and you can go back to the route at any time. See section 7.

**Units**: metric by default (km, km/h, m); imperial (NM, kt, ft) in section 8.

## 2. Installation

### With the installer (recommended)

1. Right-click the ZIP > "Extract All" to a normal folder. Install.cmd, Install.ps1, PackageTools.ps1, SavedGames and DCSWorld must be side by side. Do not run it from inside the archive window.
2. Quit DCS and double-click `Install.cmd`.
3. The installer lists the DCS user folders (for example `C:\Users\you\Saved Games\DCS`) and game folders (for example `D:\DCS World`) it finds: Enter takes the first, a number another, or paste a full path.
4. It checks the package files, backs up the files it will replace, then copies the mod. `Installed Su-25A Phone Nav 1.2.0` means done.

The installer does **not** change Export.lua, autoexec.cfg or MissionScripting.lua and puts no hook into Scripts/Hooks; in the game folder it only adds the Quaggles input injector when it is missing (if you have the F-15C DL or MiG-29S SA mods it is already there and is left as it is).

Installing a later version: quit DCS, run the old package's Uninstall.cmd, then the new package's Install.cmd. Your key bindings and phone_user.lua are kept.

### Manual installation

| Package folder | Goes to |
| --- | --- |
| SavedGames/Mods/tech/SU25A_PHONE/ | DCS user folder/Mods/tech/ |
| SavedGames/InputCommands/Su-25A/ | DCS user folder/InputCommands/ |
| DCSWorld/Scripts/Hooks/QuagglesInputCommandInjector.lua | game folder/Scripts/Hooks/ (skip if already there) |

- The mod folder name `SU25A_PHONE` is a fixed path: do not rename it or nest it one level deeper.
- The input files must mirror the game's own Su-25A input files: the game's `Mods/aircraft/Su-25A/Input/su-25/keyboard/default.lua` matches this package's `InputCommands/Su-25A/Input/su-25/keyboard/default.lua` (joystick likewise). If DCS moves its folders, follow the same rule.
- If you already have your own default.lua there, merge only the 34 commands of this package's keyCommands (device 115, commands 32460-32477, 32482-32487 and digits 32490-32499; the four arrows also have hold events 32478-32481, OK a release event 32488).

## 3. Controls: mouse or keys

The phone can be used in two ways that do exactly the same; mix them as you like:

- **Mouse clicks**: no bindings needed, works as soon as you are in the cockpit (part 2).
- **Keys**: optional, for flying hands-on; a four-way hat and one button are enough (part 3).

Each time you enter the cockpit: phone shown, screen on, track up, 20 km, contour lines on, day brightness. While the phone is dark or put away, the first click or key press only wakes it.

### 1. The menu

Click the menu button (three lines) at the top right of the map, or tap the OK key:

| Menu row | Does |
| --- | --- |
| GO TO MAP POINT | opens the map cursor to pick a point and fly direct (section 7) |
| GO TO COORDINATES | enter coordinates to fly direct or save (section 7) |
| MARK PRESENT POSITION | saves the present position as a temporary point |
| NEXT POINT / PREVIOUS POINT | steps to the next / previous point (the menu stays open and shows the active point; shown when there are two or more points to choose) |
| COURSE (CRS) WP n | inbound course for the active waypoint; its course or OFF on the right (section 6) |
| CLEAR COURSE WP n | removes that course (when there is one) |
| BACK TO ROUTE | from a temporary point back to the route (when flying to a temporary point) |
| MAP VIEW | TOP or tilted 2.5D |
| ORIENTATION | Track up or north up in TOP only |
| THEME | LIGHT or DARK |
| CONTOUR LINES | contour lines on / off (the menu stays open) |
| BRIGHTNESS | 100% → 75% → 55% → 40% → 28% → 18% → 11% → 6% |
| MOUNT SHAKE (G LOAD) | OFF / LOW / NORMAL / STRONG |
| DIAG PAGE | the diagnostics page (section 10) |
| PHONE POSITION (CAL) | adjust the phone position (section 4; only with `model = false`) |
| RESET PHONE POSITION | default position (with `model = false` after an adjustment; asks for confirmation) |
| SCREEN OFF | screen off |
| HIDE PHONE | puts the phone away |

The map point, coordinates, MARK and course rows appear once the phone has a fix (green GPS dot in the status bar).

### 2. Mouse clicks

1. In the cockpit press **Alt+C** (the DCS default for clickable cockpit mode on / off); the mouse pointer appears.
2. Move it onto the phone screen: the hint "Phone" appears. Click.
3. Alt+C again turns the clickable mode off.

While a menu or any input box is open, two buttons sit at the bottom of the map (above the navigation panel): **BACK** on the left = back / cancel, green **OK** on the right = OK.

| On the screen | One click |
| --- | --- |
| Menu button at the top right of the map | opens the menu |
| + / - on the right | zoom in / out (map, cursor and boxes) |
| A menu row | selects and runs it (rows that ask for confirmation take two clicks); a click beside the menu closes it |
| **BACK** / **OK** at the bottom | BACK: closes the menu, cancels the course, leaves the cursor or the coordinates; OK: runs the selected menu row, sets the course, opens the cursor or coordinate menu (go direct, save ...) |
| The keypad below the course box | three digits set the course; < > = -1 / +1 degree |
| The keypad below the coordinates | 1-9, 0 type (2 4 6 8 give N W E S on a N/S or E/W character); < > move |
| The FORMAT line of the coordinate box | next format (DDM -> DMS -> MGRS) |
| The arrows below the map cursor | move the cursor one step (about 5 mm on the screen; finer when zoomed in) |
| An open course / cursor box (top of the screen) | same as OK |
| Anywhere on the DIAG page | back to the map |
| Phone dark or put away | wakes it |

Common tasks:

- **Direct to coordinates**: menu, GO TO COORDINATES, keypad (FORMAT to change the format), **OK**, GO DIRECT. **BACK** to give up.
- **A point on the map**: menu, GO TO MAP POINT, arrows and + / - onto the target, **OK**, GO DIRECT or SAVE AS NEW POINT. **BACK** leaves the cursor.
- **Inbound course**: menu, COURSE (CRS), three digits (e.g. 0 9 0), **OK**; **BACK** cancels and restores the course.
- **Another point**: menu, NEXT POINT / PREVIOUS POINT (click again to keep stepping), **BACK** closes the menu.
- **Back to the route**: menu, BACK TO ROUTE.

Clicks work with the 3D phone; with `model = false` (the drawn phone) use the keys.

### 3. Keys (optional)

Bind them if you want to use the phone hands-on instead of with the mouse. Options > Controls > Su-25, search for `Su-25A Phone` (or the category `Su-25A Phone`). The five commands whose names start with 1-5 are at the top; these five do everything:

| Command in the options | Suggested | Does |
| --- | --- | --- |
| Su-25A Phone: 1 Up | hat up | zoom in on the map; up in menus; change values |
| Su-25A Phone: 2 Down | hat down | zoom out on the map; down in menus; change values |
| Su-25A Phone: 3 Left | hat left | previous waypoint on the map; move the cursor; close a menu |
| Su-25A Phone: 4 Right | hat right | next waypoint on the map; move the cursor; take a menu row |
| Su-25A Phone: 5 OK | hat press or a button | **tap**: menu / select / confirm; **hold 0.6 s**: back / cancel |

One click of an arrow is one step; held, it repeats after 0.4 s and in some places speeds up after 1.5 s. In menus: up / down select, OK (or right) takes the row, hold OK (or left) closes.

**Digit keys** (optional): `Keypad 0` to `Keypad 9` type coordinates and courses directly. Bind them to the numeric keypad or to number keys with a modifier (the Su-25A already uses the plain number keys for its navigation and weapon modes). On a N/S or E/W character, `Keypad 2 (N)`, `4 (W)`, `6 (E)` and `8 (S)` give those letters, as on a UFC.

**Shortcuts** (optional; they do what the menu does):

| Command in the options | Does |
| --- | --- |
| Back (same as holding OK) | back / cancel |
| Zoom in / Zoom out | zoom |
| Next point / Previous point | change the active point (between temporary points when flying to one) |
| Track up / north up | map orientation |
| Shortcut - CRS inbound course | opens the course box |
| Shortcut - map cursor | opens / closes the map cursor |
| Shortcut - coordinates / next format | opens the coordinate editor; next format when it is open |
| Shortcut - MARK position | marks the present position (the cursor position in cursor mode) |
| Show / hide phone, Screen on / off, Brightness, Contour lines on / off, Page MAP / DIAG | as named |
| CAL align mode / CAL next item / CAL save / CAL reset offsets | the position keys (only with `model = false`; with the 3D phone CAL align mode just shows 3D MODEL: POSITION FIXED) |

## 4. The phone position

The position is measured from the game's Su-25A cockpit model (`Mods/aircraft/Su-25A/Cockpit/Shape/Cockpit_Su-25.EDM`): upright below the ASP-17 sight head, in front of the sight body, facing the default eye point (about 16 degrees off the screen normal), the back of the case about 12 mm clear of the sight body, the clamp ring on the lens tube of the gun camera at the right of the sight head. Move your head left / right, up / down and forward (TrackIR / VR): the phone, holder and arm stay fixed in the cockpit, and the side of the case shows its thickness.

- **The 3D phone (default) has a fixed position**: the model is made for it; the menu has no PHONE POSITION and the optional CAL keys do nothing (CAL align mode shows 3D MODEL: POSITION FIXED).
- For another position (for example if the phone covers something you need to see): `model = false` in phone_user.lua (section 8) gives the drawn phone, which you can move as below.
- After an adjustment (moved more than 3.5 mm, turned more than 1.6 degrees, or resized) the arm and the clamp ring hide, as they fit the default position only; the case and jaws stay. RESET PHONE POSITION in the menu brings back the default position and the arm.

How to adjust (`model = false`, with keys):

1. Tap OK for the menu and choose **PHONE POSITION (CAL)**. A cyan frame with yellow corner marks appears around the phone and the PHONE ALIGN panel in the middle of the screen.
2. **Tap OK** to step through the five items (the current one has a yellow frame); the **arrows** adjust:

| Item | Arrows | Step |
| --- | --- | --- |
| MOVE | left / right / up / down | 1 mm |
| SIZE | right / up = larger, left / down = smaller. The yellow corners show the new size at once; the phone itself changes size the next time you enter the cockpit (SIZE: RESTART MISSION TO APPLY; in single player Esc and restart the mission) | 1 % |
| DEPTH | up = further, down = closer (along the screen normal) | 1 mm |
| ROT | turn left / right (in the screen plane) | 0.5 degrees |
| TILT | up / down = pitch (top edge back / forward), left / right = yaw | 0.5 degrees |

3. **Hold OK** to save and leave (PHONE POSITION SET at the bottom of the screen).

The adjustment is saved in `DCS user folder/Config/SU25A_PHONE_calibration.lua`; delete it for the default position. RESET PHONE POSITION in the menu (OK twice) clears all offsets and the size. The optional CAL keys work as well.
Advanced (also only with `model = false`): create `DCS user folder/Mods/tech/SU25A_PHONE/geometry_user.lua`, for example `return {x=0.06, y=-0.26}` (fields as in Cockpit/Scripts/Indicator/phone_geometry.lua: metres and degrees, x right, y up, z forward); it applies the next time you enter the cockpit.

## 5. Reading the map

- **Sea and lakes**: light blue fill, dark blue shore. Rivers are drawn at 10 km zoom and closer (further out they are too thin).
- **Contour lines**: thin brown lines, every fifth one thicker. The interval follows the zoom: 20 m at 2.5 km ... 200 m at 20 km ... 1000 m at 160 km; in steep mountains it widens 5, 10 or 50 times. Contours and coastlines come from the DCS terrain itself and match the hills outside.
- **Grid**: light grey-violet kilometre grid (map grid north); its spacing follows the scale bar.
- **Towns**: yellow dots, names from the map's towns.lua (about 1700 in the Caucasus), thinned by screen position; more show when you zoom in.
- **Airfields**: magenta circle and name; dark grey lines are the real runways.
- **Route** A green guidance line connects your aircraft to the active waypoint.
- **Ownship** TOP uses a small arrow. 2.5D shows the Su-25A from above and behind. The dashed line extends your track.

The map is built in tiles around you; `LOADING MAP...` at the bottom of the screen means tiles are still being built, usually a few seconds (it depends on the speed of the DCS terrain interface; see the SAMPLE line of the DIAG page).

## 6. Inbound course (CRS)

An inbound course is "from which direction to reach the waypoint": the phone no longer just points at the waypoint but steers you onto a line through the waypoint along that course, then along the line to the waypoint. Use it to enter an IP in a set direction, for approaches, or to come in along a valley or river.

**Setting it**:

1. Open the menu and choose **COURSE (CRS) WP n** (n is the active waypoint). The INBOUND COURSE box appears at the top of the map. The first time, the course is your present bearing to the waypoint (whole degrees).
2. Enter the course (the magenta course line on the map turns with it):
    - **Mouse**: click three digits on the keypad below, for example 2 7 0; < > change it by 1 degree.
    - **Keys**: left / right change it by 1 degree, up / down by 10 (hold to repeat); with digit keys type three digits (the box shows CRS 2__, 27_); after two digits OK takes them (4 5 OK = 045).
3. **OK** sets it; **BACK** (or hold OK) cancels and restores the course as it was.
4. To remove a course: **CLEAR COURSE WP n** in the menu.

**In flight**:

- Map: a solid magenta line from the waypoint back along the inbound direction, V-shaped arrows on it pointing to the waypoint, a short dashed part beyond the waypoint
- Top guidance card: `CRS 270  XTK 1.2 km R` - XTK is your distance from the course line, R means you are right of it (looking along the course), L left.
- Deviation bar (the white bar below the map): the magenta needle shows on which side the course line is - fly towards the needle; centred means on the line. Full scale is 2.5 km beyond 15 km from the waypoint and 1 km inside (imperial 1 NM / 0.5 NM), shown at the right end of the bar; TO at the left end means before the waypoint, FR (red) past it.
- The large green arrow intercepts at up to 60 degrees when far off the line and flattens out as you get close, joining the line smoothly; distance, ETE and ETA stay straight-line values.

**Courses are remembered** per waypoint (for this flight). Step to other waypoints (NEXT POINT / PREVIOUS POINT or left / right) and set their courses in advance; each applies when that waypoint becomes active. A waypoint with a course is passed when you fly over it along the course (the bar goes from TO to FR) or enter the capture circle; if the course puts you on the FR side from the start, the waypoint is not skipped for that. Temporary points (U1-U9) can have courses too.

**Preset in the mission editor**: put `CRS` and three digits in the waypoint name, for example `IP CRS270` or `crs 095`; the phone sets that inbound course for the waypoint and does not show the CRS part of the name.

All bearings, tracks and courses are **true** by default. The Su-25A's instruments are magnetic; for magnetic values on the phone see `bearings = "magnetic"` in section 8.

## 7. Temporary points

Temporary points (user points) are for places that come up during the mission: a new target, a field for an emergency landing, a rendezvous, a place to avoid. Up to nine, U1-U9, cyan diamonds with names on the map; when all nine exist a new one replaces the oldest (not the one you are flying to). They last for this flight.

**1. Pick a point on the map** ("go to that place on the map")

1. Choose **GO TO MAP POINT** in the menu. A cross hair appears in the middle of the map, the map follows it and the ownship arrow moves off to the side; the MAP CURSOR box at the top shows bearing and distance from you, the coordinates (DDM and MGRS) and the name of a town, airfield, waypoint or temporary point under the cursor.
2. Move the cursor: click the arrows at the bottom of the screen (zoom with + / -), or use the arrow keys (held: continuous after 0.4 s, faster after 1.5 s).
3. **OK** opens the MAP POINT menu:
    - **GO DIRECT**: a temporary point at the cursor, flown direct (named after an airfield or town under the cursor); on an existing temporary point or route waypoint this row is **GO TO U3** / **GO TO WP 4** and flies to that point;
    - **SAVE AS NEW POINT**: saves it without flying there and returns to the cursor for the next one;
    - **ENTER COORDINATES**: the coordinate editor at the cursor position;
    - **BACK TO CURSOR**.
4. **BACK** (or hold OK) leaves the cursor.

**2. Enter coordinates** ("the target is at N42 10.5 E041 55.2" or "MGRS 37T GG 12345 67890")

1. Choose **GO TO COORDINATES** in the menu. The GO TO COORDINATES box shows your present position (or the cursor position when you came from the cursor); the map follows what you type.
2. A **UFC-like keypad** appears below the box (1-9, 0; 2 / 4 / 6 / 8 marked N / W / E / S); keys light up when used.
    - **Keypad clicks or digit keys**: each digit moves on to the next character, for example in DDM 4 2 1 0 5 0 0 gives N42 10.500; on an E/W character 6 (E) or 4 (W), on N/S 2 (N) or 8 (S). On the tens of minutes or seconds, 6-9 show 0-5 HERE. In MGRS usually only the 5 + 5 digits are needed (zone, band and square letters are filled in from your position). < > move.
    - **Arrow keys only**: left / right select the character (cyan box and underline), up / down change it: digits 0-9 (tens of minutes and seconds up to 5), N/S and E/W swap, MGRS band and square letters step through (column letters only those valid in the zone). Hold up / down to repeat.
    - MGRS letters change with up / down; a digit on a letter shows LETTER: UP / DOWN.
3. **Format**: click the **FORMAT** line; with keys, press left once more from the first character to select the FORMAT box, change with up / down, and right goes back to the characters. Formats: DDM (degrees, minutes with three decimals), DMS (degrees, minutes, seconds with one decimal), MGRS (zone, band, 100 km square, 5 + 5 digits); the position stays the same.
4. The box shows `-> BRG 095 23.4 km` (bearing and distance from you to the point) and the map cursor follows, so you can check it on the map. Invalid entries show `CHECK LATITUDE`, `CHECK 100 KM SQUARE`, `CHECK BAND` and the like, and the map stays at the last valid position.
5. **OK** opens a menu: **GO DIRECT** (temporary point COORD, flown direct), **SAVE AS NEW POINT** (saved; you stay in the editor for the next one - handy for storing several targets before take-off), **ADJUST ON MAP** (the map cursor at this point), **BACK TO EDITOR**. **BACK** (or hold OK) cancels.

The first format shown is set with `coord_format` (section 8); later in the same flight the editor opens in the format you used last.

**3. Mark the present position**: **MARK PRESENT POSITION** in the menu saves where you are as a temporary point (MARK) without changing the active point - to come back to a target you saw or where you were shot at.

**Flying to a temporary point**: the guidance card shows `U3 COORD` and the like; cyan text at the top of the map reads `DIRECT U3`. NEXT POINT / PREVIOUS POINT (or left / right) step between temporary points. A temporary point is never passed automatically: the phone keeps pointing at it when you get there (to orbit and search).

**Back to the route**: **BACK TO ROUTE** in the menu (or hold OK on the map) returns to the waypoint you were flying to when you left the route (`ROUTE WP 3` at the bottom of the screen).

## 8. Options: phone_user.lua

Create `DCS user folder/Mods/tech/SU25A_PHONE/phone_user.lua` (read as data only; code in it is not run and mistakes are ignored) with the settings you want:

```lua
return {
    view = "top",              -- "top" / "2.5d"
    theme = "light",           -- "light" / "dark"
    brightness = 1,            -- 1 = 100%, 8 = 6%
    shake = "strong",          -- "off" / "low" / "normal" / "strong"
    units = "imperial",        -- NM, kt, ft (default "metric")
    zoom = 3,                  -- zoom on entering the cockpit: 1-7 = 2.5/5/10/20/40/80/160 km, default 4
    north_up = true,           -- north up on entering the cockpit (default track up)
    contours = false,          -- no contour lines on entering the cockpit
    budget_ms = 2.5,           -- time per update for building the map (ms, 0.5-8); lower it if the game stutters
    clip = false,              -- see "Display problems" below
    after_posteffects = true,  -- see "Display problems" below
}
```

Settings apply when you enter a mission again; uninstalling keeps this file.

For CRS and temporary points:

```lua
return {
    coord_format = "MGRS",     -- first format of the coordinate editor: "DDM" (default), "DMS" or "MGRS"
    bearings = "magnetic",     -- tracks, bearings and courses magnetic (default "true")
}
```

About `bearings = "magnetic"`: the variation is the difference between the true and magnetic headings DCS gives the cockpit; it is used once the phone has confirmed that the difference really is the variation (after flying a while on a heading of 35-145 or 215-325 degrees, or after a turn of more than 30 degrees); until then values stay true. Then every value carries an M (`TRK 263M  BRG 270M`, `CRS 270M`), dcs.log has a line `magnetic variation +6.0 deg` and the DIAG page shows `VAR +6.0` at the end of the ALT line. If it keeps showing `VAR ?`, the phone stays true; you can send dcs.log to the author. `CRS270` in mission editor waypoint names is then read as magnetic too.

Appearance:

```lua
return {
    model = false,             -- the drawn phone instead of the 3D phone (CAL position adjustment; no mouse clicks)
    textures = false,          -- the drawn phone in plain colours; the glass reflection becomes a faint highlight
    night_body = false,        -- do not darken the drawn phone and the glass reflection at dusk and night
}
```

With the 3D phone, the case and holder are lit by the DCS cockpit lighting; `textures` and `night_body` only change the reflection on the screen glass.

**Display problems**:

- Map content (contour lines, route ...) shows outside the phone screen, or the map area is empty except for its background colour: `clip = false`. The stencil is then not used and the mod hides line pieces that touch the screen edge; a few lines are missing near the edge, but nothing is drawn outside.
- The whole phone is invisible: `model = false` and `after_posteffects = true` (drawn after post-processing, on top of the arms and the stick). If the phone shows but the map spills outside the screen, add `clip = false`.

## 9. Data sources and limits

- **Everything runs in cockpit Lua** (the 3D phone adds one model file and its textures): position and speed from the base data DCS gives cockpit devices, the route from the mission route, terrain, sea, lakes and rivers from the terrain module, airfields and runways from the terrain configuration, town names from the map's towns.lua (read as text, not run). No Export.lua, so server export settings do not matter and it works on multiplayer servers; no unsafe API either.
- **It is only a phone**: it is not connected to the Su-25A's navigation system and changes nothing about the aircraft. The phone's waypoint and the aircraft's own waypoint are independent; CRS and temporary points exist only on the phone and do not change the mission route.
- **Coordinates**: DCS latitude and longitude come from the cockpit's own conversion functions; MGRS and UTM are computed on WGS84 (including the Norway and Svalbard zone exceptions). DDM resolves 0.001 minute (about 2 m), DMS 0.1 second (about 3 m), MGRS 1 m.
- **The map is a vector map drawn from the DCS terrain**, not satellite imagery or a scanned chart; it has no roads, forests or railways (the terrain interface does not provide those lines).
- **Towns**: the Sinai map has no towns.lua and shows airfields and terrain only; for third-party maps it depends on the map's author.
- **Performance**: the map is rebuilt only when you reach a new area, change the zoom or toggle contour lines, with at most about 2.5 ms per update (adjustable); a normal update takes about 0.1-0.2 ms. dcs.log has a perf line every 60 s.
- Drawn in the cockpit with the DCS indicator stencil clipping the map to the screen, as the radar screens of the A-4E and other mods do.
- **3D phone** The display sits 1 mm above the backing, with 2 mm to the glass and another 0.1 mm to the surface marks. The mount, screen and click targets move together under load.
- **The drawn phone (`model = false`)**: DCS indicators draw flat shapes only, so case, holder and arm are a few hundred slices parallel to the screen, drawn back to front; thickness and holder stay right when you move your head (TrackIR / VR). Its two textures are TGA files in the Textures folder.
- **Lighting**: the 3D phone is lit and shadowed like the rest of the cockpit; the screen gives its own light. The drawn phone gets no cockpit light or shadow (fixed shading, light from above); its night darkening estimates the sun elevation without the mission date (cockpit scripts cannot read it): equinox sun, solar noon at 12:30 local time, so dusk may start an hour or two early or late; `night_body = false` turns it off.

## 10. DIAG page

DIAG PAGE in the menu (or the optional "Page MAP / DIAG" key) shows the diagnostics page (dark background, green title SU-25A PHONE DIAG); a click anywhere or OK returns to the map:

| Line | Meaning |
| --- | --- |
| MAP / ZOOM | terrain name, zoom |
| TERRAIN / CLIP | terrain module available; stencil clipping on / off; drawing pass GENERAL / AFTER |
| TOWNS / FIELDS / ROUTE | towns, airfields and route points read |
| TILES | map tiles built / waiting / failed |
| TILE / SAMPLE | average ms per tile; average microseconds per terrain sample |
| WQ SH CT CI GR RW RT TD TL FL WP | use / size of each element pool (water, shore, contours, index contours, grid, runways, route, town dots, town names, airfields, waypoints); !N counts items dropped because a pool was full |
| X Z / LAT LON | ownship map coordinates and latitude / longitude |
| GS TRK HDG / ALT AGL | ground speed, track, heading (within a few degrees of the track, true); altitude and height above ground; at the end TRUE or the variation VAR +6.0 / VAR ? (section 8) |
| WP | active point / number of points (or U1-U9), distance; USR number of temporary points; MODE 0 map, 1 course, 2 cursor, 3 coordinates, M when a menu is open |
| UPDATE / GRID | time of this update; grid spacing |
| G / LAT / AOA / SHAKE | Vertical and lateral load, angle of attack and shake setting. G ? indicates missing load data |
| UPDATES N (orange) | number parameters display correctly; if only this line shows and the rest is empty, send a screenshot and dcs.log to the author |

## 11. Troubleshooting

Search `DCS user folder/Logs/dcs.log` for `SU25PHONE`. Expected lines:

- `phone page v1.2.0 built: ... elements (3D model Shapes/SU25A_PHONE_MODEL.edm), pose 0.0450 -0.2280 0.5925 pitch 12.0 scale 1.00, ..., general, textures .../Textures/` (`(... body slices)` with `model = false`)
- `device initialized v1.2.0; Su-25 only; device=115 commands=32460-32499 and clicks 32601-32768; ...; coordinates DDM; bearings true; textures true; night body true; 3D model on (position fixed, CAL off)` (`holder arm shown` with `model = false`)
- `map data: terrain 'Caucasus' module ok, N airfields (M runways), N towns from ...towns.lua, N route points`
- then a `perf: ...` line every 60 s.

Common cases:

- **The mouse cannot click the phone**: press Alt+C for the clickable cockpit first; over the screen the pointer shows the hint "Phone". No hint: check that `Mods/tech/SU25A_PHONE/Shapes/SU25A_PHONE_MODEL.edm` is there, that phone_user.lua does not say `model = false` (the drawn phone is not clickable), and that no other mod makes the Su-25 clickable (next item). Hint shown but no reaction, or the wrong item reacts: send the author where you clicked and what happened, with dcs.log.
- **RedK0d Clickable or Clickable Cockpits Continued installed**: they also give the Su-25 a cockpit main panel (their click boxes); only one mod's main panel can be used, so either the 3D phone with its clicks or their clicks will be missing. To keep the clickable mod on the Su-25, set `model = false` and bind the keys (section 3), or switch the Su-25 off in that mod's options (RedK0d Clickable: Options > Special).
- **The game crashes to the desktop**: DCS leaves a `dcs.log-date-time.zip` with a crash report in the `Logs` folder; send the newest one to the author.
- **Crash on entering the cockpit**: try `model = false` in phone_user.lua; if that stops the crash, the 3D phone is involved: send the crash zip and dcs.log to the author.
- **A "#" in front of some text on the screen**: DCS treats text that looks like a plain number as a number; the phone adds "#" so that it still displays, and dcs.log has a `reads as a number` line. Nothing else is affected.
- **Only the screen, no case or holder (the screen floats in the air)**: DCS did not draw the 3D model. Search dcs.log for `SU25A_PHONE_MODEL`, `su25phone` and `mainpanel` and send those lines with the SU25PHONE lines to the author; `model = false` keeps the phone usable meanwhile.
- **No phone at all and no SU25PHONE in dcs.log**: check that `Mods/tech/SU25A_PHONE/entry.lua` is in the DCS user folder (not the game folder) and not nested one level too deep; check that you fly the Su-25A, not the Su-25T.
- **`phone page built` in the log but no phone visible**: with a mod that changes the cockpit model the phone may sit inside the sight (the position is measured on the standard cockpit). Set `model = false` and `after_posteffects = true` (section 8) and enter the mission again: the phone is drawn on top of everything; pull it out with CAL DEPTH (down = closer) and MOVE, save, and remove the `after_posteffects` line again if you like.
- **Case or holder white, pink, black or garbled**: a texture did not load. The 3D phone uses `su25phone_case*.dds` and `su25phone_mount*.dds` in `Textures/Model`, the drawn phone `su25phone_shell.tga`; search dcs.log for `su25phone` and send those lines with the SU25PHONE lines to the author; meanwhile use `model = false` (3D phone) or `textures = false` (drawn phone).
- **The drawn phone too bright at night or too dark by day**: `night_body = false`.
- **Map only background colour, or lines outside the screen**: `clip = false` (section 8).
- **No town names**: check the towns count and path in the `map data` line; the Sinai map has none.
- **`module MISSING` in `map data`**: the terrain module is not available and the map shows only the route, airfields and grid; send dcs.log to the author.
- **No Su-25A Phone commands in the options**: check that Quaggles is in the game folder's Scripts/Hooks (dcs.log should show `Quaggles.InputCommandInjector ... Successfully injected`) and the input file paths of section 2. Without bindings the mouse still does everything.
- **Keys do nothing**: check that you bound the five commands starting with 1-5 in the Su-25A Phone category. The map point, coordinates, MARK and course rows appear once the phone has a fix (green GPS dot). In CAL mode the arrows only move the phone, OK steps through the items, hold OK leaves.
- **Holding OK does not go back**: the OK key must send a release event (keyboard keys and joystick buttons do); with a device that sends only presses, bind the optional Back command, or click BACK on the screen.
- **An entered point does not match the F10 map**: send the author the coordinates you entered, the coordinates the F10 map shows for the same place and the two lines of the phone's MAP CURSOR box.
- **`update error` or `tile build failed`**: send those lines with the SU25PHONE lines around them to the author.

When you report a problem to the author, include all SU25PHONE lines of dcs.log and, if you can, a screenshot of the DIAG page.

## 12. Uninstall

Quit DCS, double-click Uninstall.cmd and choose the DCS user folder used for installing. The uninstaller removes the mod's files and input files, restores the files it replaced and removes folders it left empty.
The adjustment file `Config/SU25A_PHONE_calibration.lua` and your own phone_user.lua and geometry_user.lua are kept; delete them by hand if you like. Quaggles is shared and stays.

Manual uninstall: delete `Mods/tech/SU25A_PHONE` and `InputCommands/Su-25A` in the DCS user folder (if that folder holds other bindings of your own, remove only this mod's 34 commands).
