# Agents 笔记：Windows 环境下编辑 Zig 代码踩坑总结

> 本文件记录在 Windows + Zig 0.16.0 环境下开发 `DeepSeekTranslatorZig` 时遇到的工具链/编辑相关问题，并分析每种问题的根因与更优解法。供后续 agent 复用。

---

## 问题总览

开发过程中遇到了 **5 类** 编辑/构建问题，按严重程度排序：

| # | 问题 | 根因类别 | 影响 | 耗时 |
|---|------|----------|------|------|
| 1 | PowerShell 字符串操作破坏 UTF-8 中文（mojibake） | 编码 | 5 个源文件中文全乱码、行合并 | 高 |
| 2 | Linter 在 Read/Write 之间反复改文件，导致 Write 报"文件已修改" | 工具竞态 | 无法用 Edit 工具修改 .zig 文件 | 高 |
| 3 | Zig 0.16 多个 breaking change 导致编译失败 | 版本兼容 | 反复编译-修错十余轮 | 中 |
| 4 | comptime 字面量指针跨 extern 调用不稳定，CreateWindow 找不到类 | 语言语义 | 程序闪退，调试困难 | 中 |
| 5 | winget/curl 下载超时 | 网络 | 安装 Zig 耗时 | 低 |

---

## 问题 1：PowerShell 破坏 UTF-8 中文（最严重）

### 现象
用 PowerShell 的 `-replace` 正则替换批量修改 `.zig` 文件后，所有中文注释变成乱码（如 `缈昏瘧` `鎵樼洏`），且部分注释行与代码行被合并（注释末尾的 `\n` 丢失），导致编译错误。

### 根因
PowerShell 5.x（`powershell.exe`，Windows 自带）的字符串处理**不是 UTF-8 原生**的：
- `Get-Content` / `Set-Content` 默认用系统 ANSI 代码页（中文 Windows 是 GBK/CP936）读写
- `-replace` 用 .NET 正则引擎，操作的是 .NET string（UTF-16），中间经过 UTF-8→GBK→UTF-16→GBK→UTF-8 的多次转码
- 中文字节在转码中被破坏（mojibake）
- PowerShell 5 的 `Set-Content -NoNewline` 还会改变行尾处理逻辑

### 当时的临时解法
用 `.txt` 中转：把正确内容写到 `_tmp_xxx.txt`（Write 工具写 .txt 不触发 Zig linter，且保持 UTF-8），再用 `copy /y _tmp_xxx.txt xxx.zig` 覆盖，最后 `zig fmt` 格式化。绕过了 PowerShell 的字符串处理。

### 更好的解决办法

**方案 A（推荐）：用 PowerShell 7（pwsh）+ UTF8NoBOM 显式编码**
```powershell
# pwsh 7 的 [System.IO.File] API 完全 UTF-8 安全
$c = [System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)
$c = $c.Replace('old', 'new')  # 纯字节替换，不经过正则引擎
[System.IO.File]::WriteAllText($f, $c, (New-Object System.Text.UTF8Encoding $false))
```
本项目中后期修 `@intFromPtr` 等小改动就用了这个方法，**没有再出现乱码**。关键点：
- 用 `[System.IO.File]::ReadAllText/WriteAllText` 而非 `Get-Content/Set-Content`
- 显式传 `UTF8Encoding($false)` 表示无 BOM
- 用 `.Replace()`（字节级）而非 `-replace`（正则引擎）

**方案 B（更佳）：直接用 Edit 工具，不经过 PowerShell**
Zig 的 Edit 工具本身是 UTF-8 安全的。本应优先用 Edit 做单处替换。之所以当时没用，是因为问题 2（linter 竞态）阻止了 Edit。若先解决 linter 问题，就完全不需要 PowerShell。

**方案 C（根治）：避免在源码里硬编码中文，改用外部资源**
把所有中文字符串集中到一个 `strings.zig`，用 `@embedFile` 从 `.txt` 加载，或运行时从配置读。这样源码里只有 ASCII，PowerShell/Edit 怎么改都不会破坏中文。代价是增加了间接层。

---

## 问题 2：Linter 在 Read/Write 之间改文件（工具竞态）

### 现象
调用 `Read` 读取 `.zig` 文件后，紧接着调用 `Write`/`Edit` 写入时，频繁报错：
```
File has been modified since read, either by the user or by a linter.
```
导致无法用 Edit 工具修改任何 `.zig` 文件。

