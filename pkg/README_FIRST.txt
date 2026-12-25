Su-25A Phone Nav 1.2.0 | Silencer1253

1.2.0 使用速览

升级前先关闭 DCS，备份自定义的 phone_user.lua。用安装器装过旧版或测试版的用户，请先运行旧包的 Uninstall.cmd。完整解压新包，运行 Install.cmd，核对游戏目录和用户目录。手动安装请按《安装使用说明》第二节操作。

进入 Su-25A 座舱后按 Alt+C，点顶部引导卡打开菜单。默认使用 3D 手机、俯视地图、浅色主题、100% 亮度和 STRONG 摇晃。菜单改动仅在本次座舱中有效。

- 想看前方地形，点 MAP VIEW 切换到 2.5D。此时航迹朝上，ORIENTATION 显示 TRK LOCK。切回 TOP 恢复小箭头和之前的朝向。
- 夜航时先用 THEME 切到 DARK，再用 BRIGHTNESS 逐档调暗。最低档再按一次回到 100%。
- MOUNT SHAKE (G LOAD) 控制过载摇晃。若希望支架静止，选 OFF。3D 手机和绘制版均支持摇晃。
- 3D 玻璃随座舱光照反射。划痕、微尘和污渍在同一外表面，SCREEN OFF 熄屏后仍可见。点击屏幕唤醒。

要固定为斜视深色、40% 亮度，在 DCS 用户目录的 Mods/tech/SU25A_PHONE/phone_user.lua 中使用下例。已有文件请合并字段，只保留一个 return 表。旧配置中的 model = false 会启用绘制版，shake = "normal" 会覆盖新版默认强度。


return { model = true, view = "2.5d", theme = "dark", brightness = 4, shake = "strong" }


Quick start for 1.2.0

Close DCS before upgrading and back up your custom phone_user.lua. If you installed a previous release or beta with the installer, run its Uninstall.cmd first. Extract the entire new archive, run Install.cmd and check both the game and profile folders. For manual installation see User_Guide.html, section 2.

In the Su-25A cockpit press Alt+C and click the guidance card to open the menu. Defaults are the 3D phone, TOP, LIGHT, 100% brightness and STRONG shake. Menu changes last for the current cockpit session.

- Choose MAP VIEW for a tilted 2.5D map with a rear-view Su-25A. ORIENTATION shows TRK LOCK. Return to TOP for the small arrow and your previous orientation.
- For night flights choose THEME → DARK, then use BRIGHTNESS to dim the display. One more press at 6% returns to 100%.
- Set MOUNT SHAKE (G LOAD) to OFF for a steady mount. Both phone models support shake.
- Cockpit light reflects off the 3D glass. Scratches, dust and smudges share one outer surface and remain visible with SCREEN OFF. Tap the screen to wake it.

For a persistent tilted dark map at 40%, use this example in Mods/tech/SU25A_PHONE/phone_user.lua under your DCS profile. Merge fields into a single return table. Existing model = false selects the drawn phone and shake = "normal" overrides STRONG.


return { model = true, view = "2.5d", theme = "dark", brightness = 4, shake = "strong" }


[中文]
Flaming Cliffs Su-25A 的插件：瞄准具下方夹着一部 3D 模型手机（外壳、夹爪、支臂箍在瞄准具旁的照相枪镜筒上，有座舱光照，转头不穿帮），屏幕上是离线地形图导航 App（海陆、等高线、城镇、机场跑道、任务航线、本机箭头、到航点的距离和时间）。
功能：进入航向 CRS（航向线、偏航指示条、切入引导）；临时导航点（地图选点、DDM / DMS / MGRS 坐标输入、记下当前位置），直飞后可回到航线。

安装：先把整个 ZIP 全部解压，再双击 Install.cmd；不要在压缩软件里直接运行。Install.cmd、所有 PS1、SavedGames 和 DCSWorld 必须在同一层。安装器会列出检测到的 DCS 目录，回车即选第一项。
操作：不用绑键。进座舱后按 Alt+C 打开座舱点击模式，直接用鼠标点手机屏幕：右上角 ☰ 打开菜单，菜单或输入框打开时屏幕下方有 BACK（返回）和 OK 按钮。
按键（可选）：设置 → 控制 → Su-25 里搜索 “Su-25A Phone”，绑名字以 1—5 开头的五条（四个方向加 OK，一个四向帽加一个按钮）即可全程用按键；另有可选的数字键和快捷键。
和 RedK0d Clickable 等给 Su-25 加点击的 mod 不能同时生效（说明第十一节）。
不修改 Export.lua、autoexec.cfg、MissionScripting.lua，不需要 unsafe API；可与 F-15C DL、MiG-29S SA 插件同时安装（共用 Quaggles）。
完整说明：安装使用说明.html（另有 .md 和 .txt 版）；画面预览在 Preview 文件夹。

[English]
A mod for the Flaming Cliffs Su-25A: a 3D model smartphone (case, jaws and an arm clamped to the gun-camera tube next to the sight, lit by the cockpit lights; holds up under head tracking) below the ASP-17 sight, running an offline topographic map navigation app (sea and land, contour lines, towns, airfields and runways, mission route, ownship arrow, distance and time to the waypoint).
Functions: inbound course (CRS) with course line, deviation bar and intercept steering; temporary points (map cursor, DDM / DMS / MGRS coordinate entry, mark position), direct-to and back to the route.

Install: extract the WHOLE zip first, then double-click Install.cmd. The installer lists the DCS folders it finds; press Enter for the first one.
Controls: no bindings needed. In the cockpit press Alt+C for the clickable cockpit and click the phone screen: the menu button at the top right opens the menu; while a menu or a box is open, BACK and OK buttons sit at the bottom of the screen.
Keys (optional): Options > Controls > Su-25, search for "Su-25A Phone" and bind the five commands starting with 1-5 (four arrows and OK - a four-way hat and one button) to do everything with keys; digit keys and shortcuts are optional too.
Does not work together with mods that make the Su-25 clickable (RedK0d Clickable and the like; guide, section 11).
Does not touch Export.lua, autoexec.cfg or MissionScripting.lua and needs no unsafe API; can be installed together with F-15C DL and MiG-29S SA (shared Quaggles).
Full guide: User_Guide.html (also .md and .txt); previews in the Preview folder.
