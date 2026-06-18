//! 全局快捷键：解析字符串（如 "ctrl+shift+t"）并用 RegisterHotKey 注册。
//! 对应 Python 版 main.py 中的快捷键逻辑。

const std = @import("std");
const win32 = @import("win32.zig");
const w = std.os.windows;

pub const HotkeyError = error{
    ParseFailed,
    RegisterFailed,
};

pub const ParsedHotkey = struct {
    modifiers: w.UINT,
    vk: w.UINT,
};

/// 解析 "ctrl+shift+t" -> { MOD_CONTROL|MOD_SHIFT, 'T' }
/// 支持的修饰符：ctrl/control, alt, shift, win。
/// 键：单个字母 a-z、数字 0-9、F1-F24。
pub fn parse(hotkey_str: []const u8) HotkeyError!ParsedHotkey {
    var modifiers: w.UINT = win32.MOD_NOREPEAT;
    var vk: w.UINT = 0;

    var it = std.mem.tokenizeScalar(u8, hotkey_str, '+');
    var got_key = false;
    while (it.next()) |part_raw| {
        const part = std.mem.trim(u8, part_raw, " \t");
        if (part.len == 0) continue;

        if (eqIgnoreCase(part, "ctrl") or eqIgnoreCase(part, "control")) {
            modifiers |= win32.MOD_CONTROL;
        } else if (eqIgnoreCase(part, "alt")) {
            modifiers |= win32.MOD_ALT;
        } else if (eqIgnoreCase(part, "shift")) {
            modifiers |= win32.MOD_SHIFT;
        } else if (eqIgnoreCase(part, "win")) {
            modifiers |= win32.MOD_WIN;
        } else {
            // 这是主键
            if (got_key) return error.ParseFailed; // 多个主键
            vk = parseVk(part) orelse return error.ParseFailed;
            got_key = true;
        }
    }
    if (!got_key) return error.ParseFailed;
    return .{ .modifiers = modifiers, .vk = vk };
}

fn parseVk(s: []const u8) ?w.UINT {
    if (s.len == 0) return null;
    // F1-F24
    if (s.len >= 2 and (s[0] == 'f' or s[0] == 'F')) {
        const num = std.fmt.parseInt(u32, s[1..], 10) catch return null;
        if (num >= 1 and num <= 24) {
            return 0x6F + num; // VK_F1 = 0x70
        }
        return null;
    }
    // 单个字母
    if (s.len == 1) {
        const c = s[0];
        if (c >= 'a' and c <= 'z') return @as(w.UINT, c - 'a' + 'A');
        if (c >= 'A' and c <= 'Z') return @as(w.UINT, c);
        if (c >= '0' and c <= '9') return @as(w.UINT, c); // 0-9 的 VK 就是 ASCII
    }
    return null;
}

fn eqIgnoreCase(a: []const u8, b: []const u8) bool {
    if (a.len != b.len) return false;
    for (a, b) |ca, cb| {
        if (std.ascii.toLower(ca) != std.ascii.toLower(cb)) return false;
    }
    return true;
}

/// 注册全局快捷键。id 是自定义的快捷键标识。
pub fn register(hwnd: w.HWND, id: c_int, hotkey_str: []const u8) HotkeyError!void {
    const parsed = parse(hotkey_str) catch return error.ParseFailed;
    if (win32.RegisterHotKey(hwnd, id, parsed.modifiers, parsed.vk) == win32.FALSE) {
        return error.RegisterFailed;
    }
}

/// 注销快捷键。
pub fn unregister(hwnd: w.HWND, id: c_int) void {
    _ = win32.UnregisterHotKey(hwnd, id);
}
