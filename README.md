# 暮湾 · Sunset Run

沿着虚构的 17 号公路，从海崖开到白塔之角。全程 14.8 公里，八段风景，第一人称座舱视角。

![盐风海崖，落日照亮 17 号公路](media/coast.png)

**[三条创作提示词](PROMPTS.md) · [完整按键表](开始驾驶.txt) · [开发与构建](DEVELOPMENT.md) · [素材与署名](source/美术和声音来源.txt)**

## 开始驾驶

**Windows 玩家**可在本仓库的 Releases 页面下载 `Sunset-Run-v1.1.0-Windows-x64.zip`。解压后双击 `Sunset Run.exe`，无需安装 Godot。推荐使用支持 Vulkan 的显卡。按 F4 可以切换到流畅画质。

想先看看驾驶手感，可以在同一页下载 22 秒的实机演示 `Sunset-Run-v1.1.0-Preview.mp4`，片段包括隧道控速、桥上侧风、擦碰护栏、会车碰撞和渔港停车。

**从源码运行**时，用 Godot 4.5.1 导入 [game/project.godot](game/project.godot)。等首次资源导入完成，按 F5。路面、车辆、贴图与声音已随项目提供，游戏可离线运行。

| 想做什么 | 键盘操作 |
| --- | --- |
| 起步、转向、刹车 | W、A / D、S。停稳后持续按 S 可倒车 |
| 手刹、回到右车道 | 空格、R |
| 巡航看海 | C 开启或退出，踩踏板或转向也能接管 |
| 练习某段 | Esc 打开路书，按 1–8 预览，Enter 确认 |
| 开关路书提示、收听电台 | J、M |
| 拍照 | P 进入摄影，B 切换宽银幕，F12 保存 |

## 八段路，八枚印章

从盐风海崖起步，先练习稳住右车道。进入冷杉山脊要为湿弯留出余量。隧道里试着把速度保持在 85–105 km/h。到了赤霞大桥，可以通过风向袋预判阵风。

![赤霞大桥的风向袋和悬索](media/bridge.png)

迎风高地的下坡适合松开踏板滑行。到月牙渔港后，靠右驶入蓝线区，停稳一秒就能盖章。最后还有流明海岬的桥上计时和白塔之角的终点控速。

![月牙渔港的蓝线停车区](media/harbour.png)

挑战可以跳过。印章会保存在本机，练习也能收集。全程手动驾驶且未复位才能刷新最佳用时。开巡航看完这段日落约需 8 分 16 秒。

## 怎样做出来的

创作者在两个窗口里提出了[最初的画面与手感要求、时长要求和试玩反馈](PROMPTS.md)。项目使用 Codex 辅助开发。车辆和座舱由 Blender 脚本构建，Godot 以 120 Hz 计算车辆运动。右侧护栏、港口路沿和对向车使用不同的碰撞反馈。引擎、摩擦、风噪和电台曲目《Headlands》由项目脚本合成。

可以从 [vehicle.gd](game/scripts/vehicle.gd) 阅读驾驶模型，从 [roadbook.gd](game/scripts/roadbook.gd) 修改挑战条件，从 [cabin.py](source/cabin.py) 查看座舱的建模过程。

## 许可

本项目的自有代码、自制游戏资源及开发文档采用 [MIT 许可](LICENSE)。[创作提示词](PROMPTS.md)作为制作记录单独展示，未纳入该许可。

- 来自 [Poly Haven](https://polyhaven.com/license) 的素材适用 CC0，作者和原始链接见[素材说明](source/美术和声音来源.txt)。
- Windows 包随附 [Godot 的许可文本](source/Godot-LICENSE.txt)和[第三方组件声明](source/Godot-thirdparty.txt)。关于再分发可查阅 [Godot 许可说明](https://godotengine.org/license/)。
- 路牌和仪表贴图中的文字由 [Roboto Condensed 2](https://github.com/googlefonts/roboto-2) 生成。项目不包含字体文件。
