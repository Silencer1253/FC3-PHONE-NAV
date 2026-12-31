# Changelog

## 1.3.0 (2026-12-31)

The mod is now called FC3 Phone Nav.

- **Seven more aircraft** — Su-25T, Su-27, J-11A, Su-33 and the Flaming Cliffs MiG-29A, MiG-29G and MiG-29S. Each has its own phone position. The Su-25A keeps its original mount and position. The separate MiG-29 Fulcrum module is not supported.
- **New holder** — The added aircraft use a newly modelled black silicone strap holder with a turntable and short arm on the back. Four models fit the Su-27 / J-11A, Su-33, Su-25T and MiG-29 cockpits.
- **Menu button** — On the added aircraft the button sits just below the guidance card, clear of the strap. Clicking the card still opens the menu.
- **Mount shake** — The Su-25T shares the Su-25A's high-speed buffet. The six fighters have no continuous speed buffet: the phone jolts once when accelerating through Mach 1 and rearms below Mach 0.97. Load and angle of attack still move the mount on every aircraft.
- **Gentler defaults** — The phone now starts at 50% brightness instead of 100%, and mount shake at NORMAL instead of STRONG. The third brightness step is now 50% (was 55%). `brightness` and `shake` in `phone_user.lua` still take priority.
- **Keys** — Keyboard and joystick commands for every aircraft, under `FC3 Phone`. The Su-25A category is still `Su-25A Phone`, so existing bindings keep working.
- **Per-aircraft adjustment** — With `model = false`, position adjustments are saved separately for each aircraft. The drawn phone has no holder on the added aircraft.
- **Update check** — When DCS starts, the mod looks for a newer release on GitHub, at most once a day, and tells you if there is one. Nothing is downloaded automatically. `Check_Update.cmd` checks by hand, and `check_updates = false` in `phone_user.lua` turns the automatic check off.
- **Quaggles 1.1.1** — The bundled Input Command Injector is updated from 1.1.0. It recognises the current DCS input loader, so new installations no longer get a compatibility warning. An existing copy in the game folder is kept, and the installer tells you if its version differs.
- **Installer** — Stops without changing anything when it finds a custom input table, keeps tables that already contain the phone commands, and merges the original MiG-29S SA table automatically.

All eight aircraft have been flown in DCS.

Known limitations: the 2.5D map draws a Su-25A as ownship on every aircraft. In the Su-25T the phone may cover the top edge of a round gauge when you lean forward.

To upgrade, close DCS, back up `phone_user.lua`, run the previous package's `Uninstall.cmd`, then extract this package and run `Install.cmd`.

## 1.2.2 (2026-12-26)

- The 3D mount now moves parallel to the display. Pitch and yaw loads move it vertically and horizontally, and roll still turns it about the clamp. This keeps the black backing behind the display when the panel and indicator sample different frames.
- OFF now sends the model an explicit centered value. The 3D animation uses separate cockpit arguments and returns to neutral at both signal endpoints. The drawn phone keeps its original three rotations.
- Install the included EDM and cockpit scripts together. Close DCS, back up your settings, run the previous package's `Uninstall.cmd`, then extract this package and run `Install.cmd`.

## 1.2.1 (2026-12-25)

- TOP now shows the compass ring around the small arrow. The track line starts outside the ring in both views.
- The mount stays still when parked or on the wheels. In flight, indicated airspeed and Mach now drive simulated high-speed buffet alongside load and angle of attack.
- Selecting OFF resets all three axes immediately and clears spring motion. The 3D display uses the fixed model pose without the drawn phone's calibration transforms.

For an installer upgrade, close DCS, back up your settings, run the previous package's `Uninstall.cmd`, then extract this package and run `Install.cmd`.

## 1.2.0 (2026-12-25)



- **Map views** — Switch between TOP with a compact arrow and 2.5D with a rear-view Su-25A and compass ring. Tilted mode locks track up. TOP restores your previous orientation.
- **Navigation layout** — Read ground speed and altitude at the upper left, steering at the top, and time remaining, distance and ETA at the bottom.
- **Night flying** — Choose LIGHT or DARK and cycle through eight brightness levels down to 6%.
- **Mount and glass** — Three-axis mount motion responds to G load. Choose OFF, LOW, NORMAL or STRONG (default). The 3D lens reflects cockpit lighting, with smudges, dust and scratches on one outer layer.
- **Fixes** — Corrected a beta cockpit-entry crash caused by animation argument metadata, restored clipped areas of the tilted map and compass, and guarded terrain processing against invalid segments.

