<p align="center"><img src="docs/icon.png" width="128" alt="跳坞猫图标"></p>

# 跳坞猫 HopCat

一只住在 Mac 程序坞后面的小猫。你挑软件时，它跟着鼠标在图标之间跳；你划得快，它就冲刺；来消息时，它先跑过去拍拍红点叫你。

![演示](docs/demo.gif)

（演示画面是模拟的桌面，图标不是真实软件的标志。）

## 它会做什么

- **跟着你挑**：慢慢挑，一格一跳；划得快，拉长身子冲刺；突然停下会刹不住；来回乱晃会转晕。它总慢你半拍，你一停就赶到。
- **不挡事**：它踩在图标名字的气泡上，不挡图标也不挡名字，鼠标点击会直接穿过去。没你的事就躲到程序坞后面，只露半张脸。
- **报信**：哪个图标冒出新红点，它就跑过去拍一拍。同一个软件在你点开之前只报一次。
- **听歌**：有音乐软件在放歌时，它戴上耳机，从菜单栏荡着秋千下来，荡十几秒就回去。
- **有脾气**：跑累了会犯懒，老被晃晕会背过头不理你，凑近慢慢摸摸它的头能哄好。脾气只影响怎么跑，不影响报信。
- **左、下、右都行**：程序坞竖在两侧时，它贴着墙跑。

八个品种，性格各不相同：橘猫、狸花猫、奶牛猫、三花猫、布偶猫、暹罗猫、英短蓝猫、黑猫。

![八个品种](docs/breeds.png)

## 安装

需要 macOS 14 或更新的系统，Apple 芯片和 Intel 都可以。

1. 从 [Releases](https://github.com/liubao-cn/HopCat/releases) 下载 `HopCat-版本号.zip`，解压后把 HopCat 拖进「应用程序」。
2. 第一次打开会被系统拦下，因为没有苹果开发者签名。到「系统设置 → 隐私与安全性」点「仍要打开」；或者在终端执行 `xattr -dr com.apple.quarantine /Applications/HopCat.app`。
3. 在弹出的窗口里点「去开启」，然后在「辅助功能」里打开跳坞猫。

装好后默认开机自动启动，可以在菜单栏的小猫头图标里关掉。品种、脾气、个头也在那里换。

## 权限和隐私

- **辅助功能**：只用来读三样东西，程序坞图标的位置、名字和红点数字，以及播放器在菜单栏上的位置。它不点击、不输入，也不读窗口里的内容。
- **不给权限也能玩**：它会按程序坞的设置估个大概，跟着你跳，只是落点差一点，也不会报信。
- **听歌**：只问系统「哪个软件在出声」，不录音。
- **不联网**，没有统计，也没有自动更新。

## 已知的限制

- 因为用的是临时签名，每次更新后要重新给一次辅助功能权限：在列表里把旧的跳坞猫删掉，再打开新的。
- 秋千按固定的节奏晃，跟不上真实的拍子。要合拍得录系统声音，权限太重，没有做。
- 系统不告诉别的软件名字气泡在哪，小猫是按图标位置推算的。间距在 macOS 27 上量过，更早的系统上可能差几个像素。
- 有全屏软件时它不出来，退出全屏后会补上没报的信。

## 从源码构建

只需要 Xcode 命令行工具（`xcode-select --install`）。

```bash
./scripts/test.sh        # 跑检查
./scripts/build-app.sh   # 打包，产物在 dist/
```

| 目录 | 内容 |
|---|---|
| `Sources/HopCatCore` | 小猫的脑子和画法。不碰系统接口，用模拟的程序坞就能完整检查 |
| `Sources/HopCat` | 读程序坞、看谁在放歌、透明窗口、菜单和设置 |
| `Tests` | 三个方位的落点、报信、脾气、省电，以及随机乱操作 |

想加一个品种，在 `Sources/HopCatCore/Breed.swift` 里加一段就行。想看所有动作的连续画面：

```bash
HOPCAT_SHEETS=/tmp ./scripts/test.sh --filter Sheets
```

遇到问题时，把下面这条命令的输出贴到 issue 里（里面只会出现正在放歌的那个软件的名字）：

```bash
/Applications/HopCat.app/Contents/MacOS/HopCat --diagnose
```

## English

HopCat is a little cat that lives behind your Mac's Dock. It hops from icon to icon as you move the pointer, sprints when you flick, taps the red badge when a new message arrives, and swings from the menu bar when music plays. Eight breeds, moods that change with how you treat it, and it works with the Dock on the left, bottom, or right. It needs macOS 14 or later. Accessibility permission is used only to read Dock icon positions, names, and badge counts. No network access. The interface is in Simplified Chinese.

## 许可证

[MIT](LICENSE)
