//! 设置对话框：用 Win32 原生控件写一个表单。
//! 对应 Python 版 settings_dialog.py。
//! 控件：API Key(密码框+显示勾选) / Base URL / 模型 / 快捷键 / 温度 / 系统提示词(多行) /
//!       恢复默认提示词按钮 / 保存 / 取消。

const std = @import("std");
const win32 = @import("win32.zig");
const w = std.os.windows;
const config = @import("config.zig");

// 控件 ID
const IDC_KEY_LABEL: c_int = 100;
const IDC_KEY_EDIT: c_int = 101;
const IDC_KEY_SHOW: c_int = 102;
const IDC_URL_LABEL: c_int = 103;
const IDC_URL_EDIT: c_int = 104;
const IDC_MODEL_LABEL: c_int = 105;
const IDC_MODEL_COMBO: c_int = 106;
const IDC_HK_LABEL: c_int = 107;
const IDC_HK_EDIT: c_int = 108;
const IDC_HK_LABEL_HINT: c_int = 109;
const IDC_TEMP_LABEL: c_int = 110;
const IDC_TEMP_EDIT: c_int = 111;
const IDC_PROMPT_LABEL: c_int = 112;
const IDC_PROMPT_EDIT: c_int = 113;
const IDC_PROMPT_RESET: c_int = 114;
const IDC_SAVE: c_int = 200;
const IDC_CANCEL: c_int = 201;

const DLG_CLASS = "DeepSeekSettingsDlg";

// Win32 消息常量
const WM_GETTEXTLENGTH: w.UINT = 0x000E;
const WM_GETTEXT: w.UINT = 0x000D;
const CB_ADDSTRING: w.UINT = 0x0143;
const CB_GETCURSEL: w.UINT = 0x0147;
const CB_GETLBTEXT: w.UINT = 0x0148;
const CB_GETLBTEXTLEN: w.UINT = 0x0149;
const CB_SETCURSEL: w.UINT = 0x014E;

const SWP_NOMOVE: w.UINT = 0x0002;
const SWP_NOSIZE: w.UINT = 0x0001;
const SWP_NOZORDER: w.UINT = 0x0004;
const SWP_FRAMECHANGED: w.UINT = 0x0020;

var g_dlg: ?*SettingsDialog = null;
var g_arena: ?std.heap.ArenaAllocator = null;

pub const SettingsDialog = struct {
    hwnd: w.HWND,
    parent: ?w.HWND,
    cfg: *config.Config,
    allocator: std.mem.Allocator,
    saved: bool = false,
};

extern "user32" fn SetWindowPos(
    hWnd: w.HWND,
    hWndInsertAfter: ?w.HWND,
    X: c_int,
    Y: c_int,
    cx: c_int,
    cy: c_int,
    uFlags: w.UINT,
) callconv(.winapi) w.BOOL;

/// 运行时把 UTF-8 转 UTF-16LE，分配在 arena 上。失败返回空串指针。
fn wz(text: []const u8) [:0]const u16 {
    const a = g_arena.?.allocator();
    return win32.toWide(a, text) catch &empty_w;
}

const empty_w: [1:0]u16 = .{0};

