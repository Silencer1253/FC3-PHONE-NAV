FC3 Phone Nav 1.3.0  |  Silencer1253
请完整解压后操作 · 完整说明见 安装使用说明.html

支持 Su-25A、Su-25T、Su-27、J-11A、Su-33，以及 Flaming Cliffs 的 MiG-29A、MiG-29G、MiG-29S。
不支持独立模块 MiG-29 Fulcrum 和直升机。

安装
1. 退出 DCS，备份个人配置 phone_user.lua（如有）。用安装器装过旧版的，先运行旧包里的 Uninstall.cmd。
2. 完整解压本包，双击 Install.cmd。先选 Saved Games 里的 DCS 用户目录，再选游戏安装目录。
3. 进座舱按 Alt+C，点手机顶部的引导卡打开菜单。不用绑键。
4. 想用按键：在控制设置里选机型，搜索 FC3 Phone（Su-25A 搜索 Su-25A Phone）。

提示 Custom input table found
说明已有你自己的或其他插件的键位表，安装器没有改动任何文件。备份提示中的 default.lua，
把包内相同路径文件里 keyCommands 的手机命令原样追加到你的 keyCommands 中，再运行 Install.cmd。
键盘和摇杆分别检查，不要重复追加，也不要用本包的文件直接覆盖原表。
MiG-29S SA 插件的原版键位表会自动合并。

检查更新
启动 DCS 时自动检查，每天最多一次，有新版才提示，不会自动下载。也可以双击 Check_Update.cmd 手动检查。
不想自动检查：在 phone_user.lua 里写 check_updates = false。

卸载
退出 DCS，运行 Uninstall.cmd，选同一个 DCS 用户目录。安装前的文件会恢复。
手动合并过的键位表、个人绑定、phone_user.lua、校准文件和共用的 Quaggles 会保留。

English  (full guide: User_Guide.html)
Supports the Su-25A, Su-25T, Su-27, J-11A, Su-33 and the Flaming Cliffs MiG-29A, MiG-29G and MiG-29S.
The separate MiG-29 Fulcrum module and helicopters are not supported.

1. Close DCS and back up phone_user.lua if you have one. If you used the installer for an older version,
   run Uninstall.cmd from that package first.
2. Extract the entire archive and run Install.cmd. Choose your DCS profile in Saved Games, then the game folder.
3. In the cockpit press Alt+C and click the guidance card at the top of the phone. No key bindings needed.
4. To use keys, search for FC3 Phone in the controls of your aircraft (Su-25A Phone for the Su-25A).

"Custom input table found" means you already have a key table of your own or from another mod. Nothing was
changed. Back up the default.lua it names, append the phone commands from keyCommands in the file at the same
path in this package to your own keyCommands, then run Install.cmd again. Check keyboard and joystick
separately. Do not add the commands twice, and do not overwrite your table with the packaged file.
The original MiG-29S SA table is merged automatically.

Updates: checked when DCS starts, at most once a day; you only see a message when there is a new version, and
nothing is downloaded. Run Check_Update.cmd to check by hand. To turn it off, set check_updates = false in
phone_user.lua.

To uninstall, close DCS, run Uninstall.cmd and choose the same profile. Earlier files are restored. Merged key
tables, bindings, phone_user.lua, calibration files and the shared Quaggles injector are kept.
