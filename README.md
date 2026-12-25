<p align="center">
  <img src="docs/images/icon.png" width="100" alt="澄空应用图标">
</p>

<h1 align="center">澄空 · LumaBar</h1>

<p align="center">在 Mac 菜单栏查看哪些缓存占了空间，选好后再移入废纸篓。</p>
<p align="center"><strong>macOS 26+</strong> · SwiftUI + AppKit · 简体中文 · 本地运行 · <a href="LICENSE">MIT</a></p>

<p align="center">
  <img src="docs/images/daily.png" width="43%" alt="日常缓存面板，已选择约 1.7 GB">
  &nbsp;
  <img src="docs/images/confirm.png" width="43%" alt="清理前确认各类容量，跳过正在运行的 Chrome 和 Claude">
</p>

**第一次启动只扫描。** 你可以先看文件明细，再决定清理哪些类别。每周自动清理需要单独开启。Xcode 调试支持目录只允许逐项手动处理。澄空不会清空废纸篓。

本文截图由应用的真实界面渲染，容量、时间和设备名称均为示例。

[安装](#install) · [第一次清理](#first-run) · [缓存范围](#scope) · [自动清理](#schedule) · [Xcode 复核](#xcode) · [找回文件](#restore) · [常见问题](#faq) · [开发与测试](#dev)

<a id="install"></a>
## 安装

当前版本 **1.1** 通过源码安装。需要 macOS 26 或更高版本、包含 macOS 26 或更新 SDK 的 Xcode 命令行工具，以及 Git。在 Apple 芯片 Mac、macOS 26.6.2 和 Swift 6.4 上验证过。Intel Mac 尚未验证。

**1. 准备工具。** 在「终端」运行下面的命令。若提示已安装，可直接继续。首次安装请等系统安装完成。

```sh
xcode-select --install
```

**2. 下载并构建。** 脚本先在临时目录运行测试，再编译应用并验证本机签名。常规构建无需 Python、Homebrew 或第三方 Swift 包。

```sh
git clone https://github.com/CaptSteven/LumaBar.git
cd LumaBar
./build.sh
```

也可以[下载源码 ZIP](https://github.com/CaptSteven/LumaBar/archive/refs/heads/main.zip)，解压后在项目文件夹打开终端，运行 `zsh build.sh`。

**3. 启动应用。** 先试用可直接运行以下命令。

```sh
open "build/澄空.app"
```

日常使用建议先退出试用版，在访达中打开 `build`，把「澄空.app」拖到「应用程序」或个人的 `~/Applications`，再从目标位置打开。应用使用本机临时签名，未经过 Apple 公证。

**4. 找到入口。** 点击屏幕右上方菜单栏的星光图标。澄空没有常驻 Dock 图标，也不会打开独立主窗口。

<a id="first-run"></a>
## 第一次清理

1. 点星光图标，等顶部出现「已扫描」。**已选可清理** 是本次可移动的估算量，「磁盘可用」是当前剩余空间。
2. 点右上角滑杆按钮，选择保留 **7、14 或 30 天**。想先小范围试用，可以选 30 天。
3. 返回「日常缓存」，滚动列表。左侧圆圈控制整类勾选，点击类别名称可按大小查看文件，点击文件可在访达中定位。当前版本按类别清理，不能单独排除其中一个文件。
4. 带锁的项目表示关联应用仍在运行。比如 Chrome 有 540 MB 缓存，带锁时这部分不会计入当前合计。用 ⌘Q 退出 Chrome，再点左下角刷新。
5. 点「查看并清理」，核对每一类的容量和跳过状态。点「取消」可返回。只有点「移入废纸篓」后才会移动文件。
6. 等待重新扫描。建议先确认常用应用工作正常，再决定如何处理废纸篓里的内容。

> 移入废纸篓的文件仍占用磁盘。不要为了清理缓存而误删废纸篓里还想保留的其他文件。

<a id="scope"></a>
## 会处理哪些文件

澄空只检查当前用户目录中的指定位置和文件名规则。下表中的路径均相对于 `~`。日常扫描跳过符号链接、多重硬链接、空文件及不属于当前用户的文件。

| 类型 | 扫描范围 | 使用提醒 |
| --- | --- | --- |
| npm | `.npm/_cacache` 下的内容缓存和符合规则的临时文件 | 不动项目的 `node_modules` |
| VS Code | `Library/Application Support/Code` 下的扩展安装包、网页与脚本缓存 | 不动已安装扩展和用户设置 |
| Chrome | `Library/Caches/Google/Chrome` 下默认及编号配置的网页与脚本缓存 | 不处理书签、历史记录、Cookie |
| Claude | `Library/Application Support/Claude` 和 `Claude-3p` 的网页与脚本缓存 | 不处理会话目录 |
| Antigravity | `Library/Application Support/antigravity` 的网页与脚本缓存 | 不动工作区文件 |
| pip | `Library/Caches/pip/http-v2` 下成对的元数据和响应体 | 不动虚拟环境 |
| Homebrew | `Library/Caches/Homebrew/downloads` 中指定格式的安装包和压缩包 | 不卸载软件 |

文件的创建、修改和访问时间都要早于保留期限。系统记录的访问时间可能不精确。清理前会重新扫描，并复查文件身份、大小和修改时间。日常缓存按逻辑大小估算，实际释放量可能不同。

澄空会检查上述四款图形应用是否运行。**npm、pip 和 Homebrew 的命令行任务没有运行锁**，请等安装或更新结束再清理。需要离线开发时，建议取消勾选相关类别，避免下次使用时重新下载依赖。

<a id="schedule"></a>
## 每周自动清理和偏好设置

<p align="center">
  <img src="docs/images/weekly.png" width="40%" alt="自动清理开启前的范围确认">
  &nbsp;
  <img src="docs/images/settings.png" width="40%" alt="偏好设置中的保留天数、流光和登录启动选项">
</p>

- **开启**。先在「日常缓存」选择类别和保留期限，再打开「每周自动清理」。核对范围后点击「开启每周自动清理」。首次执行在 7 天后，后续执行不再逐次询问。
- **调整范围**。自动清理沿用当时勾选的类别和保留期限。带锁的类别如果保持勾选，将来应用退出后也可能被处理。希望永久排除某一类时，请取消勾选。
- **执行时间**。运行时约每半小时检查一次，唤醒、启动或关闭面板时也会检查。到期且面板关闭时执行。错过计划会在下次满足条件时补做。偏好设置会显示下次计划和最近一次日常清理结果。
- **暂停**。关闭首页自动清理开关，或取消所有类别。只退出应用会推迟计划，重新打开后仍可能补做。
- **登录时启动**。在偏好设置里独立开启。如有提示，请在系统设置的登录项中允许澄空。关掉登录启动不会取消自动清理计划。
- **减少动画**。关闭「流光跑马灯」，或使用系统的「减弱动态效果」。玻璃按钮支持指针悬停和按压反馈。

<a id="xcode"></a>
## 单独复核 Xcode 目录

<p align="center">
  <img src="docs/images/xcode.png" width="40%" alt="Xcode 复核页按目录显示调试支持文件和模块缓存">
  &nbsp;
  <img src="docs/images/directory.png" width="40%" alt="确认单个设备调试目录前查看路径和影响">
</p>

**待复核占用不等于建议删除的容量。** 这里按磁盘块估算目录占用，不受 7、14、30 天限制，也不会加入自动清理。

| 目录 | 建议 |
| --- | --- |
| `DerivedData/ModuleCache.noindex`、`DerivedData/SDKExplicitPrecompiledModules` | 可以重建。清理后首次编译可能变慢。 |
| `iOS DeviceSupport`、`watchOS DeviceSupport` 中有完成标记的设备目录 | 真机调试或解析旧版崩溃报告时可能需要。恢复时可能要重新连接对应系统版本的设备，不确定就保留。 |

1. 退出 Xcode，停止终端中的编译和真机调试。
2. 切到「Xcode 复核」，点一个目录，查看完整路径和影响。可以点「在访达中显示」检查内容。
3. 选择「保留并返回」或「将此目录移入废纸篓」。程序会复查目录快照和常见构建进程。目录已变化或检测到占用时会停止移动。

此入口一次移动整个选中目录。它不会清空全部 DerivedData，也不处理 Archives、模拟器或项目源码。

<a id="restore"></a>
## 找回文件

| 情况 | 操作 |
| --- | --- |
| 日常缓存 | 打开废纸篓，找到以「澄空」开头、带日期和编号的文件夹。里面保留了相对于个人主目录的路径。退出相关应用，按原路径放回需要的文件。若已生成同名新文件，请先保留新版。 |
| Xcode 目录 | 目录按原名直接进入废纸篓。先退出 Xcode，在访达的废纸篓中选中原目录，使用「放回」。 |
| 日常清理中断 | 若首页出现「打开暂存文件夹」，点击检查。也可以在访达按 ⇧⌘G，输入 `~/Library/Application Support/LumaBar` 查找。发生移动错误后每周自动清理会关闭。 |

例如，归集文件夹中的 `Library/Caches/Homebrew/downloads` 对应 `~/Library/Caches/Homebrew/downloads`。若看不到 `.npm` 等隐藏目录，在访达按 ⇧⌘. 切换显示。废纸篓清空后，澄空无法恢复这些文件。

<a id="faq"></a>
## 常见问题

**为什么显示 0 MB？** 检查类别是否勾选、关联应用是否已退出，以及缓存是否达到保留期限。部分目录不可读或应用使用自定义缓存路径时，也可能没有结果。

**如何更新或卸载？** 更新前先退出澄空。用 Git 安装的用户可在源码目录运行 `git pull --ff-only` 和 `./build.sh`，再替换原应用。卸载时先关闭自动清理和登录启动，在偏好设置中退出，确认暂存目录里没有待恢复的文件，再把应用移入废纸篓。

**数据会上传吗？** 扫描和清理都在本机执行。应用没有联网或遥测功能。设置和最近一次日常清理摘要保存在本机。

<a id="dev"></a>
## 开发与测试

| 命令 | 用途 |
| --- | --- |
| `./build.sh --test` | 使用临时目录和模拟废纸篓验证范围、保留期限、链接、并发变化、失败恢复与 Xcode 保护规则。 |
| `./build.sh` | 测试通过后构建并签名 `build/澄空.app`。 |
| `./build.sh --preview` | 在 Mac 图形会话中用示例数据渲染各页面 PNG，重新打包图标并构建应用。此选项额外需要 Python 3。 |

[Engine.swift](Engine.swift) 定义日常扫描和移动规则，[Review.swift](Review.swift) 单独处理 Xcode 目录。[Model.swift](Model.swift) 负责计划和状态，[Main.swift](Main.swift) 管理菜单栏入口，[Panel.swift](Panel.swift) 与 [Aurora.swift](Aurora.swift) 实现面板和动效。

欢迎通过 [Issues](https://github.com/CaptSteven/LumaBar/issues) 报告问题。请附 macOS 版本、芯片类型、复现步骤和预期结果。分享截图前请遮住用户名、设备和项目路径。新增清理规则时，请一并提供需要保留的反例测试。

## 许可证

[MIT License](LICENSE) © 2026 CaptSteven