/// 打开设置对话框（模态）。保存则写回 cfg，返回 true。
pub fn show(allocator: std.mem.Allocator, parent: ?w.HWND, cfg: *config.Config) bool {
    const hinstance_raw = win32.GetModuleHandleW(null) orelse return false;
    const hinstance: w.HINSTANCE = @ptrCast(hinstance_raw);

    var arena = std.heap.ArenaAllocator.init(allocator);
    g_arena = arena;
    defer {
        g_arena = null;
        arena.deinit();
    }

    registerClass(hinstance);

    var dlg = SettingsDialog{
        .hwnd = undefined,
        .parent = parent,
        .cfg = cfg,
        .allocator = allocator,
        .saved = false,
    };
    g_dlg = &dlg;

    if (parent) |p| _ = win32.EnableWindow(p, win32.FALSE);

    const title_w = wz("DeepSeek 翻译 - 设置");
    const class_w = L(DLG_CLASS);
    const hwnd = win32.CreateWindowExW(
        win32.WS_EX_DLGMODALFRAME,
        class_w,
        title_w.ptr,
        win32.WS_OVERLAPPEDWINDOW & ~@as(w.DWORD, 0x00010000),
        win32.CW_USEDEFAULT,
        win32.CW_USEDEFAULT,
        580,
        580,
        parent,
        null,
        hinstance,
        null,
    ) orelse {
        if (parent) |p| _ = win32.EnableWindow(p, win32.TRUE);
        g_dlg = null;
        return false;
    };
    dlg.hwnd = hwnd;

    createControls(hwnd, hinstance);
    fillControls(&dlg);

    _ = win32.ShowWindow(hwnd, win32.SW_SHOW);
    if (win32.GetDlgItem(hwnd, IDC_KEY_EDIT)) |e| {
        _ = win32.SetFocus(e);
    }

    var msg: win32.MSG = undefined;
    while (true) {
        const ret = win32.GetMessageW(&msg, null, 0, 0);
        if (ret == win32.FALSE) break;
        if (win32.IsDialogMessageW(hwnd, &msg) != win32.FALSE) continue;
        _ = win32.TranslateMessage(&msg);
        _ = win32.DispatchMessageW(&msg);
        if (g_dlg == null) break;
    }

    if (parent) |p| _ = win32.EnableWindow(p, win32.TRUE);
    return dlg.saved;
}

fn registerClass(hinstance: w.HINSTANCE) void {
    var wc: win32.WNDCLASSW = std.mem.zeroes(win32.WNDCLASSW);
    wc.style = win32.CS_HREDRAW | win32.CS_VREDRAW;
    wc.lpfnWndProc = dlgProc;
    wc.hInstance = hinstance;
    wc.hIcon = win32.LoadIconW(null, win32.IDI_APPLICATION);
    wc.hCursor = win32.LoadCursorW(null, win32.IDC_ARROW);
    wc.hbrBackground = @ptrFromInt(@as(usize, @intCast(win32.COLOR_WINDOW + 1)));
    wc.lpszClassName = L(DLG_CLASS);
    _ = win32.RegisterClassW(&wc);
}

fn createControls(hwnd: w.HWND, hinstance: w.HINSTANCE) void {
    const x: c_int = 20;
    var y: c_int = 18;
    const label_w: c_int = 90;
    const edit_w: c_int = 440;
    const row_h: c_int = 26;
    const gap: c_int = 12;

    _ = createStatic(hwnd, hinstance, "API Key：", x, y, label_w, 20, IDC_KEY_LABEL);
    _ = createEdit(hwnd, hinstance, "", x + label_w, y - 3, edit_w - 90, 22, IDC_KEY_EDIT, true);
    _ = createCheckbox(hwnd, hinstance, "显示", x + label_w + edit_w - 80, y - 3, 70, 22, IDC_KEY_SHOW);
    y += row_h + gap;

    _ = createStatic(hwnd, hinstance, "Base URL：", x, y, label_w, 20, IDC_URL_LABEL);
    _ = createEdit(hwnd, hinstance, "", x + label_w, y - 3, edit_w, 22, IDC_URL_EDIT, false);
    y += row_h + gap;

    _ = createStatic(hwnd, hinstance, "模型：", x, y, label_w, 20, IDC_MODEL_LABEL);
    _ = createCombo(hwnd, hinstance, x + label_w, y - 3, edit_w, IDC_MODEL_COMBO);
    y += row_h + gap;

    _ = createStatic(hwnd, hinstance, "快捷键：", x, y, label_w, 20, IDC_HK_LABEL);
    _ = createEdit(hwnd, hinstance, "", x + label_w, y - 3, 200, 22, IDC_HK_EDIT, false);
    _ = createStatic(hwnd, hinstance, "格式: ctrl+shift+t", x + label_w + 210, y, 220, 20, IDC_HK_LABEL_HINT);
    y += row_h + gap;

    _ = createStatic(hwnd, hinstance, "温度(0-1)：", x, y, label_w, 20, IDC_TEMP_LABEL);
    _ = createEdit(hwnd, hinstance, "", x + label_w, y - 3, 80, 22, IDC_TEMP_EDIT, false);
    y += row_h + gap;

    _ = createStatic(hwnd, hinstance, "系统提示词：", x, y, label_w, 20, IDC_PROMPT_LABEL);
    _ = createMultilineEdit(hwnd, hinstance, "", x + label_w, y - 3, edit_w, 150, IDC_PROMPT_EDIT);
    y += 150 + gap;

    _ = createButton(hwnd, hinstance, "恢复默认提示词", x + label_w, y, 140, 26, IDC_PROMPT_RESET, false);
    y += 36;

    _ = createButton(hwnd, hinstance, "保存", x + label_w, y, 100, 30, IDC_SAVE, true);
    _ = createButton(hwnd, hinstance, "取消", x + label_w + 110, y, 100, 30, IDC_CANCEL, false);
}

