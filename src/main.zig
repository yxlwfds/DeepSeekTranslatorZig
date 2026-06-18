//! DeepSeek 桌面翻译工具主程序（Zig 版）。
//! 工作流：
//! 1. 启动后在系统托盘显示图标。
//! 2. 注册全局快捷键（默认 Ctrl+Shift+T）。
//! 3. 按下快捷键 -> 获取选中文本 -> 调 DeepSeek 翻译 -> 替换选中文本。
//! 4. 托盘菜单：设置 / 暂停-恢复 / 退出。

const std = @import("std");
const win32 = @import("win32.zig");
const w = std.os.windows;
const config = @import("config.zig");
const http = @import("http.zig");
const translator = @import("translator.zig");
const clipboard_util = @import("clipboard_util.zig");
const hotkey = @import("hotkey.zig");
const icon = @import("icon.zig");
const tray_mod = @import("tray.zig");
const settings = @import("settings_dialog.zig");

const TRAY_CLASS = "DeepSeekTrayWindow";

// 运行时全局缓冲区存类名（UTF-16LE，含 \0），确保传给 Win32 的指针稳定。
// 不能用 comptime 函数返回的指针——跨 extern 调用时不稳定，会导致 CreateWindow 找不到类。
var tray_class_w: [TRAY_CLASS.len + 1:0]u16 = blk: {
    var buf: [TRAY_CLASS.len + 1:0]u16 = undefined;
    for (TRAY_CLASS, 0..) |c, i| buf[i] = c;
    buf[TRAY_CLASS.len] = 0;
    break :blk buf;
};

var g_app: *App = undefined;

const App = struct {
    allocator: std.mem.Allocator,
    cfg: config.Config,
    tray: tray_mod.Tray,
    hwnd: w.HWND,
    hinstance: w.HINSTANCE,
    arena: std.heap.ArenaAllocator,
    busy: std.atomic.Value(bool) = std.atomic.Value(bool).init(false),
    quitting: bool = false,
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;

    var arena = std.heap.ArenaAllocator.init(gpa);
    errdefer arena.deinit();
    const arena_alloc = arena.allocator();
    const cfg = config.load(arena_alloc) catch config.Config{};

    const hinstance_raw = win32.GetModuleHandleW(null) orelse return;
    const hinstance: w.HINSTANCE = @ptrCast(hinstance_raw);

    var app = App{
        .allocator = gpa,
        .cfg = cfg,
        .tray = undefined,
        .hwnd = undefined,
        .hinstance = hinstance,
        .arena = arena,
    };
    g_app = &app;

    registerTrayClass(hinstance);

    const hwnd = win32.CreateWindowExW(
        0,
        @ptrCast(&tray_class_w),
        L("DeepSeekTray").ptr,
        0,
        0,
        0,
        0,
        0,
        null,
        null,
        hinstance,
        null,
    ) orelse return;
    app.hwnd = hwnd;

    app.tray = .{
        .hwnd = hwnd,
        .hicon = undefined,
        .hinstance = hinstance,
        .enabled = true,
        .nid = undefined,
    };
    app.tray.add(gpa) catch {};

    registerHotkey();

    if (!app.cfg.isValid()) {
        app.tray.notify(gpa, "DeepSeek 翻译", "未配置 API Key，请右键托盘「设置」填写", false);
    }

    var msg: win32.MSG = undefined;
    while (true) {
        const ret = win32.GetMessageW(&msg, null, 0, 0);
        if (ret == win32.FALSE) break;
        _ = win32.TranslateMessage(&msg);
        _ = win32.DispatchMessageW(&msg);
        if (app.quitting) break;
    }

    hotkey.unregister(hwnd, tray_mod.HOTKEY_ID);
    app.tray.remove();
    app.arena.deinit();
}

fn registerTrayClass(hinstance: w.HINSTANCE) void {
    var wc: win32.WNDCLASSW = std.mem.zeroes(win32.WNDCLASSW);
    wc.style = 0;
    wc.lpfnWndProc = trayWndProc;
    wc.hInstance = hinstance;
    wc.lpszClassName = @ptrCast(&tray_class_w);
    _ = win32.RegisterClassW(&wc);
}

fn registerHotkey() void {
    hotkey.register(g_app.hwnd, tray_mod.HOTKEY_ID, g_app.cfg.hotkey) catch {
        g_app.tray.notify(g_app.allocator, "快捷键注册失败", g_app.cfg.hotkey, true);
    };
}

fn trayWndProc(hwnd: ?w.HWND, msg: w.UINT, wp: win32.WPARAM, lp: win32.LPARAM) callconv(.winapi) win32.LRESULT {
    switch (msg) {
        tray_mod.WM_TRAY => {
            const mouse_msg: u16 = @truncate(@as(usize, @bitCast(lp)) & 0xFFFF);
            switch (mouse_msg) {
                win32.WM_RBUTTONUP => {
                    const cmd = g_app.tray.popupMenu(g_app.allocator, g_app.cfg.model, g_app.cfg.hotkey);
                    handleMenuCommand(cmd);
                },
                win32.WM_LBUTTONDBLCLK => {
                    openSettings();
                },
                else => {},
            }
            return 0;
        },
        win32.WM_HOTKEY => {
            const id: c_int = @intCast(wp);
            if (id == tray_mod.HOTKEY_ID) {
                onHotkey();
            }
            return 0;
        },
        tray_mod.WM_DO_TRANSLATE => {
            spawnTranslateThread();
            return 0;
        },
        tray_mod.WM_OPEN_SETTINGS => {
            openSettings();
            return 0;
        },
        tray_mod.WM_QUIT_APP => {
            doQuit();
            return 0;
        },
        win32.WM_DESTROY => {
            win32.PostQuitMessage(0);
            return 0;
        },
        else => {},
    }
    return win32.DefWindowProcW(hwnd, msg, wp, lp);
}

