# 暮湾 · Sunset Run

我做《暮湾》时，最先想好的其实是太阳的位置。它得低低地挂在左手边。

我想坐在驾驶座上，看着夕阳照进车里，沿海边开上一段。操作最好几个键就够了，但踩刹车、打方向进弯的时候，得能感觉到车的分量。

于是我用 Godot 和 Blender 做了这款第一人称驾驶游戏。你要走的是一条虚构的海岸公路，叫 17 号公路。从盐风海崖到白塔之角，全长 14.8 公里。

**[下载 Windows 版](https://github.com/Ali-Aria/sunset-run/releases/download/v1.1.0/Sunset-Run-v1.1.0-Windows-x64.zip) · [下载 22 秒实机演示](https://github.com/Ali-Aria/sunset-run/releases/download/v1.1.0/Sunset-Run-v1.1.0-Preview.mp4) · [我写给 Codex 的三条提示词](PROMPTS.md)**

![盐风海崖，落日照亮 17 号公路](media/coast.png)

## 第一次开，先看看海

在 [发布页](https://github.com/Ali-Aria/sunset-run/releases/tag/v1.1.0) 下载 `Sunset-Run-v1.1.0-Windows-x64.zip`，完整解压后双击 `Sunset Run.exe` 就能离线玩，不用安装 Godot。推荐使用支持 Vulkan 的显卡。如果画面有点卡，按 **F4** 切到流畅画质。

第一次玩，我建议先按 **C** 开巡航，再按 **M** 打开暮湾电台。一路听着音乐到灯塔，大约要 8 分 16 秒。看到喜欢的弯道，轻点一下方向键就能接手自己开。

| 想做什么 | 键盘操作 |
| --- | --- |
| 起步、转向、刹车 | W、A / D、S。停稳后持续按 S 可倒车 |
| 手刹、回到右车道 | 空格、R |
| 巡航看海 | C 开启或退出，踩踏板或转向也能接管 |
| 练习某段 | Esc 打开路书，按 1–8 预览，Enter 确认 |
| 开关路书提示、收听电台 | J、M |
| 拍照 | P 进入摄影，B 切换宽银幕，F12 保存 |

[查看完整按键表](开始驾驶.txt)

## 为什么我给这条路加了八枚印章

第一版做完，我自己玩下来觉得有点单调。一路都在往前开，到了不同的地方，手上做的事却差不多。

后来我给沿途八个路段各加了一个小挑战。手动开过隧道时，试试能不能把车速稳在 85–105 km/h。等上了赤霞大桥，就得留意桥边的风向袋，横风一来，轻轻修正方向，让车稳在右车道中央。

![赤霞大桥的风向袋和悬索](media/bridge.png)

到了月牙渔港，我干脆把挑战设计成了停车。靠右开进蓝线区，停稳一秒，路书上就会多一枚「渔港小憩」的印章。

![月牙渔港的蓝线停车区](media/harbour.png)

当然，最开始我也只是想兜个风。所以八个挑战都可以跳过，按 **J** 就能收起提示。想补一枚印章，随时能从路书里选一段练习。印章会保存在本机。想刷新最佳用时，就得全程手动驾驶，中途不能复位。

## 我是怎么做《暮湾》的

写代码的时候，Codex 帮了我不少忙。趁这次公开源码，我从两个对话窗口里整理出了[当时写的三条提示词](PROMPTS.md)。第一条里，我花了不少篇幅描述光线和镜头。第二条只补了一句「游戏可游玩的内容要有五分钟以上」。

第三条是试玩后写的。除了前面说的单调，我还嫌撞车、撞墙的反馈太简单。后来我把擦护栏、磕到港口路沿和撞上对向车分开处理了。现在贴着护栏开，能听见持续的刮擦声，车速也会被拖下来。撞上对向车，车头会偏，得自己把方向稳回来。

我用 Blender 脚本搭了车辆和座舱，在 Godot 里每秒计算 120 次车辆运动。引擎声、摩擦声、风噪，连同电台里的那首《Headlands》，都是用脚本合成的。

如果你也想改一改这辆车，可以从 [驾驶模型](game/scripts/vehicle.gd) 和 [座舱建模脚本](source/cabin.py) 看起。想给沿途换几个挑战，可以改 [roadbook.gd](game/scripts/roadbook.gd)。

**从源码运行**时，用 Godot 4.5.1 导入 [game/project.godot](game/project.godot)，等资源导入完成后按 **F5**。我把导出游戏、运行测试和重建素材的步骤写在了[开发指南](DEVELOPMENT.md)里。

## 许可

游戏的自有代码、自制资源和开发文档采用 [MIT + NO CLAUDE 许可（MITNC-1.0）](LICENSE)。[创作提示词](PROMPTS.md) 仅作为制作记录展示，未纳入该许可。

- 来自 [Poly Haven](https://polyhaven.com/license) 的素材适用 CC0，作者和原始链接见[素材说明](source/美术和声音来源.txt)。
- Windows 包随附 [Godot 的许可文本](source/Godot-LICENSE.txt)和[第三方组件声明](source/Godot-thirdparty.txt)。关于再分发可查阅 [Godot 许可说明](https://godotengine.org/license/)。
- 路牌和仪表贴图中的文字由 [Roboto Condensed 2](https://github.com/googlefonts/roboto-2) 生成。项目不包含字体文件。