fn fillControls(dlg: *SettingsDialog) void {
    const a = dlg.allocator;
    setDlgItemUtf8(dlg.hwnd, IDC_KEY_EDIT, dlg.cfg.api_key, a);
    setDlgItemUtf8(dlg.hwnd, IDC_URL_EDIT, dlg.cfg.base_url, a);
    setDlgItemUtf8(dlg.hwnd, IDC_HK_EDIT, dlg.cfg.hotkey, a);

    var temp_buf: [32]u8 = undefined;
    const temp_str = std.fmt.bufPrint(&temp_buf, "{d}", .{dlg.cfg.temperature}) catch "0.7";
    setDlgItemUtf8(dlg.hwnd, IDC_TEMP_EDIT, temp_str, a);
    setDlgItemUtf8(dlg.hwnd, IDC_PROMPT_EDIT, dlg.cfg.prompt, a);

    const models = [_][]const u8{ "deepseek-v4-flash", "deepseek-chat", "deepseek-reasoner" };
    const aa = g_arena.?.allocator();
    if (win32.GetDlgItem(dlg.hwnd, IDC_MODEL_COMBO)) |combo| {
        for (models) |m| {
            const mw = win32.toWide(aa, m) catch continue;
            _ = win32.SendMessageW(combo, CB_ADDSTRING, 0, @intCast(@intFromPtr(mw.ptr)));
        }
        var sel: i32 = -1;
        for (models, 0..) |m, i| {
            if (std.mem.eql(u8, m, dlg.cfg.model)) {
                sel = @intCast(i);
                break;
            }
        }
        if (sel == -1) {
            if (win32.toWide(aa, dlg.cfg.model) catch null) |mw| {
                _ = win32.SendMessageW(combo, CB_ADDSTRING, 0, @intCast(@intFromPtr(mw.ptr)));
                sel = @intCast(models.len);
            }
        }
        _ = win32.SendMessageW(combo, CB_SETCURSEL, @intCast(sel), 0);
    }
}

// ---------- 控件创建辅助 ----------

fn createStatic(hwnd: w.HWND, hinst: w.HINSTANCE, text: []const u8, x: c_int, y: c_int, cw: c_int, ch: c_int, id: c_int) ?w.HWND {
    const tw = wz(text);
    return win32.CreateWindowExW(
        0,
        L("STATIC"),
        tw.ptr,
        win32.WS_CHILD | win32.WS_VISIBLE | win32.SS_LEFT,
        x,
        y,
        cw,
        ch,
        hwnd,
        @ptrFromInt(@as(usize, @intCast(id))),
        hinst,
        null,
    );
}

