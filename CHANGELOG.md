# Changelog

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
