<div align="center">

# DeepSeek 桌面翻译工具（Zig 版）

**选中任意文字 → 按 `Ctrl+Shift+T` → 翻译结果原地替换。**

*Select any text → press `Ctrl+Shift+T` → the translation replaces it in place.*

一个用纯 Zig + Win32 API 写的轻量翻译小工具：常驻系统托盘，全局快捷键触发，
调用 DeepSeek（默认 `deepseek-v4-flash`）把中文翻成地道口语化英文，**翻译完直接替换你选中的文字**，
不用切换窗口、不用复制粘贴。

A tiny, dependency-free Windows tray app built with pure Zig + Win32 API.
Press one hotkey anywhere, and your selected text is translated in place by DeepSeek —
no window to switch to, no copy-paste dance.

[![Zig](https://img.shields.io/badge/Zig-0.16.0-f7a41d?logo=zig&logoColor=white)](https://ziglang.org)
[![Platform](https://img.shields.io/badge/Platform-Windows-0078D4?logo=windows&logoColor=white)](https://github.com/yxlwfds/DeepSeekTranslatorZig)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)
[![Binary size](https://img.shields.io/badge/Binary-2.2_MB-blueviolet)](#-快速开始)

</div>

---

## 🎬 效果演示 / Demo

```
你在写邮件，选中这句中文：
  「这个方案我觉得不太行，能不能再想想别的办法？」
按下 Ctrl+Shift+T —— 选中文字原地变成：
  "I don't think this plan really works. Could we brainstorm a bit more?"
全程不离开当前窗口，不用开任何翻译软件。
```

> 📸 想要 GIF/截图占位：欢迎 PR 补充 `docs/demo.gif` 与 `docs/screenshot.png`！

---

## ✨ 功能特性

- 🖱️ **选中即译**：在任意应用（浏览器、Word、微信、记事本、IDE……）里选中文字，按快捷键即可翻译。
- 🔄 **原地替换**：译文直接替换选中文本，告别「复制→切窗→粘贴→再粘贴回来」的四段式操作。
- 📌 **托盘常驻**：右下角图标，右键菜单含 **设置 / 暂停-恢复 / 退出**，并显示当前模型与快捷键；双击图标直接打开设置。
- ⌨️ **全局可改快捷键**：默认 `Ctrl+Shift+T`，设置里改成任意 `ctrl/alt/shift/win` 组合 + 字母/数字/F1–F24。
- 🔧 **全图形化配置**：API Key、Base URL、模型、温度、提示词、超时、是否自动复制译文 —— 都在原生 GUI 里改。
- 🎯 **口语化翻译**：内置针对「自然、地道、口语化英文」优化的提示词，也可自定义。
- 🛡️ **错误透明**：服务端真实报错（如 `model_not_found`、`invalid_api_key`）会原样透传到托盘气泡，而不是一句写死的猜测。
- ⚡ **轻量原生**：纯 Zig + Win32 API，单 exe **2.2 MB**（相比 Python 版打包后的 ~15 MB 小了约 7 倍），零运行时依赖，启动即用。

---

## 📊 与 Python 版对比

| | Python 版 | **Zig 版（本项目）** |
|---|---|---|
| 语言 | Python + PyQt | Zig 0.16 + Win32 |
| 体积 | ~15 MB（PyInstaller 打包） | **2.2 MB** |
| 运行时依赖 | 需 Python 环境 / 打包 | **无**，单 exe |
| HTTPS | `requests` 第三方库 | 系统 WinHTTP |
| GUI | PyQt5 | Win32 原生控件 |
| 功能 | 一致 | 一致（移植自 Python 版） |

---

## 📁 项目结构

```
DeepSeekTranslatorZig/
├── build.zig                 # 构建脚本：subsystem=.windows，链接 winhttp/user32/shell32/gdi32/ole32/kernel32
├── src/
│   ├── main.zig              # 入口 + 托盘消息循环 + 翻译流程编排
│   ├── win32.zig             # 所有 Win32 外部函数/常量/结构体声明（集中复用）
│   ├── config.zig            # 配置读写（存于 %USERPROFILE%\.deepseek_translator\config.json）
│   ├── http.zig              # WinHTTP 封装：HTTPS POST JSON 请求
│   ├── translator.zig        # DeepSeek API 调用 + 响应解析 + 友好错误透传
│   ├── clipboard_util.zig    # SendInput 模拟 Ctrl+C/V + 剪贴板保存/还原
│   ├── hotkey.zig            # 解析快捷键字符串 + RegisterHotKey
│   ├── tray.zig              # Shell_NotifyIconW 托盘 + 右键菜单 + 气泡通知
│   ├── settings_dialog.zig   # Win32 原生设置窗口（API Key/模型/快捷键/温度/提示词）
│   └── icon.zig              # GDI 运行时绘制托盘图标（蓝底白字「T」）
├── test_api_endpoint.ps1     # 手动验证 API 端点连通性的小脚本
└── README.md
```

---

## 🚀 快速开始

### 0. 直接下载（推荐不想编译的同学）

前往 [Releases](../../releases) 下载 `DeepSeekTranslator.exe`，双击运行即可，跳到 **第 3 步**。

### 1. 安装 Zig 0.16

```cmd
winget install zig.zig
```

或从 https://ziglang.org/download/ 下载 `zig-x86_64-windows-0.16.0.zip` 解压并加入 PATH。

### 2. 编译

```cmd
git clone https://github.com/yxlwfds/DeepSeekTranslatorZig.git
cd DeepSeekTranslatorZig
zig build -Doptimize=ReleaseFast
```

产物：`zig-out\bin\DeepSeekTranslator.exe`（2.2 MB）

### 3. 运行 & 配置

双击 `DeepSeekTranslator.exe`，右下角托盘出现蓝底白字「T」图标。

首次运行未配置 API Key，会弹气泡提示。**右键托盘图标 → 设置...**（或双击图标），填写：

- **API Key**：在 https://platform.deepseek.com/ 申请
- **模型**：默认 `deepseek-v4-flash`（见下方说明）
- 其余项保持默认即可

### 4. 使用

1. 在任意应用中**选中**一段中文（或任意源语言）。
2. 按 `Ctrl+Shift+T`。
3. 选中的文字会被原地替换成口语化英文译文。

> 💡 想顺便把译文也复制到剪贴板？在设置里勾选 **自动复制译文**。

---

## 🤖 关于模型 `deepseek-v4-flash`

本工具默认模型设为 **`deepseek-v4-flash`**，这是 DeepSeek 官方当前推荐的模型名，快、便宜、翻译质量好，适合实时翻译场景。

DeepSeek 官方模型命名近期有一次调整，了解一下能少踩坑：

| 模型名 | 状态 | 说明 |
|---|---|---|
| `deepseek-v4-flash` | ✅ **当前推荐**（默认） | 非思考模式，快、便宜，**最适合翻译** |
| `deepseek-v4-pro` | ✅ 可用 | 更强，按需选择 |
| `deepseek-chat` | ⚠️ 将于 **2026/07/24 23:59（北京时间）** 弃用 | 旧名，对应 v4-flash 非思考模式 |
| `deepseek-reasoner` | ⚠️ 将于 **2026/07/24 23:59（北京时间）** 弃用 | 旧名，对应 v4-flash 思考模式；带推理，慢且贵，**不适合实时翻译** |

> 参考：[DeepSeek API 文档](https://api-docs.deepseek.com/zh-cn/)

如果你的账号尚未开通 `deepseek-v4-flash`、或想用兼容端点（如某些第三方中转），在 **设置 → 模型** 里改成 `deepseek-chat` 即可，其它配置无需改动。

---

## 🛠️ 构建选项

```cmd
zig build                              # Debug 构建
zig build -Doptimize=ReleaseFast       # 发布构建（更小更快，推荐）
zig build run                          # 编译并直接运行
zig build test                         # 运行单元测试（translator.zig 的 splitUrl 回归测试等）
```

---

## ⚙️ 工作原理

1. **托盘常驻**：创建隐藏消息窗口 + `Shell_NotifyIconW` 添加托盘图标，主线程跑 `GetMessage` 消息循环。
2. **全局快捷键**：`RegisterHotKey` 注册 `Ctrl+Shift+T`，按下时窗口收到 `WM_HOTKEY`。
3. **获取选中文本**：保存剪贴板 → 模拟 `Ctrl+C`（`SendInput`）→ 读取剪贴板 → 还原。
   - 注入按键前会**等待修饰键物理松开**，避免残留的 Shift 把 `Ctrl+C` 污染成 `Ctrl+Shift+C`（浏览器会解释成「审查元素」，导致复制失败）。
4. **调用 DeepSeek API**：用 WinHTTP 发起 HTTPS POST 到 `/chat/completions`，全程 UTF-8。
5. **替换选中文本**：把译文写入剪贴板 → 模拟 `Ctrl+V` → 还原剪贴板。
6. **翻译在独立线程**：`std.Thread.spawn` 避免阻塞消息循环，原子标志 `busy` 防重入。

> ⚠️ 因此，按下快捷键到译文返回之间**不要点击其它地方**，否则选区会丢失，替换会失败。

---

## 🔒 隐私

- API Key 存储在 `%USERPROFILE%\.deepseek_translator\config.json`（明文，仅本机可读）。
- 选中的文字会发送到 DeepSeek 服务器进行翻译；如果你在设置里改了 Base URL，则发送到你填写的端点。
- **不收集任何遥测数据**，不向第三方上报任何信息。

---

## 📝 配置文件示例

`C:\Users\<你>\.deepseek_translator\config.json`：

```json
{
  "api_key": "sk-xxxxxxxxxxxxxxxx",
  "base_url": "https://api.deepseek.com",
  "model": "deepseek-v4-flash",
  "prompt": "你是一个专业的中英口语化翻译助手……",
  "hotkey": "ctrl+shift+t",
  "temperature": 0.7,
  "auto_copy": false,
  "timeout": 30.0
}
```

字段说明：

| 字段 | 默认值 | 说明 |
|---|---|---|
| `api_key` | `""` | DeepSeek API Key，必填 |
| `base_url` | `https://api.deepseek.com` | API 地址，可填中转/代理 |
| `model` | `deepseek-v4-flash` | 模型名 |
| `prompt` | 内置口语化翻译提示词 | 系统提示词，可自定义 |
| `hotkey` | `ctrl+shift+t` | 快捷键，支持 ctrl/alt/shift/win + 字母/数字/F1–F24 |
| `temperature` | `0.7` | 采样温度 |
| `auto_copy` | `false` | 翻译后是否把译文也写入剪贴板 |
| `timeout` | `30.0` | 请求超时（秒） |

> 设置窗口里修改的值会自动写入此文件，无需手动编辑。

---

## 🐛 常见问题

**Q: 按快捷键没反应？**
- 确认托盘图标存在且未被「暂停」。
- 部分应用（如部分游戏、UAC 提权的程序）会拦截全局快捷键，需**以管理员身份运行**。
- 检查快捷键是否与其它软件冲突，可在设置中改键。

**Q: 翻译失败提示 `model_not_found` / `invalid_api_key`？**
- 工具会把服务端的真实报错透传到气泡。`invalid_api_key` → 检查 API Key 是否正确、是否有余额。
- `model_not_found` → 你的账号可能尚未开通 `deepseek-v4-flash`，把模型改成 `deepseek-chat` 试试（见上方模型说明）。

**Q: 替换没生效，反而粘贴了原文？**
- 按下快捷键到译文返回之间请不要点击别处。某些应用（如 PDF 阅读器）选区不持久，可能不适用替换模式。

**Q: 剪贴板内容被改了？**
- 工具会保存并还原原剪贴板，但极少数情况下（如翻译过程中用户主动复制）还原会失败。

**Q: 只能中文翻英文吗？**
- 默认提示词面向「中→英」。在设置里把提示词改成你想要的语种/风格即可，比如让它中→日、英→中，或限定专业术语。

---

## 🛣️ 路线图 / Roadmap

- [ ] 多语言翻译方向切换（中→英 / 英→中 / 自定义语言对）
- [ ] 浮动小窗口模式（替换之外，可选弹窗显示译文，便于对比）
- [ ] 历史记录（本地保存最近 N 条翻译）
- [ ] 开机自启
- [ ] 多模型支持（OpenAI 兼容端点、其它国产模型）
- [ ] 快捷键支持更多按键（方向键、符号键等）

> 欢迎在 [Issues](../../issues) 提需求或认领任务。

---

## 🤝 贡献 / Contributing

欢迎提 Issue 和 PR！无论是修 bug、加功能、改提示词、补文档截图，还是优化某个文件，都非常欢迎。

- 提 PR 前建议先开 Issue 讨论方向，避免重复劳动。
- 代码请保持现有风格：每个 `.zig` 文件顶部有说明注释，集中复用 `win32.zig` 里的声明。
- `zig build test` 能跑通是最低要求。

---

## 📜 技术栈

- **语言**：Zig 0.16.0
- **TLS/HTTPS**：WinHTTP API（`winhttp.dll`，系统自带）
- **托盘**：`Shell_NotifyIconW`（`shell32`）
- **快捷键**：`RegisterHotKey`（`user32`）
- **按键模拟**：`SendInput`（`user32`）
- **设置 GUI**：Win32 原生控件（`CreateWindowExW` + STATIC/EDIT/BUTTON/COMBOBOX）
- **JSON**：`std.json`（解析）+ 手写转义（序列化）
- **配置存储**：Win32 `CreateFileW`/`ReadFile`/`WriteFile`

---

## 📄 开源协议

[MIT License](./LICENSE) —— 随便用，欢迎 Star ⭐ 让更多人看到。

如果这个工具帮到了你，欢迎在 [Discussions](../../discussions) 留言或开 Issue 反馈使用场景，这是持续维护的动力。

## 🙏 致谢

- [DeepSeek](https://www.deepseek.com/) —— 提供高质量、低成本的翻译模型
- [Zig](https://ziglang.org/) —— 让写出 2.2 MB 无依赖原生程序成为可能
- 原 Python 版 `DeepSeekTranslator/` —— 本项目的产品逻辑与提示词移植自它