fn createEdit(hwnd: w.HWND, hinst: w.HINSTANCE, text: []const u8, x: c_int, y: c_int, cw: c_int, ch: c_int, id: c_int, password: bool) ?w.HWND {
    var style: w.DWORD = win32.WS_CHILD | win32.WS_VISIBLE | win32.WS_BORDER | win32.ES_AUTOHSCROLL | win32.WS_TABSTOP;
    if (password) style |= win32.ES_PASSWORD;
    const tw = wz(text);
    return win32.CreateWindowExW(
        win32.WS_EX_DLGMODALFRAME,
        L("EDIT"),
        tw.ptr,
        style,
        x,
        y,
        cw,
        ch,
        hwnd,
        @ptrFromInt(@as(usize, @intCast(id))),
        hinst,
        null,
    );
}

fn createMultilineEdit(hwnd: w.HWND, hinst: w.HINSTANCE, text: []const u8, x: c_int, y: c_int, cw: c_int, ch: c_int, id: c_int) ?w.HWND {
    const style: w.DWORD = win32.WS_CHILD | win32.WS_VISIBLE | win32.WS_BORDER | win32.ES_MULTILINE | win32.ES_AUTOVSCROLL | win32.ES_WANTRETURN | win32.ES_NOHIDESEL | win32.WS_VSCROLL | win32.WS_TABSTOP;
    const tw = wz(text);
    return win32.CreateWindowExW(
        win32.WS_EX_DLGMODALFRAME,
        L("EDIT"),
        tw.ptr,
        style,
        x,
        y,
        cw,
        ch,
        hwnd,
        @ptrFromInt(@as(usize, @intCast(id))),
        hinst,
        null,
    );
}

fn createCombo(hwnd: w.HWND, hinst: w.HINSTANCE, x: c_int, y: c_int, cw: c_int, id: c_int) ?w.HWND {
    const style: w.DWORD = win32.WS_CHILD | win32.WS_VISIBLE | win32.CBS_DROPDOWN | win32.CBS_AUTOHSCROLL | win32.WS_TABSTOP;
    return win32.CreateWindowExW(
        0,
        L("COMBOBOX"),
        null,
        style,
        x,
        y,
        cw,
        200,
        hwnd,
        @ptrFromInt(@as(usize, @intCast(id))),
        hinst,
        null,
    );
}

fn createCheckbox(hwnd: w.HWND, hinst: w.HINSTANCE, text: []const u8, x: c_int, y: c_int, cw: c_int, ch: c_int, id: c_int) ?w.HWND {
    const style: w.DWORD = win32.WS_CHILD | win32.WS_VISIBLE | win32.BS_AUTOCHECKBOX | win32.WS_TABSTOP;
    const tw = wz(text);
    return win32.CreateWindowExW(
        0,
        L("BUTTON"),
        tw.ptr,
        style,
        x,
        y,
        cw,
        ch,
        hwnd,
        @ptrFromInt(@as(usize, @intCast(id))),
        hinst,
        null,
    );
}

fn createButton(hwnd: w.HWND, hinst: w.HINSTANCE, text: []const u8, x: c_int, y: c_int, cw: c_int, ch: c_int, id: c_int, default_btn: bool) ?w.HWND {
    var style: w.DWORD = win32.WS_CHILD | win32.WS_VISIBLE | win32.BS_PUSHBUTTON | win32.WS_TABSTOP;
    if (default_btn) style |= win32.BS_DEFPUSHBUTTON;
    const tw = wz(text);
    return win32.CreateWindowExW(
        0,
        L("BUTTON"),
        tw.ptr,
        style,
        x,
        y,
        cw,
        ch,
        hwnd,
        @ptrFromInt(@as(usize, @intCast(id))),
        hinst,
        null,
    );
}

// ---------- 窗口过程 ----------

