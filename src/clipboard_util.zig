//! 获取选中文本 & 把结果写回替换原文。对应 Python 版 clipboard_util.py。
//! 思路：保存剪贴板 -> 模拟 Ctrl+C -> 读取剪贴板 -> 还原。
//!       把译文写入剪贴板 -> 模拟 Ctrl+V -> 还原剪贴板。

const std = @import("std");
const win32 = @import("win32.zig");
const w = std.os.windows;

/// 判断某个虚拟键当前是否被物理按下（GetAsyncKeyState 最高位为 1）。
fn isKeyDown(vk: c_int) bool {
    const state = win32.GetAsyncKeyState(vk);
    return (state & @as(i16, -0x8000)) != 0; // 0x8000 的有符号表示
}

/// 等待所有修饰键（Ctrl/Shift/Alt/Win，含左右）物理松开。
///
/// 必要性：用户按 Ctrl+Shift+T 触发热键时，WM_HOTKEY 到达的瞬间
/// 修饰键还按着。若此时立刻 SendInput 注入 Ctrl+C，物理 Shift 没松开，
/// 系统会收到 Ctrl+Shift+C——记事本忽略多余 Shift 仍能复制，但浏览器
/// 会把它解释成「审查元素」，Chromium 类聊天框也不复制，于是取不到选中文本。
/// 所以在注入按键前必须等修饰键真正松开。
fn waitForModifiersUp() void {
    const mods = [_]c_int{
        win32.VK_LCONTROL, win32.VK_RCONTROL,
        win32.VK_LSHIFT,   win32.VK_RSHIFT,
        win32.VK_LMENU,    win32.VK_RMENU,
        win32.VK_LWIN,     win32.VK_RWIN,
    };
    var iter: u32 = 0;
    while (iter < 100) : (iter += 1) { // 最多约 1 秒
        var any_down = false;
        for (mods) |vk| {
            if (isKeyDown(vk)) { any_down = true; break; }
        }
        if (!any_down) return;
        win32.Sleep(10);
    }
}

/// 模拟按下 modifier -> 按下 key -> 松开 key -> 松开 modifier。
fn sendKeyCombo(modifier: c_int, key: c_int) void {
    var extra: usize = 0;
    var inputs: [4]win32.INPUT = undefined;

    inputs[0] = .{
        .type = win32.INPUT_KEYBOARD,
        .u = .{ .ki = .{
            .wVk = @intCast(modifier),
            .wScan = 0,
            .dwFlags = 0,
            .time = 0,
            .dwExtraInfo = @intFromPtr(&extra),
        } },
    };
    inputs[1] = .{
        .type = win32.INPUT_KEYBOARD,
        .u = .{ .ki = .{
            .wVk = @intCast(key),
            .wScan = 0,
            .dwFlags = 0,
            .time = 0,
            .dwExtraInfo = @intFromPtr(&extra),
        } },
    };
    inputs[2] = .{
        .type = win32.INPUT_KEYBOARD,
        .u = .{ .ki = .{
            .wVk = @intCast(key),
            .wScan = 0,
            .dwFlags = win32.KEYEVENTF_KEYUP,
            .time = 0,
            .dwExtraInfo = @intFromPtr(&extra),
        } },
    };
    inputs[3] = .{
        .type = win32.INPUT_KEYBOARD,
        .u = .{ .ki = .{
            .wVk = @intCast(modifier),
            .wScan = 0,
            .dwFlags = win32.KEYEVENTF_KEYUP,
            .time = 0,
            .dwExtraInfo = @intFromPtr(&extra),
        } },
    };
    _ = win32.SendInput(4, &inputs[0], @sizeOf(win32.INPUT));
}

