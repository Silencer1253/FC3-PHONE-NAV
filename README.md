# FC3 Phone Nav v1.3.0

**DCS World · Flaming Cliffs · Silencer1253**

## 中文

v1.3.0 新增七个机型，模组随之由 Su-25A Phone Nav 改名为 FC3 Phone Nav。八个机型均已在 DCS 中试飞。

### 支持机型

- **原有**　Su-25A，支架、位置和键位不变。
- **新增**　Su-25T、Su-27、J-11A、Su-33、MiG-29A、MiG-29G、MiG-29S。

MiG-29 指 Flaming Cliffs 版本，不支持独立模块 MiG-29 Fulcrum。

### v1.3.0 更新

- **新支架**　新增机型使用重新建模的黑色硅胶绑带支架，四个模型分别适配 Su-27 / J-11A、Su-33、Su-25T 和 MiG-29 座舱。菜单按钮移到引导卡下方，避开绑带。
- **支架震动**　Su-25T 沿用 Su-25A 的高速抖振。六型战斗机只在加速跨过 Mach 1 时短震一次。过载和迎角引起的摇晃在所有机型上保留。
- **默认值更柔和**　默认亮度由 100% 改为 50%，默认震动由 STRONG 改为 NORMAL。`phone_user.lua` 中已有的设置仍然优先。
- **检查更新**　启动 DCS 时查询 GitHub 上的新版本，每天最多一次，只提示，不会自动下载。也可以双击 `Check_Update.cmd` 手动检查。
- **按键**　新增机型的键位分类为 `FC3 Phone`。Su-25A 仍是 `Su-25A Phone`，原有绑定继续有效。
- **Quaggles 1.1.1**　附带的键位注入脚本由 1.1.0 更新到 1.1.1，适配当前版本的 DCS。
- **安装器**　遇到自定义键位表时会停下，不改动任何文件。MiG-29S SA 插件的原版键位表会自动合并。

### 已知限制

- 2.5D 地图里的本机图标在所有机型上都是 Su-25A 外形。
- Su-25T 上身体前探时，手机可能挡住左侧圆表的上缘。
- 3D 手机不能与 RedK0d Clickable、Clickable Cockpits Continued 在同一机型上同时使用。

### 安装与升级

**从旧版升级时，必须先用旧包卸载，再安装新包。**

1. 关闭 DCS，备份个人配置 `phone_user.lua`（如有）。
2. 如果旧版或测试版由安装器安装，先运行旧包中的 `Uninstall.cmd`。
3. 下载发布附件 `SU25A_PHONE_v1.3.0_Release.zip`，完整解压后运行 `Install.cmd`。
4. 进座舱按 **Alt+C**，点击手机顶部的引导卡打开菜单。

游戏目录里已有的 Quaggles 会保留。如果安装器提示版本不同，请按提示手动替换旧版。

如果提示 `Custom input table found`，请按包内 `README_FIRST.txt` 合并键位表后重试。

## English

v1.3.0 adds seven aircraft, and Su-25A Phone Nav is now called FC3 Phone Nav. All eight aircraft have been flown in DCS.

### Supported aircraft

- **Already supported** — Su-25A, with the same mount, position and keys.
- **New** — Su-25T, Su-27, J-11A, Su-33, MiG-29A, MiG-29G and MiG-29S.

MiG-29 means the Flaming Cliffs versions. The separate MiG-29 Fulcrum module is not supported.

### New in v1.3.0

- **New holder** — The added aircraft use a newly modelled black silicone strap holder. Four models fit the Su-27 / J-11A, Su-33, Su-25T and MiG-29 cockpits. The menu button moves below the guidance card, clear of the strap.
- **Mount shake** — The Su-25T shares the Su-25A's high-speed buffet. On the six fighters the phone jolts once when accelerating through Mach 1. G load and angle of attack still move the mount on every aircraft.
- **Gentler defaults** — Brightness now starts at 50% instead of 100%, and mount shake at NORMAL instead of STRONG. Settings already in `phone_user.lua` still take priority.
- **Update check** — When DCS starts, the mod looks for a newer release on GitHub, at most once a day. It only tells you and never downloads anything. You can also run `Check_Update.cmd` yourself.
- **Keys** — The added aircraft use the `FC3 Phone` category. The Su-25A keeps `Su-25A Phone`, so existing bindings still work.
- **Quaggles 1.1.1** — The bundled input injector is updated from 1.1.0 to support the current version of DCS.
- **Installer** — Stops without changing any files when it finds a custom input table. The original MiG-29S SA table is merged automatically.

### Known limitations

- The 2.5D map draws a Su-25A as ownship on every aircraft.
- In the Su-25T the phone may cover the top edge of a round gauge on the left when you lean forward.
- The 3D phone cannot be used with RedK0d Clickable or Clickable Cockpits Continued on the same aircraft.

### Installation and upgrades

**When upgrading, uninstall with the old package before installing the new one.**

1. Close DCS and back up `phone_user.lua` if you have one.
2. If you used the installer for a previous release or beta, run `Uninstall.cmd` from that package first.
3. Download `SU25A_PHONE_v1.3.0_Release.zip` from the release assets, extract the entire archive and run `Install.cmd`.
4. In the cockpit press **Alt+C** and click the guidance card at the top of the phone to open the menu.

An existing Quaggles injector in the game folder is kept. If the installer reports a different version, replace an older copy by hand as it describes.

If you see `Custom input table found`, merge the key table as described in `README_FIRST.txt` and try again.
