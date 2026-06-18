# DeepSeek 桌面翻译工具（Zig 版）

选中任意中文 → 按 `Ctrl+Shift+T` → 自动调用 DeepSeek 翻译成口语化英文并**原地替换**选中文本。常驻系统托盘，支持自定义快捷键、模型、提示词。

用 **Zig 0.16.0** 从零编写，零运行时依赖，单 exe 仅 **2.2 MB**（相比 Python 版打包后的 15 MB 小了 7 倍）。所有 Windows API 直接通过 `@extern` 声明调用，TLS 用系统内置 WinHTTP，无需任何第三方库。

## ✨ 功能特性

- 🖱️ **选中即译**：在任意应用（浏览器、Word、微信、记事本、IDE……）中选中文字，按快捷键即可翻译。
- 🔄 **原地替换**：翻译结果直接替换选中的中文，无需复制粘贴。
- 📌 **托盘常驻**：右下角托盘图标，菜单含 设置 / 暂停-恢复 / 退出。
- ⌨️ **全局快捷键**：默认 `Ctrl+Shift+T`，可在设置中修改。
- 🔧 **可配置**：API Key、Base URL、模型、温度、提示词全部可在图形界面修改。
- 🎯 **口语化翻译**：内置针对「地道口语化英文」优化的提示词，可自定义。
- ⚡ **轻量原生**：纯 Zig + Win32 API，单文件 2.2 MB，启动即用，无需安装运行时。

## 📁 项目结构

```
DeepSeekTranslatorZig/
├── build.zig                 # 构建脚本：subsystem=.windows，链接 winhttp/user32/shell32/gdi32/ole32
├── src/
│   ├── main.zig              # 入口 + 托盘消息循环 + 翻译流程编排
│   ├── win32.zig             # 所有 Win32 外部函数/常量/结构体声明（集中复用）
│   ├── config.zig            # 配置读写（存于 ~/.deepseek_translator/config.json）
│   ├── http.zig              # WinHTTP 封装：HTTPS POST JSON 请求
│   ├── translator.zig        # DeepSeek API 调用 + 响应解析 + 友好错误
│   ├── clipboard_util.zig    # SendInput 模拟 Ctrl+C/V + 剪贴板保存/还原
│   ├── hotkey.zig            # 解析快捷键字符串 + RegisterHotKey
│   ├── tray.zig              # Shell_NotifyIconW 托盘 + 右键菜单 + 气泡通知
│   ├── settings_dialog.zig   # Win32 原生设置窗口（API Key/模型/快捷键/温度/提示词）
│   └── icon.zig              # GDI 运行时绘制托盘图标（蓝底白字）
└── README.md
```

## 🚀 快速开始

### 1. 安装 Zig 0.16

```cmd
winget install zig.zig
```

或从 https://ziglang.org/download/ 下载 `zig-x86_64-windows-0.16.0.zip` 解压并加入 PATH。

### 2. 编译

```cmd
cd DeepSeekTranslatorZig
zig build
```

产物：`zig-out\bin\DeepSeekTranslator.exe`（2.2 MB）

### 3. 运行

双击 `DeepSeekTranslator.exe`，右下角托盘出现蓝底白字「T」图标。

首次运行未配置 API Key，请右键托盘图标 → **设置...** → 填写：
- **API Key**：在 https://platform.deepseek.com/ 申请
- **模型**：默认 `deepseek-v4-flash`（见下方说明）

### 4. 使用

1. 在任意应用中**选中**一段中文。
2. 按 `Ctrl+Shift+T`。
3. 选中的文字会被替换成口语化英文译文。

## ⚠️ 关于模型名 `deepseek-v4-flash`

按需求，默认模型设为 `deepseek-v4-flash`。**但需要提醒**：截至编写时，DeepSeek 官方 API 并未提供该模型名，调用会返回 `model_not_found` 错误（届时会通过托盘通知提示，并建议改为 deepseek-chat）。

官方目前可用的模型：
- `deepseek-chat`（对应 DeepSeek-V3，**推荐用于翻译**：快、便宜、质量好）
- `deepseek-reasoner`（对应 DeepSeek-R1，带推理，慢且贵，不适合实时翻译）

遇到模型错误时，右键托盘 → **设置...** → 把「模型」改为 `deepseek-chat` 即可。

## 🛠️ 构建选项

```cmd
zig build              # Debug 构建
zig build -Doptimize=ReleaseFast   # 发布构建（更小更快）
zig build run          # 编译并直接运行
```

## ⚙️ 工作原理

1. **托盘常驻**：创建隐藏消息窗口 + `Shell_NotifyIconW` 添加托盘图标，主线程跑 `GetMessage` 消息循环。
2. **全局快捷键**：`RegisterHotKey` 注册 `Ctrl+Shift+T`，按下时窗口收到 `WM_HOTKEY`。
3. **获取选中文本**：保存剪贴板 → 模拟 `Ctrl+C`（`SendInput`）→ 读取剪贴板 → 还原。
4. **调用 DeepSeek API**：用 WinHTTP 发起 HTTPS POST 到 `/v1/chat/completions`，全程 UTF-8。
5. **替换选中文本**：把译文写入剪贴板 → 模拟 `Ctrl+V` → 还原剪贴板。
6. **翻译在独立线程**：`std.Thread.spawn` 避免阻塞消息循环，原子标志防重入。

> 因此，按下快捷键后**不要点击其它地方**，否则选区会丢失，替换会失败。

## 🔒 隐私

- API Key 存储在 `C:\Users\<你>\.deepseek_translator\config.json`（明文，仅本机可读）。
- 选中的文字会发送到 DeepSeek 服务器进行翻译。
- 不收集任何遥测数据。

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

## 🐛 常见问题

**Q: 按快捷键没反应？**
- 确认托盘图标存在且未被「暂停」。
- 部分应用（如部分游戏、UAC 提权的程序）会拦截全局快捷键，需**以管理员身份运行**。
- 检查快捷键是否与其它软件冲突，可在设置中改键。

**Q: 翻译失败提示 model_not_found？**
- 把模型改为 `deepseek-chat`。

**Q: 替换没生效，反而粘贴了原文？**
- 按下快捷键到译文返回之间请不要点击别处。某些应用（如 PDF 阅读器）选区不持久，可能不适用替换模式。

**Q: 剪贴板内容被改了？**
- 工具会保存并还原原剪贴板，但极少数情况下（如翻译过程中用户主动复制）还原会失败。

## 📜 技术栈

- **语言**：Zig 0.16.0
- **TLS/HTTPS**：WinHTTP API（`winhttp.dll`，系统自带）
- **托盘**：`Shell_NotifyIconW`（`shell32`）
- **快捷键**：`RegisterHotKey`（`user32`）
- **按键模拟**：`SendInput`（`user32`）
- **设置 GUI**：Win32 原生控件（`CreateWindowExW` + STATIC/EDIT/BUTTON/COMBOBOX）
- **JSON**：`std.json`（解析）+ 手写转义（序列化）
- **配置存储**：Win32 `CreateFileW`/`ReadFile`/`WriteFile`