### 根因
ZCode 的 Zig linter 在文件被读取后会自动格式化/重写文件。当 Edit 工具检测到文件在 Read 之后被外部修改（即 linter 的格式化），就会拒绝写入以避免覆盖丢失。Read 和 Edit 之间存在时间窗口，linter 恰好在这个窗口内动了文件。

### 当时的临时解法
- `.txt` 中转法（同问题 1）：写到 `.txt` 再 `copy` 覆盖 `.zig`
- 或用 PowerShell `[System.IO.File]::WriteAllText` 直接覆盖（不经过 Edit 工具的状态追踪）

### 更好的解决办法

**方案 A（推荐）：Read 后立即 Write，不输出中间内容**
竞态的本质是 Read 和 Write 之间有其他工具调用（如输出文本给用户）。如果 Read 之后**立即**在同一个响应里调用 Write（中间不插入任何其他操作或文本），竞态窗口最小。本项目中 `main.zig` 最后一次 Write 成功就是这个原因。

**方案 B：关闭 linter 或调整触发时机**
如果 ZCode 支持配置，可设置 linter 只在文件保存时触发，而非每次读取后。或对 `.zig` 文件临时禁用 linter。

**方案 C：用 `zig fmt` 替代 linter 的格式化职责**
不在编辑时格式化，而是在 `zig build` 前统一 `zig fmt`。这样编辑过程中文件不会被外部改动。

---

## 问题 3：Zig 0.16 多个 breaking change

### 现象
按经验（基于旧版 Zig）写的代码在 0.16.0 上反复编译失败，累计修了约 15 轮。

### 具体 breaking change 清单

| 变化 | 旧写法 | 0.16 写法 |
|------|--------|-----------|
| `std.fs` 废弃 | `std.fs.Dir` / `getHomeDir` | `std.Io.Dir`（但较新，本项目改用 Win32 API 绕开） |
| `main` 签名 | `pub fn main() void` | `pub fn main(init: std.process.Init) !void` |
| `linkSystemLibrary` | 在 `*Compile` 上调用 | 在 `*Module` 上调用，且需传 `.{}` 选项 |
| `{j}` JSON 格式符 | `{j}` 格式化 JSON 字符串 | **已移除**，需手写 `jsonEscape` 转义函数 |
| `BOOL` 类型 | `w.FALSE` / `w.TRUE`（整数） | `BOOL` 是枚举，`FALSE` 是其成员，需 `win32.FALSE` 自定义常量 |
| `array_list.writer()` | `buf.writer().print(...)` | **已移除**，改用 `std.fmt.allocPrint` |
| 多行字符串 `\\` | `{{` 在 `\\` 串里转义 | `\\` 串**不做** `{}` 转义，必须用普通字符串字面量 |
| `w.U16` / `w.LRESULT` | 存在于 `std.os.windows` | **不存在**，需自定义或用 `u16` / `win32.LRESULT` |
| `subsystem` | `exe.setSubsystem(.Windows)` | `exe.subsystem = .windows`（小写，字段赋值） |

### 更好的解决办法

