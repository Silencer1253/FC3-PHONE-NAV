# FC3 Phone Nav 1.3.0

[下载正式版 · Releases](https://github.com/Silencer1253/SU25A-PHONE-NAV/releases) · [中文指南](pkg/安装使用说明.md) · [English guide](pkg/User_Guide.md) · [更新记录](CHANGELOG.md)

为 DCS World 的 **Flaming Cliffs** 飞机增加一部可点击的座舱手机，查看离线地形、任务航线和临时导航点。无需额外绑定按键。

支持 **Su-25A、Su-25T、Su-27、J-11A、Su-33、MiG-29A、MiG-29G、MiG-29S**。不支持独立模块 MiG-29 Fulcrum。

**English**: a clickable phone with an offline moving map for eight Flaming Cliffs aircraft. **Download the release ZIP** from Releases, extract it and run `Install.cmd`. Press **Alt+C** in the cockpit and click the guidance card. The separate MiG-29 Fulcrum module is not supported.

| Su-25A | Su-25T |
| --- | --- |
| ![Su-25A 座舱](docs/cockpit_su25a.jpg) | ![Su-25T 座舱](docs/cockpit_su25t.jpg) |

| Su-33 | MiG-29A |
| --- | --- |
| ![Su-33 座舱](docs/cockpit_su33.jpg) | ![MiG-29A 座舱](docs/cockpit_mig29a.jpg) |

## 1.3.0 更新

- **新增七个机型**　Su-25T、Su-27、J-11A、Su-33、MiG-29A / G / S，各有独立的安装位置和键位表。Su-25A 的支架、位置和键位不变。
- **新支架建模**　新增机型使用重新建模的黑色硅胶绑带支架，四个模型分别适配 Su-27 / J-11A、Su-33、Su-25T 和 MiG-29。菜单按钮下移到引导卡下方。
- **支架震动**　Su-25T 沿用 Su-25A 的高速抖振。六型战斗机只在加速跨过 Mach 1 时短震一次。
- **默认值**　亮度由 100% 改为 50%，支架震动由 STRONG 改为 NORMAL。
- **检查更新**　启动 DCS 时在后台查询 GitHub 上的新版本，每天最多一次，有新版才提示，不会自动下载。也可以双击 `Check_Update.cmd` 手动检查。在 `phone_user.lua` 里写 `check_updates = false` 可关闭自动检查。
- **Quaggles 1.1.1**　附带的键位注入脚本由 1.1.0 更新到 1.1.1，已适配当前 DCS 的键位加载文件，新安装时不再出现兼容性警告。游戏目录里已有的副本会保留，版本不同时安装器会提示。
- **安装器**　遇到自定义键位表时停下且不改动文件，能识别已合并的表，并自动合并 MiG-29S SA 插件的原版键位表。

八个机型均已在 DCS 中试飞。

### 新支架预览

![Su-27 座舱预览](docs/cockpit_su27.jpg)

Su-27 座舱预览，J-11A 的座舱和手机位置与它相同。

| Su-27、J-11A | Su-33 |
| --- | --- |
| ![Su-27 支架特写](docs/mount_su27.jpg) | ![Su-33 支架特写](docs/mount_su33.jpg) |

| Su-25T | MiG-29A、G、S |
| --- | --- |
| ![Su-25T 支架特写](docs/mount_su25t.jpg) | ![MiG-29 支架特写](docs/mount_mig29.jpg) |

![新支架正面和背面](docs/mount_model.jpg)

以上是用本版 3D 模型和 DCS 座舱模型制作的离线渲染，不是游戏截图。光照、天空和地图内容是示意。

## 主要功能

- **地图视角**　两种视角都有指北针环。TOP 保留小箭头，可切换航迹朝上或正北朝上。2.5D 显示后上方视角的 Su-25A（所有机型相同），锁定航迹朝上。
- **导航信息**　左上角显示地速和高度，顶部显示航点与引导，底栏显示剩余时间、距离和 ETA。
- **夜航**　LIGHT 和 DARK 主题独立于亮度设置。八档亮度，默认 50%，最低可调至 6%。
- **支架与玻璃**　接地时支架保持静止，空中按过载和迎角模拟摇晃，速度抖振随机型不同。默认 NORMAL，选 OFF 立即回正。玻璃反射随光照变化，划痕、微尘和污渍共用最外层。

| 菜单（2.5D） | 2.5D 地图，LIGHT | TOP 地图，DARK |
| --- | --- | --- |
| ![菜单](docs/phone_menu.jpg) | ![2.5D 地图](docs/phone_25d.jpg) | ![深色主题](docs/phone_dark.jpg) |

## 安装与升级

1. 关闭 DCS，备份个人配置。通过安装器安装过旧版或测试版时，先运行原包的 `Uninstall.cmd`。
2. 在 Releases 下载 `SU25A_PHONE_v1.3.0_Release.zip`，完整解压后运行 `Install.cmd`。GitHub 自动生成的 Source code 压缩包需要先构建。
3. 进座舱按 **Alt+C**，点击顶部引导卡打开菜单。默认 TOP 和 LIGHT。要保存启动偏好，请参阅[配置说明](pkg/安装使用说明.md)。

<details>
<summary>展开查看早期版本的座舱和操作预览（离线渲染）</summary>

![座舱里的手机（离线渲染）](docs/cockpit_default.png)

![转头和凑近看（离线渲染）](docs/cockpit_head_moves.png)

![手机画面（离线渲染）](docs/phone_screens.png)

![菜单、进入航向和临时导航点（离线渲染）](docs/phone_course_goto.png)

![座舱里打开菜单（离线渲染）](docs/cockpit_menu.png)

以上是离线渲染图（座舱用游戏自带的 Su-25A 座舱模型，手机用本插件的 3D 模型和颜色贴图，地图是合成的地形），不是游戏截图。

</details>

## 导航与操作

- **进入航向（CRS）**：给任意航点设进入航向（在手机上输入，或在任务编辑器的航点名里写 `CRS270`）；地图上的航向线、偏航指示条和偏航距离 XTK，箭头引导切入航向线；可选磁方位。
- **临时导航点**：地图光标选点、按 DDM / DMS / MGRS 输入坐标、记下当前位置，最多 9 个（U1—U9），直飞，随时回到原航线。
- **鼠标点击**：不用绑键。DCS 里按 Alt+C 打开座舱点击模式，直接点手机屏幕：菜单、BACK / OK 按钮、航向和坐标的数字键盘、光标方向按钮、坐标格式、缩放、上一个 / 下一个航点，全部操作都能点。
- **按键（可选）**：绑四个方向键加 OK（一个四向帽加一个按钮）就能全程用按键，在控制设置里搜索 `FC3 Phone`（Su-25A 是 `Su-25A Phone`）；另有可选的数字键（Keypad 0—9，像 UFC 一样输入坐标和航向）和快捷键。

## 兼容性

- 适用于上面列出的八种 Flaming Cliffs 飞机，不适用于独立模块 MiG-29 Fulcrum 和直升机。
- 手机只用座舱 Lua，不改游戏文件，不用 Export.lua，不需要 unsafe API。检查更新由用户目录里的一个 Hooks 脚本完成，只读取 GitHub 上的公开版本号。多人服务器请遵守服主的模组和完整性检查要求。可与 F-15C DL、MiG-29S SA 插件同时安装（共用 Quaggles）。
- 一架飞机只能用一个插件的座舱主面板，所以本插件的 3D 手机（连同它的点击）和 RedK0d Clickable、Clickable Cockpits Continued 这类给 FC3 飞机加点击的 mod 不能在同一机型上同时生效。

## 反馈

遇到问题请发给作者，附上 `Saved Games/DCS/Logs/dcs.log` 里所有 `SU25PHONE` 行，最好再加一张手机诊断页（菜单 → DIAG PAGE）的截图。

## 从源码构建

```
pip install markdown
python3 build.py
bash tests/run_all.sh      # 需要 lua5.1、luac5.1、python3（Pillow 用于预览图）
bash tests/previews.sh     # 重新渲染 docs/ 里的预览图
```

Su-25A 模型的动画已包含在源码中的 EDM。可用 `python tools/mount_edm.py <1.2.1 原始手机 EDM> <新 EDM 路径>` 重建。运行 `python tests/mount_plane.py` 检查屏幕与底板间距，运行 `lua5.1 tests/mount_compass.lua` 检查动画参数与切档。运行 `lua5.1 tests/aircraft.lua src/SavedGames/Mods/tech/SU25A_PHONE` 检查八个机型的配置。`sim_indicator.lua` 和 `sim_device.lua` 可用环境变量 `PH_AIRCRAFT`（例如 `Su-27`）选择机型。新增机型的四个模型（`Shapes/FC3_PHONE_*.edm`）以成品形式提供，生成脚本不在仓库里。

座舱预览需要游戏文件（不在仓库里）：`python3 -I tools/edm_mesh.py <DCS>/Mods/aircraft/Su-25A/Cockpit/Shape/Cockpit_Su-25.EDM sim/su25_cockpit.npz`（`tests/fit_check.py` 也用它检查手机在座舱里的位置；预览不带座舱贴图）。`tools/make_textures.py` 生成画出来的手机（`model = false`）的两张贴图；`python3 -I tools/build_phone_model.py <Phone_Model 目录> src/SavedGames/Mods/tech/SU25A_PHONE <含 K-36 座椅材质的座舱 .edm> <ED 的任一 BC5 法线贴图 .dds> [--model-only]` 从作者的 OBJ 和贴图生成 3D 模型（含点击框）和 DDS 贴图（座舱模型只用来取 K-36 材质做模板；`--model-only` 不重做贴图；模型源文件不在仓库里，生成结果在 `Shapes/` 和 `Textures/Model/`）。

发布新版本时，GitHub Release 的标签要用纯数字版本号（例如 `1.3.1` 或 `v1.3.1`），并设为最新正式版。检查更新靠这个标签比较版本，带文字的标签和预发布版会被忽略。

## 目录

| 路径 | 内容 |
| --- | --- |
| `src/SavedGames/Mods/tech/SU25A_PHONE/` | 插件本体：座舱设备（`Cockpit/Scripts/Systems/`）、手机画面（`Cockpit/Scripts/Indicator/`）、主面板（`Cockpit/Scripts/mainpanel_init.lua`）、3D 模型（`Shapes/`）和贴图（`Textures/`） |
| `src/SavedGames/InputCommands/` | 八个机型的键盘和摇杆键位表（每份 34 条） |
| `src/SavedGames/Scripts/Hooks/FC3PhoneUpdate.lua` | 启动 DCS 时检查更新 |
| `pkg/` | 安装、卸载和检查更新的脚本、说明（中文、英文）、自动检查清单 |
| `third_party/quaggles/` | Quaggles Input Command Injector（MIT） |
| `tests/` | 自动检查：在 DCS 之外运行插件（合成地形）、检查 3D 模型（`model_check.py`）和在座舱模型里渲染手机（`render3d.py`） |
| `tools/` | 3D 模型转换（`build_phone_model.py`）、EDM 读写（`edm_io.py`）、只读的 EDM 座舱模型读取器（量手机位置、做座舱预览）、画出来的手机的贴图生成器 |
| `docs/` | 预览图 |

## 第三方与声明

- 手机模型和材质由本项目制作，表面划痕与微尘蒙版使用生成式工具辅助制作。
- 基于 [F-15C DL](https://github.com/Silencer1253/F15C-DATALINK-HMD) 的 3D 叠加、对准和安装器设计。
- [Quaggles Input Command Injector](https://github.com/Quaggles/dcs-input-command-injector) 1.1.1，MIT 许可证，未作修改。
- 座舱 Lua 接口的用法参考了 [Community A-4E-C](https://github.com/Community-A-4E/community-a4e-c)（地形模块、任务航线、文字参数、模板裁剪）；带贴图的指示器元素（ceTexPoly、按完整路径加载 TGA）参照 ED 自带的 Combined Arms 瞄准镜脚本。
- EDM 文件格式参考 [Blender_ioEDM](https://github.com/ndevenish/Blender_ioEDM) 的文档和源码（未包含其代码）；主面板的用法参照 [RedK0d CLICKABLE-FC3](https://github.com/RedK0d/CLICKABLE-FC3)（只作参考读取，未包含其文件）；模型材质的参数取自 ED 座舱模型里的弹射座椅材质。
- DCS World 是 Eagle Dynamics SA 的商标。本项目与 Eagle Dynamics 无关，不包含其任何文件。
