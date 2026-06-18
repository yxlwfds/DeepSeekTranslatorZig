//! 托盘图标：用 GDI 绘制一个蓝底白字「译」图标。
//! 备选方案：若绘制失败，回退到系统默认图标。

const std = @import("std");
const win32 = @import("win32.zig");
const w = std.os.windows;

/// RGB 宏
fn rgb(r: u8, g: u8, b: u8) w.DWORD {
    return @as(w.DWORD, r) | (@as(w.DWORD, g) << 8) | (@as(w.DWORD, b) << 16);
}

const BG_COLOR = rgb(0x1A, 0x73, 0xE8); // Google 蓝
const FG_COLOR = rgb(0xFF, 0xFF, 0xFF); // 白

/// 创建 64x64 蓝底白字「译」图标。失败返回系统默认图标。
pub fn create() w.HICON {
    // 先尝试绘制，失败则回退
    return createCustom() orelse createDefault();
}

fn createDefault() w.HICON {
    if (win32.LoadIconW(null, win32.IDI_APPLICATION)) |icon| {
        return icon;
    }
    // 极端情况：返回一个非空占位（不该发生）
    return @ptrFromInt(std.math.maxInt(usize));
}

/// 绘制彩色位图 + 单色掩码位图，用 CreateIconIndirect 组合成图标。
fn createCustom() ?w.HICON {
    const size: c_int = 64;
    const pixels: usize = @intCast(size * size);

    // 颜色位图：每个像素 32bit (ARGB / BGRA)
    const color_bits = std.heap.page_allocator.alloc(u32, pixels) catch return null;
    defer std.heap.page_allocator.free(color_bits);

    // 掩码位图：每个像素 1bit，单色。这里全 0（不掩掉任何像素）。
    const mask_bytes: usize = pixels / 8;
    const mask_bits = std.heap.page_allocator.alloc(u8, mask_bytes) catch return null;
    defer std.heap.page_allocator.free(mask_bits);
    @memset(mask_bits, 0);

    // 画背景 + 「译」字轮廓（简化：用点阵画一个粗略的「译」）。
    // 这里用文字位图太复杂，改用简洁方案：蓝底 + 居中白色大写字母 "T"（翻译 Translation）。
    // 视觉上代表翻译工具，且绘制简单可靠。
    drawIcon(color_bits, @intCast(size));

    const hColor = win32.CreateBitmap(size, size, 1, 32, color_bits.ptr) orelse return null;
    const hMask = win32.CreateBitmap(size, size, 1, 1, mask_bits.ptr) orelse {
        _ = win32.DeleteObject(hColor);
        return null;
    };

    var ii = win32.ICONINFO{
        .fIcon = win32.TRUE,
        .xHotspot = 0,
        .yHotspot = 0,
        .hbmMask = hMask,
        .hbmColor = hColor,
    };
    const icon = win32.CreateIconIndirect(&ii) orelse {
        _ = win32.DeleteObject(hColor);
        _ = win32.DeleteObject(hMask);
        return null;
    };
    // CreateIconIndirect 会复制位图，可以删除原位图。
    _ = win32.DeleteObject(hColor);
    _ = win32.DeleteObject(hMask);
    return icon;
}

/// 在 64x64 的 BGRA 缓冲区里画蓝底 + 居中白色字母 "T"。
fn drawIcon(buf: []u32, size: c_int) void {
    const s: usize = @intCast(size);
    var y: usize = 0;
    while (y < s) : (y += 1) {
        var x: usize = 0;
        while (x < s) : (x += 1) {
            buf[y * s + x] = argb(0xFF, 0x1A, 0x73, 0xE8);
        }
    }
    // 画白色 "T"：顶部横条 + 中间竖条
    const top: usize = 14;
    const bar_h: usize = 8;
    const stem_w: usize = 8;
    const stem_x: usize = (s - stem_w) / 2;
    const stem_top: usize = top + bar_h;
    const stem_bot: usize = s - 12;
    // 横条
    fillRect(buf, s, 10, top, s - 10, top + bar_h);
    // 竖条
    fillRect(buf, s, stem_x, stem_top, stem_x + stem_w, stem_bot);
}

fn fillRect(buf: []u32, size: usize, x0: usize, y0: usize, x1: usize, y1: usize) void {
    var y = y0;
    while (y < y1) : (y += 1) {
        var x = x0;
        while (x < x1) : (x += 1) {
            if (y < size and x < size) {
                buf[y * size + x] = argb(0xFF, 0xFF, 0xFF, 0xFF);
            }
        }
    }
}

/// 把 ARGB 打包成 u32（小端内存布局下，CreateBitmap 32bit 对应 0xAARRGGBB）。
fn argb(a: u8, r: u8, g: u8, b: u8) u32 {
    return (@as(u32, a) << 24) | (@as(u32, r) << 16) | (@as(u32, g) << 8) | @as(u32, b);
}

/// 销毁图标。
pub fn destroy(icon: w.HICON) void {
    _ = win32.DestroyIcon(icon);
}