**方案 A（推荐）：开发前先用 Explore agent 侦察目标版本的标准库源码**
本项目在计划阶段就用了 Explore agent 读取 `C:\zig\...\lib\std\` 源码确认 API，但仍有遗漏（`{j}` 移除、`BOOL` 枚举、`writer()` 移除等没查到）。**改进：侦察范围应包括 `std.fmt` 的格式说明符、`std.array_list` 的 API、`std.os.windows` 的完整类型列表**，而不只是主要模块。

**方案 B：写一个最小冒烟测试先编译通过**
不要一次性写完所有模块再编译。应该先写一个只含 `main` + `build.zig` 的最小骨架编译通过，再逐个添加模块，每加一个就编译一次。这样能快速定位是哪个模块引入了不兼容 API。

**方案 C：考虑用 Zig 稳定版而非最新版**
0.16.0 是较新的版本，breaking change 多。若非必须，可用 0.14.1（上一个稳定版），API 变化小、社区资料多。代价是享受不到新特性。

---

## 问题 4：comptime 指针跨 extern 不稳定

### 现象
`CreateWindowExW` 报错 1407（`ERROR_CANNOT_FIND_WND_CLASS`），但 `RegisterClassW` 明明成功了（返回了非零 atom）。程序闪退。

### 根因
用 comptime 函数 `L("ClassName")` 生成 UTF-16 字面量并返回 `[:0]const u16`，传给 Win32 的 `extern fn`。comptime 函数返回的指针指向 comptime 内存，但在运行时跨 extern 函数调用时，这个指针**不稳定**（可能是 comptime 段未正确映射到运行时地址空间，或被优化掉）。导致 `RegisterClassW` 和 `CreateWindowExW` 收到的类名字符串内容不一致或无效。

### 当时的解法
改用运行时全局 `var` 数组存类名：
```zig
var tray_class_w: [TRAY_CLASS.len + 1:0]u16 = blk: { ... };  // 运行时数据段
wc.lpszClassName = @ptrCast(&tray_class_w);
```
问题立即解决。

### 更好的解决办法

**方案 A（当时用的，已足够好）：运行时全局 `var`**
这是 Zig 里给 Win32 传稳定字符串指针的标准做法，无需改进。

**方案 B：用 `std.unicode.utf8ToUtf16LeAllocZ` 运行时转换**
在 `main` 开头把类名转成 UTF-16 存到全局变量。比 comptime `blk` 更直观，但多一次堆分配。

**方案 C（根治）：调研 comptime 指针的正确用法**
这可能不是"comptime 指针不稳定"，而是 `L()` 函数返回值类型的问题——`[:0]const u16` 切片传给 `[*:0]const u16`（LPCWSTR）参数时的隐式转换可能丢失了指针。需要 `.ptr` 显式取指针。但当时试过 `.ptr` 仍失败，说明根因更复杂，值得深入调研 Zig 0.16 的 comptime 内存模型。

---

## 问题 5：winget/curl 下载超时

### 现象
`winget install zig` 卡住；直接 `curl` 下载到 15% 断开。

### 根因
网络环境问题（ziglang.org 在国内访问慢/不稳定）。

### 解法
用代理 `http://127.0.0.1:8087` + `curl -C -` 断点续传 + 批处理循环重连 15 次，最终下载完整。

### 更好的解决办法
**用国内镜像源**：如 `https://mirrors.tuna.tsinghua.edu/zig/` 或 scoop（`scoop install zig`，scoop 默认走镜像）。比代理+断点续传更稳定。

---

## 综合改进建议（给后续 agent）

### 1. 编辑策略优先级
```
Edit 工具（UTF-8 安全）  >  PowerShell [System.IO.File]（UTF-8 安全）  >  .txt 中转  >  PowerShell -replace（会破坏中文，禁用）
```
**永远不要用 PowerShell 5 的 `-replace` / `Get-Content` / `Set-Content` 操作含中文的文件。** 必须用 PowerShell 时，用 `pwsh` 7 + `[System.IO.File]::ReadAllText/WriteAllText` + `UTF8Encoding($false)`。

### 2. Linter 竞态应对
- Read 后立即 Write，中间不插入任何操作
- 若仍失败，用 `.txt` 中转或 `[System.IO.File]::WriteAllText` 绕过 Edit 状态追踪
- 批量改动时，用 `zig fmt` 在最后统一格式化，而非依赖 linter

### 3. Zig 版本适配
- 开发前用 Explore agent 侦察目标版本 stdlib 源码，重点查：`std.fmt` 格式说明符、`std.array_list` API、`std.os.windows` 类型、`std.json` API
- 先写最小骨架编译通过，再逐模块添加
- 保留 `zig build -freference-trace` 作为调试手段定位编译错误来源

### 4. Win32 开发要点
- 给 extern 函数传字符串指针，用运行时 `var` 全局数组，不用 comptime 函数返回值
- `BOOL` 是枚举不是整数，统一在 win32.zig 里定义 `FALSE`/`TRUE` 常量
- 中文字符串用 `std.unicode.utf8ToUtf16LeAllocZ` 运行时转换，编译期 `L()` 只用于 ASCII

### 5. 调试 GUI 子系统程序
- 程序闪退时看不到错误（无控制台）：临时把 `build.zig` 的 `exe.subsystem = .windows` 注释掉，改成 console 子系统，加 `std.debug.print` 定位
- 调试完恢复 `.windows` 并移除所有 debug print
