//! 系统托盘：隐藏窗口 + Shell_NotifyIcon + 右键菜单 + 气泡通知。
//! 对应 Python 版 main.py 中的托盘逻辑。

const std = @import("std");
const win32 = @import("win32.zig");
const w = std.os.windows;
const icon = @import("icon.zig");

pub const WM_TRAY = win32.WM_APP + 1;

// 菜单命令 ID
pub const IDM_SETTINGS: u16 = 1001;
pub const IDM_TOGGLE: u16 = 1002;
pub const IDM_QUIT: u16 = 1003;

// 热键 ID
pub const HOTKEY_ID: c_int = 9001;

// 自定义消息：主线程通知
pub const WM_DO_TRANSLATE: w.UINT = win32.WM_APP + 2;
pub const WM_OPEN_SETTINGS: w.UINT = win32.WM_APP + 3;
pub const WM_QUIT_APP: w.UINT = win32.WM_APP + 4;

pub const Tray = struct {
    hwnd: w.HWND,
    hicon: w.HICON,
    hinstance: w.HINSTANCE,
    enabled: bool = true,
    /// 通知用的 NOTIFYICONDATAW（复用，避免每次分配）。
    nid: win32.NOTIFYICONDATAW,

    /// 添加托盘图标。需在创建隐藏窗口后调用。
    pub fn add(self: *Tray, allocator: std.mem.Allocator) !void {
        self.hicon = icon.create();

        const tip_w = try win32.toWide(allocator, "DeepSeek 翻译");
        defer allocator.free(tip_w);
        var nid: win32.NOTIFYICONDATAW = std.mem.zeroes(win32.NOTIFYICONDATAW);
        nid.cbSize = win32.NOTIFYICONDATAW_SIZE;
        nid.hWnd = self.hwnd;
        nid.uID = 1;
        nid.uFlags = win32.NIF_MESSAGE | win32.NIF_ICON | win32.NIF_TIP;
        nid.uCallbackMessage = WM_TRAY;
        nid.hIcon = self.hicon;
        const copy_len = @min(tip_w.len, 127);
        @memcpy(nid.szTip[0..copy_len], tip_w[0..copy_len]);
        nid.szTip[copy_len] = 0;
        self.nid = nid;

        if (win32.Shell_NotifyIconW(win32.NIM_ADD, &self.nid) == win32.FALSE) {
            return error.TrayAddFailed;
        }
    }

    /// 删除托盘图标（退出时调用）。
    pub fn remove(self: *Tray) void {
        _ = win32.Shell_NotifyIconW(win32.NIM_DELETE, &self.nid);
        icon.destroy(self.hicon);
    }

    /// 弹出气泡通知。
    pub fn notify(self: *Tray, allocator: std.mem.Allocator, title: []const u8, msg: []const u8, is_error: bool) void {
        const title_w = win32.toWide(allocator, title) catch return;
        defer allocator.free(title_w);
        const msg_w = win32.toWide(allocator, msg) catch return;
        defer allocator.free(msg_w);

        var nid = self.nid;
        nid.uFlags = win32.NIF_INFO;
        nid.dwInfoFlags = if (is_error) win32.NIIF_ERROR else win32.NIIF_INFO;

        const tlen = @min(title_w.len, 63);
        @memcpy(nid.szInfoTitle[0..tlen], title_w[0..tlen]);
        nid.szInfoTitle[tlen] = 0;

        const mlen = @min(msg_w.len, 255);
        @memcpy(nid.szInfo[0..mlen], msg_w[0..mlen]);
        nid.szInfo[mlen] = 0;

        _ = win32.Shell_NotifyIconW(win32.NIM_MODIFY, &nid);
    }

    /// 在光标位置弹出右键菜单，返回用户选择的命令 ID（0 表示未选）。
    pub fn popupMenu(self: *Tray, allocator: std.mem.Allocator, model: []const u8, hotkey: []const u8) u16 {
        const menu = CreatePopupMenu() orelse return 0;
        defer _ = DestroyMenu(menu);

        const settings_w = win32.toWide(allocator, "设置...") catch return 0;
        defer allocator.free(settings_w);
        const toggle_text = if (self.enabled) "暂停" else "恢复";
        const toggle_w = win32.toWide(allocator, toggle_text) catch return 0;
        defer allocator.free(toggle_w);
        const model_label = std.fmt.allocPrint(allocator, "模型：{s}", .{model}) catch return 0;
        defer allocator.free(model_label);
        const model_w = win32.toWide(allocator, model_label) catch return 0;
        defer allocator.free(model_w);
        const hk_label = std.fmt.allocPrint(allocator, "快捷键：{s}", .{hotkey}) catch return 0;
        defer allocator.free(hk_label);
        const hk_w = win32.toWide(allocator, hk_label) catch return 0;
        defer allocator.free(hk_w);
        const quit_w = win32.toWide(allocator, "退出") catch return 0;
        defer allocator.free(quit_w);

        _ = AppendMenuW(menu, 0, IDM_SETTINGS, settings_w.ptr);
        _ = AppendMenuW(menu, 0, IDM_TOGGLE, toggle_w.ptr);
        _ = AppendMenuW(menu, win32.MF_DISABLED | win32.MF_GRAYED, 0, model_w.ptr);
        _ = AppendMenuW(menu, win32.MF_DISABLED | win32.MF_GRAYED, 0, hk_w.ptr);
        _ = AppendMenuW(menu, win32.MF_SEPARATOR, 0, null);
        _ = AppendMenuW(menu, 0, IDM_QUIT, quit_w.ptr);

        var pt: win32.POINT = undefined;
        _ = win32.GetCursorPos(&pt);

        _ = win32.SetForegroundWindow(self.hwnd);

        const cmd = TrackPopupMenuEx(
            menu,
            win32.TPM_RIGHTBUTTON | win32.TPM_LEFTALIGN | win32.TPM_BOTTOMALIGN | win32.TPM_RETURNCMD | win32.TPM_NONOTIFY,
            pt.x,
            pt.y,
            self.hwnd,
            null,
        );
        return @intCast(cmd);
    }
};

// ---------- 菜单相关 Win32 函数 ----------

pub extern "user32" fn CreatePopupMenu() callconv(.winapi) ?win32.HMENU;
pub extern "user32" fn DestroyMenu(hMenu: win32.HMENU) callconv(.winapi) w.BOOL;
pub extern "user32" fn AppendMenuW(
    hMenu: win32.HMENU,
    uFlags: w.UINT,
    uIDNewItem: usize,
    lpNewItem: ?w.LPCWSTR,
) callconv(.winapi) w.BOOL;
pub extern "user32" fn TrackPopupMenuEx(
    hMenu: win32.HMENU,
    uFlags: w.UINT,
    x: c_int,
    y: c_int,
    hwnd: w.HWND,
    lptpm: ?*const win32.TPMPARAMS,
) callconv(.winapi) c_int;