### Installation and upgrades

Requires the Flaming Cliffs Su-25A. The free Su-25T is unsupported. Close DCS and back up personal settings. For an installer-based upgrade, run the previous release or beta’s `Uninstall.cmd` first. Download the release asset `SU25A_PHONE_v1.2.0_Release.zip`, extract it fully and run `Install.cmd`. Press Alt+C in the cockpit and click the guidance card. Defaults are TOP and LIGHT. See `User_Guide.html` for persistent settings and compatibility.

## 1.1.1 (2026-12-24)

- Larger altitude text and pill under the speed disc.
- With the 3D model the menu now shows MOUNT SHAKE = 3D MODEL: OFF; OK on it explains that the shake needs `model = false` in phone_user.lua (an empty phone_user.lua keeps the 3D model and no shake).
- Map: guard in the contour/shore chord loop against non-finite or huge segments (cannot loop without end).
- To update an installed 1.1.0: run Uninstall.cmd, then Install.cmd of this package.

## 1.1.0 (2026-12-24)

- New layout in the style of a car navigation app: a guidance card at the top of the map (direction arrow, active point, track / bearing or course and cross-track, menu button), the ground speed in a disc at the top left with the altitude under it, and a light bottom bar with the time and distance to go (large) and the ETA. A tap on the card opens the menu. Larger text on the map, in the menu and in messages.
- Ownship: the Su-25A seen from above instead of the arrow, inside a compass ring (N E S W, N in red) that turns with the map; the active leg is drawn as a green ribbon. The separate compass button is gone; TRK UP / N UP is shown under the zoom buttons.
- Brightness: 8 levels (100 % down to 6 %) instead of 3; OK on the BRIGHTNESS row (or the brightness key) steps one level darker and wraps to full. Start level with `brightness = 1..8` in phone_user.lua.
- Holder shake under G load: the phone swings on its arm about the clamp ring (sag with the load factor, sideways with lateral load, ringing on load changes, buffet at high G or angle of attack); MOUNT SHAKE row in the menu (OFF / LOW / NORMAL / STRONG), `shake = "normal"` in phone_user.lua, G / lateral load / AoA on the DIAG page. Works with the drawn phone (`model = false`); the 3D model (SU25A_PHONE_MODEL.edm) has no animation arguments, so with it the phone stays still.
- To update an installed 1.0.0: run Uninstall.cmd, then Install.cmd of this package.

## 1.0.0 (2026-12-21)

First release.

- 3D smartphone below the ASP-17 sight of the Flaming Cliffs Su-25A: the author's own model and PBR textures (colour x AO, normal, roughness / metallic, 2048 x 2048), drawn by DCS as the mod's cockpit main panel, the clamp ring on the gun-camera lens tube; a drawn phone with adjustable position as an option (`model = false`).
- Offline topographic map app: sea, lakes, rivers and contour lines from the DCS terrain, kilometre grid, towns from the map's towns.lua, airfields with runways, mission route, ownship arrow and track line, compass, scale bar; track up / north up, 7 zoom steps (2.5-160 km).
- Navigation panel: direction arrow, distance, ETE, ground speed, altitude, track / bearing, ETA; automatic and manual waypoint sequencing; metric or imperial units.
- Inbound course (CRS) per waypoint: course line, deviation bar, cross-track distance, intercept steering; preset with `CRS270` in waypoint names; optional magnetic bearings.
- Temporary points U1-U9: map cursor, DDM / DMS / MGRS coordinate entry, mark present position, direct-to and back to the route.
- Mouse clicks on the screen (Alt+C, no key bindings needed): menu, BACK / OK buttons, keypad for course and coordinates, cursor arrows, coordinate format, zoom, next / previous point.
- Optional keys: five commands (four arrows and OK) do everything; optional keypad digits and shortcuts.
- Status bar, three brightness levels, screen off, DIAG page; options in phone_user.lua.
- CMD / PowerShell installer and uninstaller with file checks, backup and rollback.