fn handleMenuCommand(cmd: u16) void {
    switch (cmd) {
        tray_mod.IDM_SETTINGS => openSettings(),
        tray_mod.IDM_TOGGLE => {
            g_app.tray.enabled = !g_app.tray.enabled;
            const t: []const u8 = if (g_app.tray.enabled) "已启用" else "已暂停";
            g_app.tray.notify(g_app.allocator, "DeepSeek 翻译", t, false);
        },
        tray_mod.IDM_QUIT => doQuit(),
        else => {},
    }
}

fn onHotkey() void {
    if (!g_app.tray.enabled) return;
    spawnTranslateThread();
}

fn spawnTranslateThread() void {
    if (g_app.busy.cmpxchgStrong(false, true, .seq_cst, .seq_cst) != null) {
        return;
    }
    const t = std.Thread.spawn(.{}, translateFlow, .{}) catch {
        g_app.busy.store(false, .seq_cst);
        g_app.tray.notify(g_app.allocator, "DeepSeek 翻译", "无法启动翻译线程", true);
        return;
    };
    t.detach();
}

fn translateFlow() void {
    defer g_app.busy.store(false, .seq_cst);
    const a = g_app.allocator;

    const selection = clipboard_util.getSelection(a) catch {
        g_app.tray.notify(a, "DeepSeek 翻译", "获取选中文本失败", true);
        return;
    };
    defer a.free(selection);

    if (selection.len == 0) {
        g_app.tray.notify(a, "没有选中文本", "请先选中要翻译的文字再按快捷键", false);
        return;
    }
    if (!g_app.cfg.isValid()) {
        g_app.tray.notify(a, "未配置 API Key", "请在托盘菜单「设置」里填写 DeepSeek API Key", true);
        return;
    }

    win32.Sleep(150);

    var err_detail: ?[]u8 = null;
    const result = translator.translate(selection, g_app.cfg, a, &err_detail) catch |err| {
        // err_detail 由 translate 在 ApiError 时填充，这里消费完即释放。
        defer if (err_detail) |d| a.free(d);
        if (err == error.ApiError) {
            // 把服务端真实报错（如 model_not_found、invalid_api_key）透传给用户，
            // 不再用一句写死的猜测性提示。
            const detail = err_detail orelse "未知错误";
            const msg = std.fmt.allocPrint(a, "API 返回错误：{s}", .{detail}) catch null;
            if (msg) |m| {
                defer a.free(m);
                g_app.tray.notify(a, "翻译失败", m, true);
            } else {
                g_app.tray.notify(a, "翻译失败", "API 返回错误", true);
            }
        } else {
            g_app.tray.notify(a, "翻译失败", errMsg(err), true);
        }
        return;
    };
    defer a.free(result);

    clipboard_util.replaceSelection(result, a);

    if (g_app.cfg.auto_copy) {
        clipboard_util.copyToClipboard(result, a);
    }
}

fn errMsg(err: translator.TranslationError) []const u8 {
    return switch (err) {
        error.EmptyInput => "没有选中文本",
        error.NetworkFailed => "网络请求失败，请检查网络或代理",
        // ApiError 的真实信息已在调用处透传，这里只是兜底。
        error.ApiError => "API 返回错误",
        error.ParseFailed => "解析返回结果失败",
        error.EmptyResult => "返回结果为空",
        error.OutOfMemory => "内存不足",
        error.InvalidUtf8 => "文本编码错误",
    };
}

fn openSettings() void {
    const saved = settings.show(g_app.allocator, g_app.hwnd, &g_app.cfg);
    if (saved) {
        hotkey.unregister(g_app.hwnd, tray_mod.HOTKEY_ID);
        registerHotkey();
        g_app.tray.notify(g_app.allocator, "DeepSeek 翻译", "设置已保存", false);
    }
}

fn doQuit() void {
    g_app.quitting = true;
    win32.PostQuitMessage(0);
}

fn L(comptime s: []const u8) [:0]const u16 {
    // 返回顶层 const 全局存储的切片，保证跨 extern 调用指针稳定。
    // 不能返回局部 `var buf` 的地址——Debug 下那是栈上临时，内容会是垃圾。
    const Storage = struct {
        const buf: [s.len + 1:0]u16 = blk: {
            var b: [s.len + 1:0]u16 = undefined;
            for (s, 0..) |c, i| {
                std.debug.assert(c < 128);
                b[i] = c;
            }
            b[s.len] = 0;
            break :blk b;
        };
    };
    return Storage.buf[0..s.len :0];
}
