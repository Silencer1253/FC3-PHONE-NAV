# Su-25A Phone Nav

**中文** | [English guide](pkg/User_Guide.md)

DCS World 中 Flaming Cliffs Su-25A 的插件：在 ASP-17 瞄准具下方夹一部手机，屏幕上是离线地形图导航 App，样子参照俄军 Su-25 飞行员实战中用手机导航的视频。手机是作者自己建的 3D 模型（外壳、夹爪、支臂箍在瞄准具旁的管子上，PBR 贴图），由 DCS 当作座舱的一部分绘制，有座舱光照，TrackIR / VR 转头不穿帮。地图和导航只用座舱 Lua，不改游戏文件，不用 Export.lua，不需要 unsafe API。

![座舱里的手机（离线渲染）](docs/cockpit_default.png)

![转头和凑近看（离线渲染）](docs/cockpit_head_moves.png)

![手机画面（离线渲染）](docs/phone_screens.png)

![菜单、进入航向和临时导航点（离线渲染）](docs/phone_course_goto.png)

![座舱里打开菜单（离线渲染）](docs/cockpit_menu.png)

以上是离线渲染图（座舱用游戏自带的 Su-25A 座舱模型，手机用本插件的 3D 模型和颜色贴图，地图是合成的地形），不是游戏截图。

## 功能

- **手机**：作者自制的 3D 模型（外壳、夹爪、支臂和卡箍，颜色×AO、法线、粗糙度/金属度贴图，2048×2048），作为插件自己的座舱主面板交给 DCS 绘制，有座舱光照；竖放在瞄准具头部下方，位置按游戏座舱模型测量。另可用 `model = false` 换成画出来的手机（可用 CAL 键调整位置并保存）。
- **地图**：海、湖、河和等高线取自 DCS 地形；公里网格；城镇名取自地图的 towns.lua；机场和真实跑道；任务航线和编号航点；本机箭头和航迹虚线；指北针、比例尺。航迹朝上 / 正北朝上，7 档缩放（2.5—160 公里）。
- **导航栏**：指向当前航点的箭头、距离、预计剩余时间、地速、海拔、航迹/方位、预计到达时间；航点自动切换，也可手动切换；公制或英制。
- **进入航向（CRS）**：给任意航点设进入航向（在手机上输入，或在任务编辑器的航点名里写 `CRS270`）；地图上的航向线、偏航指示条和偏航距离 XTK，箭头引导切入航向线；可选磁方位。
- **临时导航点**：地图光标选点、按 DDM / DMS / MGRS 输入坐标、记下当前位置，最多 9 个（U1—U9），直飞，随时回到原航线。
- **鼠标点击**：不用绑键。DCS 里按 Alt+C 打开座舱点击模式，直接点手机屏幕：菜单、BACK / OK 按钮、航向和坐标的数字键盘、光标方向按钮、坐标格式、缩放、上一个 / 下一个航点，全部操作都能点。
- **按键（可选）**：绑四个方向键加 OK（一个四向帽加一个按钮）就能全程用按键；另有可选的数字键（Keypad 0—9，像 UFC 一样输入坐标和航向）和快捷键。
- **其他**：状态栏（任务时间、GPS、电量）、三档亮度、熄屏、诊断页。

## 安装

下载发布包，全部解压后运行 `Install.cmd`。安装、操作、地图说明和排错见 [安装使用说明](pkg/安装使用说明.md)（[English](pkg/User_Guide.md)）。

## 兼容性

- 适用于 Flaming Cliffs 的 Su-25A，不适用于 Su-25T。
- 只用座舱 Lua，不改游戏文件，不用 Export.lua，不需要 unsafe API；多人服务器上同样可用。可与 F-15C DL、MiG-29S SA 插件同时安装（共用 Quaggles）。
- 一架 Su-25 只能用一个插件的座舱主面板，所以本插件的 3D 手机（连同它的点击）和 RedK0d Clickable、Clickable Cockpits Continued 这类给 Su-25 加点击的 mod 不能同时生效。