/// 读取剪贴板文本（UTF-8），失败返回空串。分配在 allocator 上。
fn getClipboard(allocator: std.mem.Allocator) ![]u8 {
    if (win32.OpenClipboard(null) == win32.FALSE) return try allocator.dupe(u8, "");
    defer _ = win32.CloseClipboard();

    const h = win32.GetClipboardData(win32.CF_UNICODETEXT) orelse return try allocator.dupe(u8, "");
    const ptr = win32.GlobalLock(h) orelse return try allocator.dupe(u8, "");
    defer _ = win32.GlobalUnlock(h);
    const size = win32.GlobalSize(h);
    if (size == 0) return try allocator.dupe(u8, "");
    const wlen: usize = size / 2;
    const ws_ptr: [*]const u16 = @ptrCast(@alignCast(ptr));
    var real_len: usize = 0;
    while (real_len < wlen and ws_ptr[real_len] != 0) : (real_len += 1) {}
    return win32.fromWide(allocator, ws_ptr[0..real_len]) catch try allocator.dupe(u8, "");
}

/// 写入剪贴板文本（UTF-8），带重试。某些应用短暂锁住剪贴板。
fn setClipboard(text: []const u8, allocator: std.mem.Allocator) void {
    var i: u32 = 0;
    while (i < 5) : (i += 1) {
        if (setClipboardOnce(text, allocator)) return;
        win32.Sleep(50);
    }
}

fn setClipboardOnce(text: []const u8, allocator: std.mem.Allocator) bool {
    const wide = win32.toWide(allocator, text) catch return false;
    defer allocator.free(wide);

    const byte_len: usize = (wide.len + 1) * 2;

    const h = win32.GlobalAlloc(win32.GMEM_MOVEABLE, byte_len) orelse return false;
    const ptr = win32.GlobalLock(h) orelse {
        _ = win32.GlobalUnlock(h);
        return false;
    };
    const dst: [*]u16 = @ptrCast(@alignCast(ptr));
    @memcpy(dst[0..wide.len], wide[0..wide.len]);
    dst[wide.len] = 0;
    _ = win32.GlobalUnlock(h);

    if (win32.OpenClipboard(null) == win32.FALSE) return false;
    defer _ = win32.CloseClipboard();
    _ = win32.EmptyClipboard();
    if (win32.SetClipboardData(win32.CF_UNICODETEXT, h) == null) {
        return false;
    }
    return true;
}

/// 获取当前选中的文本。分配在 allocator 上，调用方负责释放。
pub fn getSelection(allocator: std.mem.Allocator) ![]u8 {
    const saved = try getClipboard(allocator);
    defer allocator.free(saved);

    setClipboard("", allocator);
    win32.Sleep(50);

    // 等热键修饰键物理松开，避免注入的 Ctrl+C 被残留的 Shift 污染成 Ctrl+Shift+C
    // （浏览器会解释成审查元素，导致复制不生效、选中文本取不到）。
    waitForModifiersUp();

    sendKeyCombo(win32.VK_CONTROL, win32.VK_C);
    win32.Sleep(180);

    const text = try getClipboard(allocator);

    setClipboard(saved, allocator);
    win32.Sleep(50);

    const trimmed = std.mem.trim(u8, text, " \t\r\n");
    const result = try allocator.dupe(u8, trimmed);
    allocator.free(text);
    return result;
}

/// 用 new_text 替换当前选中的文本。
/// 调用此函数前不要点击其它地方，否则选区会丢失。
pub fn replaceSelection(new_text: []const u8, allocator: std.mem.Allocator) void {
    const saved = getClipboard(allocator) catch return;
    defer allocator.free(saved);

    setClipboard(new_text, allocator);
    win32.Sleep(50);

    // 同 getSelection：注入 Ctrl+V 前先等修饰键松开。
    waitForModifiersUp();

    sendKeyCombo(win32.VK_CONTROL, win32.VK_V);
    win32.Sleep(150);

    setClipboard(saved, allocator);
}

/// 把文本写入剪贴板（供 auto_copy 用）。
pub fn copyToClipboard(text: []const u8, allocator: std.mem.Allocator) void {
    setClipboard(text, allocator);
}