fn dlgProc(hwnd: ?w.HWND, msg: w.UINT, wp: win32.WPARAM, lp: win32.LPARAM) callconv(.winapi) win32.LRESULT {
    switch (msg) {
        win32.WM_COMMAND => {
            const id: u16 = @truncate(wp & 0xFFFF);
            const code: u16 = @truncate((wp >> 16) & 0xFFFF);
            if (code == win32.BN_CLICKED) {
                switch (id) {
                    IDC_SAVE => {
                        onSave();
                        return 0;
                    },
                    IDC_CANCEL => {
                        closeDialog();
                        return 0;
                    },
                    IDC_PROMPT_RESET => {
                        if (g_dlg) |dlg| {
                            setDlgItemUtf8(dlg.hwnd, IDC_PROMPT_EDIT, config.DEFAULT_PROMPT, dlg.allocator);
                        }
                        return 0;
                    },
                    IDC_KEY_SHOW => {
                        if (g_dlg) |dlg| {
                            if (win32.GetDlgItem(dlg.hwnd, IDC_KEY_SHOW)) |chk| {
                                const checked = win32.SendMessageW(chk, win32.BM_GETCHECK, 0, 0) == win32.BST_CHECKED;
                                if (win32.GetDlgItem(dlg.hwnd, IDC_KEY_EDIT)) |ed| {
                                    var style: w.DWORD = win32.WS_CHILD | win32.WS_VISIBLE | win32.WS_BORDER | win32.ES_AUTOHSCROLL | win32.WS_TABSTOP;
                                    if (!checked) style |= win32.ES_PASSWORD;
                                    _ = win32.SetWindowLongPtrW(ed, win32.GWL_STYLE, @intCast(style));
                                    _ = SetWindowPos(ed, null, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED);
                                }
                            }
                        }
                        return 0;
                    },
                    else => {},
                }
            }
        },
        win32.WM_CLOSE => {
            closeDialog();
            return 0;
        },
        win32.WM_DESTROY => {
            g_dlg = null;
            return 0;
        },
        else => {},
    }
    return win32.DefWindowProcW(hwnd, msg, wp, lp);
}

fn onSave() void {
    const dlg = g_dlg orelse return;
    const a = dlg.allocator;

    const key = getDlgItemUtf8(dlg.hwnd, IDC_KEY_EDIT, a) catch return;
    defer a.free(key);
    const key_trim = std.mem.trim(u8, key, " \t");
    if (key_trim.len == 0) {
        warnBox(dlg.hwnd, "请填写 API Key");
        return;
    }

    const temp_str = getDlgItemUtf8(dlg.hwnd, IDC_TEMP_EDIT, a) catch return;
    defer a.free(temp_str);
    const temp = std.fmt.parseFloat(f64, std.mem.trim(u8, temp_str, " \t")) catch {
        warnBox(dlg.hwnd, "温度必须是 0~1 之间的数字");
        return;
    };
    if (temp < 0.0 or temp > 1.0) {
        warnBox(dlg.hwnd, "温度必须是 0~1 之间的数字");
        return;
    }

    const url = getDlgItemUtf8(dlg.hwnd, IDC_URL_EDIT, a) catch return;
    defer a.free(url);
    const model = getComboSel(dlg.hwnd, IDC_MODEL_COMBO, a) catch return;
    defer a.free(model);
    const hk = getDlgItemUtf8(dlg.hwnd, IDC_HK_EDIT, a) catch return;
    defer a.free(hk);
    const prompt = getDlgItemUtf8(dlg.hwnd, IDC_PROMPT_EDIT, a) catch return;
    defer a.free(prompt);

    const pa = std.heap.page_allocator;
    const url_trim = std.mem.trim(u8, url, " \t");
    const hk_trim = std.mem.trim(u8, hk, " \t");
    const prompt_trim = std.mem.trim(u8, prompt, " \t\r\n");

    dlg.cfg.api_key = pa.dupe(u8, key_trim) catch return;
    dlg.cfg.base_url = pa.dupe(u8, if (url_trim.len > 0) url_trim else "https://api.deepseek.com") catch return;
    dlg.cfg.model = pa.dupe(u8, if (model.len > 0) model else "deepseek-v4-flash") catch return;
    dlg.cfg.hotkey = pa.dupe(u8, if (hk_trim.len > 0) hk_trim else "ctrl+shift+t") catch return;
    dlg.cfg.temperature = temp;
    dlg.cfg.prompt = pa.dupe(u8, if (prompt_trim.len > 0) prompt_trim else config.DEFAULT_PROMPT) catch return;

    config.save(dlg.cfg.*, a) catch {};

    dlg.saved = true;
    closeDialog();
}

