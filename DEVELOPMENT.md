# 开发与构建

## 运行项目

使用 Godot 4.5.1，打开 `game/project.godot`。游戏使用 GDScript 与 Forward+，入口为 `game/scenes/drive.tscn`。场景在运行时装配，编辑器中初始节点很少。首次导入会生成 `game/.godot/`，请保留资源旁的 `.import` 和脚本旁的 `.uid` 文件。

构建经过 Windows x64、Godot 4.5.1 stable mono 和 Blender 5.2.5 LTS 测试。运行游戏无需 Blender 或 Python。下列命令从仓库根目录用 PowerShell 执行。

## 导出 Windows 包

先在 Godot 安装匹配版本的 Windows 导出模板。将环境变量 `GODOT_BIN` 指向 Godot 控制台可执行文件，也可用 `-Godot` 指定路径。已将 Godot 加入 PATH 的环境可以直接运行脚本。

```powershell
& '.\source\Build-Game.ps1'
python source/portable.py
```

第一步导入资源、执行车辆和路书测试并导出 `dist/Sunset Run.exe`。第二步只依赖 Python 标准库，把程序、中文说明、项目许可、素材来源和引擎声明打包到 `dist/Sunset-Run-v1.1.0-Windows-x64.zip`，再逐个核对内容。导出预设中的 `*.bin` 包含道路数据，修改预设时请保留。

## 代码地图

| 文件 | 内容 |
| --- | --- |
| [route.gd](game/scripts/route.gd) | 每米道路坐标、坡度、曲率、湿滑区和桥上风场 |
| [vehicle.gd](game/scripts/vehicle.gd) | 单轨模型、轮胎侧偏、自动变速、巡航、护栏回弹与摩擦 |
| [traffic.gd](game/scripts/traffic.gd) | 对向车流、相对速度、擦碰、制动与分离 |
| [roadbook.gd](game/scripts/roadbook.gd) | 八段挑战、里程去重、计时与本机印章 |
| [drive.gd](game/scripts/drive.gd) | 键盘与手柄输入、镜头、暂停、存档和实机测试 |
| [cockpit.gd](game/scripts/cockpit.gd) · [displays.gd](game/scripts/displays.gd) | 座舱、仪表、导航和后视镜 |
| [coast.gd](game/scripts/coast.gd) · [landmarks.gd](game/scripts/landmarks.gd) | 分块地形、悬索桥、风向袋、渔港和灯塔 |
| [acoustics.gd](game/scripts/acoustics.gd) · [fragments.gd](game/scripts/fragments.gd) | 发动机分层、碰撞音色和碎片 |

车辆限制在道路范围内。接触响应使用相对位置、速度和碰撞重叠量，没有永久变形模型。改动潮湿路段或港区停车线位置时，需要同步修改 [bitumen.gdshader](game/shaders/bitumen.gdshader)。

## 测试

首次在新目录测试时先导入。图形测试需要实际的图形设备。下列示例假设已设置 `GODOT_BIN`。

```powershell
$Godot = $env:GODOT_BIN
& $Godot --headless --path game --import
& '.\source\Build-Game.ps1' -TestOnly
& $Godot --path game --resolution 1280x720 --fixed-fps 60 --disable-vsync --script res://scripts/playtest.gd -- --mute --no-save
& $Godot --path game --resolution 1280x720 --fixed-fps 60 --disable-vsync --script "$PWD/source/roadbook_test.gd" -- --mute --no-save
& $Godot --path game --resolution 1280x720 --fixed-fps 60 --disable-vsync --script "$PWD/source/contact_test.gd" -- --mute --no-save
& $Godot --path game --resolution 640x360 --script "$PWD/source/clearance.gd"
```

- `verify.gd` 检查巡航、加减速、转向、倒挡和复位。`manual_test.gd` 对比不同按键节奏，包括不转向的对照组。
- `driving_test.gd` 模拟带车流的整程操作，检查八枚印章，以及 70 组不同速度和偏移的会车。图形测试的临时画面保存在 `tests/`。
- 带 `--no-save` 运行不会写入玩家纪录。游戏内的照片和个人存档不属于仓库。
- 复现演示时先在根目录创建 `tests/driving`，然后执行以下命令。脚本在六个镜头开头设置初始状态，镜头间里程会跳转。

```powershell
New-Item -ItemType Directory -Path tests/driving -Force
& $Godot --path game --script "$PWD/source/feedback_reel.gd" --resolution 1600x900 --fixed-fps 60 --disable-vsync --write-movie "$PWD/tests/driving/feedback.avi" -- --no-save
```

## 可选的素材重建

源码中已包含可直接使用的成品资源。下列脚本会覆盖对应输出，有手工修改时请先保留副本。

- 用 Blender 打开 [Vela S3](source/Vela%20S3.blend) 或 [Route 17 Traffic](source/Route%2017%20Traffic.blend)。重新建模可使用 `Build-Game.ps1 -RebuildCabin`，需要将 `blender` 和 `python` 加入 PATH。
- `source/coast.py` 重建地形与道路，`source/surfaces.py` 生成水面和玻璃的纹理。需要 NumPy、SciPy 和 Pillow。
- `source/lettering.py` 重建仪表和路牌。安装 Pillow，并将 `SUNSET_FONT_DIR` 指向含有 `RobotoCondensed-Regular.ttf` 和 `RobotoCondensed-Bold.ttf` 的目录。
- `source/synthesis.py` 与 `source/contact_audio.py` 合成音乐和音效。安装 NumPy、SciPy，并将 FFmpeg 加入 PATH。
- 植被和岩石已烘焙。若要重新烘焙，按[素材清单](source/美术和声音来源.txt)取得对应的 1K glTF、依赖纹理和透明度贴图，放到 `source/downloads/<素材标识>/`，保留 `textures` 目录结构。以冷杉为例，入口文件为 `source/downloads/fir_tree_01/fir_tree_01.gltf`。

```powershell
blender --background --factory-startup --python source/bake_nature.py -- fir_tree_01
```