## 反馈

遇到问题请发给作者，附上 `Saved Games/DCS/Logs/dcs.log` 里所有 `SU25PHONE` 行，最好再加一张手机诊断页（菜单 → DIAG PAGE）的截图。

## 从源码构建

```
pip install markdown
python3 build.py
bash tests/run_all.sh      # 需要 lua5.1、luac5.1、python3（Pillow 用于预览图）
bash tests/previews.sh     # 重新渲染 docs/ 里的预览图
```

座舱预览需要游戏文件（不在仓库里）：`python3 -I tools/edm_mesh.py <DCS>/Mods/aircraft/Su-25A/Cockpit/Shape/Cockpit_Su-25.EDM sim/su25_cockpit.npz`（`tests/fit_check.py` 也用它检查手机在座舱里的位置；预览不带座舱贴图）。`tools/make_textures.py` 生成画出来的手机（`model = false`）的两张贴图；`python3 -I tools/build_phone_model.py <Phone_Model 目录> src/SavedGames/Mods/tech/SU25A_PHONE <含 K-36 座椅材质的座舱 .edm> <ED 的任一 BC5 法线贴图 .dds> [--model-only]` 从作者的 OBJ 和贴图生成 3D 模型（含点击框）和 DDS 贴图（座舱模型只用来取 K-36 材质做模板；`--model-only` 不重做贴图；模型源文件不在仓库里，生成结果在 `Shapes/` 和 `Textures/Model/`）。

## 目录

| 路径 | 内容 |
| --- | --- |
| `src/SavedGames/Mods/tech/SU25A_PHONE/` | 插件本体：座舱设备（`Cockpit/Scripts/Systems/`）、手机画面（`Cockpit/Scripts/Indicator/`）、主面板（`Cockpit/Scripts/mainpanel_init.lua`）、3D 模型（`Shapes/`）和贴图（`Textures/`） |
| `src/SavedGames/InputCommands/Su-25A/` | 键位表（34 条） |
| `pkg/` | 安装和卸载脚本、说明（中文、英文）、自动检查清单 |
| `third_party/quaggles/` | Quaggles Input Command Injector（MIT） |
| `tests/` | 自动检查：在 DCS 之外运行插件（合成地形）、检查 3D 模型（`model_check.py`）和在座舱模型里渲染手机（`render3d.py`） |
| `tools/` | 3D 模型转换（`build_phone_model.py`）、EDM 读写（`edm_io.py`）、只读的 EDM 座舱模型读取器（量手机位置、做座舱预览）、画出来的手机的贴图生成器 |
| `docs/` | 预览图 |

## 第三方与声明

- 手机 3D 模型和贴图：作者自制。
- 基于 [F-15C DL](https://github.com/Silencer1253/F15C-DATALINK-HMD) 的 3D 叠加、对准和安装器设计。
- [Quaggles Input Command Injector](https://github.com/Quaggles/dcs-input-command-injector) 1.1.0，MIT 许可证，未作修改。
- 座舱 Lua 接口的用法参考了 [Community A-4E-C](https://github.com/Community-A-4E/community-a4e-c)（地形模块、任务航线、文字参数、模板裁剪）；带贴图的指示器元素（ceTexPoly、按完整路径加载 TGA）参照 ED 自带的 Combined Arms 瞄准镜脚本。
- EDM 文件格式参考 [Blender_ioEDM](https://github.com/ndevenish/Blender_ioEDM) 的文档和源码（未包含其代码）；主面板的用法参照 [RedK0d CLICKABLE-FC3](https://github.com/RedK0d/CLICKABLE-FC3)（只作参考读取，未包含其文件）；模型材质的参数取自 ED 座舱模型里的弹射座椅材质。
- DCS World 是 Eagle Dynamics SA 的商标。本项目与 Eagle Dynamics 无关，不包含其任何文件。