fn warnBox(hwnd: w.HWND, msg: []const u8) void {
    const a = g_arena.?.allocator();
    const mw = win32.toWide(a, msg) catch return;
    const tw = win32.toWide(a, "提示") catch return;
    _ = win32.MessageBoxW(hwnd, mw.ptr, tw.ptr, win32.MB_ICONWARNING | win32.MB_OK);
}

fn closeDialog() void {
    const dlg = g_dlg orelse return;
    _ = win32.DestroyWindow(dlg.hwnd);
    g_dlg = null;
}

// ---------- 控件读写辅助 ----------

fn setDlgItemUtf8(hwnd: w.HWND, id: c_int, text: []const u8, allocator: std.mem.Allocator) void {
    const w_text = win32.toWide(allocator, text) catch return;
    defer allocator.free(w_text);
    _ = win32.SetDlgItemTextW(hwnd, id, w_text.ptr);
}

fn getDlgItemUtf8(hwnd: w.HWND, id: c_int, allocator: std.mem.Allocator) ![]u8 {
    const edit = win32.GetDlgItem(hwnd, id) orelse return try allocator.dupe(u8, "");
    const len = win32.SendMessageW(edit, WM_GETTEXTLENGTH, 0, 0);
    if (len == 0) return try allocator.dupe(u8, "");
    const wlen: usize = @intCast(len);
    const wbuf = try allocator.alloc(u16, wlen + 1);
    defer allocator.free(wbuf);
    const got = win32.SendMessageW(edit, WM_GETTEXT, @intCast(wbuf.len), @intCast(@intFromPtr(wbuf.ptr)));
    if (got == 0) return try allocator.dupe(u8, "");
    return try win32.fromWide(allocator, wbuf[0..@intCast(got)]);
}

fn getComboSel(hwnd: w.HWND, id: c_int, allocator: std.mem.Allocator) ![]u8 {
    const combo = win32.GetDlgItem(hwnd, id) orelse return try allocator.dupe(u8, "deepseek-v4-flash");
    const sel = win32.SendMessageW(combo, CB_GETCURSEL, 0, 0);
    if (sel < 0) return try allocator.dupe(u8, "deepseek-v4-flash");
    const wlen_raw = win32.SendMessageW(combo, CB_GETLBTEXTLEN, @intCast(sel), 0);
    if (wlen_raw < 0) return try allocator.dupe(u8, "deepseek-v4-flash");
    const wlen: usize = @intCast(wlen_raw);
    const wbuf = try allocator.alloc(u16, wlen + 1);
    defer allocator.free(wbuf);
    const got = win32.SendMessageW(combo, CB_GETLBTEXT, @intCast(sel), @intCast(@intFromPtr(wbuf.ptr)));
    if (got < 0) return try allocator.dupe(u8, "deepseek-v4-flash");
    return try win32.fromWide(allocator, wbuf[0..@intCast(got)]);
}

// 编译期 UTF-16 字面量（仅 ASCII）。
// 注意：不能像最初版本那样返回局部 `var buf` 的地址——在 Debug 构建下那是栈上
// 临时缓冲，函数返回后内容是垃圾，会导致 RegisterClassW / CreateWindowExW 收到
// 错误的类名（控件一个都建不出来，设置窗口表现为「打不开」或一片空白）。
// 这里借助匿名 struct 的顶层 const 字段为每个 comptime 字符串实例化出独立的
// 全局存储，指针与内容在运行时稳定，且相同字符串复用同一地址。
fn L(comptime s: []const u8) [:0]const u16 {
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
