//! 配置管理：读写用户主目录下的 JSON 配置文件。
//! 路径：$USERPROFILE\.deepseek_translator\config.json
//! 用 Win32 API 读写文件，避免依赖 Zig 0.16 较新的 std.Io。

const std = @import("std");
const win32 = @import("win32.zig");
const w = std.os.windows;

pub const DEFAULT_PROMPT =
    "你是一个专业的中英口语化翻译助手。" ++
    "请把用户给出的中文翻译成自然、地道、口语化的英文，" ++
    "就像母语者日常交流那样表达。" ++
    "只输出翻译结果，不要加引号、解释、注释或任何多余文字。" ++
    "保持原文的语气和标点风格。";

pub const Config = struct {
    api_key: []const u8 = "",
    base_url: []const u8 = "https://api.deepseek.com",
    // DeepSeek 官方当前可用模型名。deepseek-chat / deepseek-reasoner 为旧名，
    // 将于 2026/07/24 弃用（分别对应 v4-flash 的非思考/思考模式）。详见
    // https://api-docs.deepseek.com/zh-cn/
    model: []const u8 = "deepseek-v4-flash",
    prompt: []const u8 = DEFAULT_PROMPT,
    hotkey: []const u8 = "ctrl+shift+t",
    temperature: f64 = 0.7,
    auto_copy: bool = false,
    timeout: f64 = 30.0,

    pub fn isValid(self: *const Config) bool {
        return self.api_key.len > 0;
    }
};

/// 保存加载后的配置及其所有字符串分配，调用方负责 deinit。
pub const OwnedConfig = struct {
    config: Config,
    arena: std.heap.ArenaAllocator,

    pub fn deinit(self: *OwnedConfig) void {
        self.arena.deinit();
    }
};

/// 取得配置目录完整路径（UTF-8，分配在 arena 里）。
/// 形如 C:\Users\xxx\.deepseek_translator
fn configDir(allocator: std.mem.Allocator) ![]u8 {
    // 读 USERPROFILE
    var buf: [win32.MAX_PATH * 2]u16 = undefined;
    const n = win32.GetEnvironmentVariableW(L("USERPROFILE"), @ptrCast(&buf), buf.len);
    if (n == 0) return error.NoUserProfile;
    const home_wide = buf[0..n];
    const home_utf8 = try win32.fromWide(allocator, home_wide);
    defer allocator.free(home_utf8);
    return std.fmt.allocPrint(allocator, "{s}\\.deepseek_translator", .{home_utf8});
}

/// 取得配置文件完整路径（UTF-8，分配在 arena 里）。
fn configPath(allocator: std.mem.Allocator) ![]u8 {
    const dir = try configDir(allocator);
    defer allocator.free(dir);
    return std.fmt.allocPrint(allocator, "{s}\\config.json", .{dir});
}

/// 读文件全部内容到 allocator 分配的 buffer。文件不存在返回 null。
fn readFileAlloc(allocator: std.mem.Allocator, path_utf8: []const u8) !?[]u8 {
    const path_w = try win32.toWide(allocator, path_utf8);
    defer allocator.free(path_w);

    const kernel32 = struct {
        extern "kernel32" fn CreateFileW(
            lpFileName: w.LPCWSTR,
            dwDesiredAccess: w.DWORD,
            dwShareMode: w.DWORD,
            lpSecurityAttributes: ?*anyopaque,
            dwCreationDisposition: w.DWORD,
            dwFlagsAndAttributes: w.DWORD,
            hTemplateFile: ?w.HANDLE,
        ) callconv(.winapi) ?w.HANDLE;

        extern "kernel32" fn ReadFile(
            hFile: w.HANDLE,
            lpBuffer: *anyopaque,
            nNumberOfBytesToRead: w.DWORD,
            lpNumberOfBytesRead: *w.DWORD,
            lpOverlapped: ?*anyopaque,
        ) callconv(.winapi) w.BOOL;

        extern "kernel32" fn GetFileSizeEx(
            hFile: w.HANDLE,
            lpFileSize: *i64,
        ) callconv(.winapi) w.BOOL;

        extern "kernel32" fn CloseHandle(
            hObject: w.HANDLE,
        ) callconv(.winapi) w.BOOL;
    };

    const GENERIC_READ: w.DWORD = 0x80000000;
    const FILE_SHARE_READ: w.DWORD = 0x00000001;
    const OPEN_EXISTING: w.DWORD = 3;
    const FILE_ATTRIBUTE_NORMAL: w.DWORD = 0x80;
    const INVALID_HANDLE_VALUE: w.HANDLE = @ptrFromInt(std.math.maxInt(usize));

    const h = kernel32.CreateFileW(
        path_w.ptr,
        GENERIC_READ,
        FILE_SHARE_READ,
        null,
        OPEN_EXISTING,
        FILE_ATTRIBUTE_NORMAL,
        null,
    ) orelse return null; // 文件不存在等
    if (h == INVALID_HANDLE_VALUE) return null;
    defer _ = kernel32.CloseHandle(h);

    var size: i64 = 0;
    if (kernel32.GetFileSizeEx(h, &size) == win32.FALSE) return error.GetFileSizeFailed;
    if (size <= 0) return try allocator.alloc(u8, 0);

    const buf = try allocator.alloc(u8, @intCast(size));
    errdefer allocator.free(buf);

    var total: usize = 0;
    while (total < buf.len) {
        var got: w.DWORD = 0;
        const remaining = buf.len - total;
        const to_read: w.DWORD = @intCast(@min(remaining, std.math.maxInt(w.DWORD)));
        if (kernel32.ReadFile(h, buf.ptr + total, to_read, &got, null) == win32.FALSE) {
            return error.ReadFileFailed;
        }
        if (got == 0) break;
        total += got;
    }
    return buf[0..total];
}

/// 写文件（覆盖）。自动创建目录。
fn writeFile(path_utf8: []const u8, data: []const u8) !void {
    var ga = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer ga.deinit();
    const a = ga.allocator();

    const path_w = try win32.toWide(a, path_utf8);
    const dir_utf8 = try configDir(a);
    const dir_w = try win32.toWide(a, dir_utf8);

    const kernel32 = struct {
        extern "kernel32" fn CreateDirectoryW(
            lpPathName: w.LPCWSTR,
            lpSecurityAttributes: ?*anyopaque,
        ) callconv(.winapi) w.BOOL;

        extern "kernel32" fn CreateFileW(
            lpFileName: w.LPCWSTR,
            dwDesiredAccess: w.DWORD,
            dwShareMode: w.DWORD,
            lpSecurityAttributes: ?*anyopaque,
            dwCreationDisposition: w.DWORD,
            dwFlagsAndAttributes: w.DWORD,
            hTemplateFile: ?w.HANDLE,
        ) callconv(.winapi) ?w.HANDLE;

        extern "kernel32" fn WriteFile(
            hFile: w.HANDLE,
            lpBuffer: *const anyopaque,
            nNumberOfBytesToWrite: w.DWORD,
            lpNumberOfBytesWritten: *w.DWORD,
            lpOverlapped: ?*anyopaque,
        ) callconv(.winapi) w.BOOL;

        extern "kernel32" fn CloseHandle(
            hObject: w.HANDLE,
        ) callconv(.winapi) w.BOOL;
    };

    const GENERIC_WRITE: w.DWORD = 0x40000000;
    const FILE_SHARE_READ: w.DWORD = 0x00000001;
    const CREATE_ALWAYS: w.DWORD = 2;
    const FILE_ATTRIBUTE_NORMAL: w.DWORD = 0x80;
    const INVALID_HANDLE_VALUE: w.HANDLE = @ptrFromInt(std.math.maxInt(usize));

    // 建目录（已存在则忽略）
    _ = kernel32.CreateDirectoryW(dir_w.ptr, null);

    const h = kernel32.CreateFileW(
        path_w.ptr,
        GENERIC_WRITE,
        FILE_SHARE_READ,
        null,
        CREATE_ALWAYS,
        FILE_ATTRIBUTE_NORMAL,
        null,
    ) orelse return error.CreateFileFailed;
    if (h == INVALID_HANDLE_VALUE) return error.CreateFileFailed;
    defer _ = kernel32.CloseHandle(h);

    var written: usize = 0;
    while (written < data.len) {
        var got: w.DWORD = 0;
        const remaining = data.len - written;
        const to_write: w.DWORD = @intCast(@min(remaining, std.math.maxInt(w.DWORD)));
        if (kernel32.WriteFile(h, data.ptr + written, to_write, &got, null) == win32.FALSE) {
            return error.WriteFileFailed;
        }
        if (got == 0) return error.WriteFileFailed;
        written += got;
    }
}

/// 加载配置。失败/不存在返回默认值。所有字符串分配在 arena 里。
pub fn load(arena_allocator: std.mem.Allocator) !Config {
    const path = configPath(arena_allocator) catch return defaultConfig();
    const content = readFileAlloc(arena_allocator, path) catch return defaultConfig();
    const data = content orelse return defaultConfig();

    var cfg = defaultConfig();
    if (data.len == 0) return cfg;

    const parsed = std.json.parseFromSlice(std.json.Value, arena_allocator, data, .{}) catch return cfg;
    // 不 deinit：字符串都挂在 arena 上，随进程/arena 生命周期释放。
    const root = parsed.value;
    if (root != .object) return cfg;
    const obj = root.object;

    if (obj.get("api_key")) |v| if (v == .string) {
        cfg.api_key = try arena_allocator.dupe(u8, v.string);
    };
    if (obj.get("base_url")) |v| if (v == .string) {
        cfg.base_url = try arena_allocator.dupe(u8, v.string);
    };
    if (obj.get("model")) |v| if (v == .string) {
        cfg.model = try arena_allocator.dupe(u8, v.string);
    };
    if (obj.get("prompt")) |v| if (v == .string) {
        cfg.prompt = try arena_allocator.dupe(u8, v.string);
    };
    if (obj.get("hotkey")) |v| if (v == .string) {
        cfg.hotkey = try arena_allocator.dupe(u8, v.string);
    };
    if (obj.get("temperature")) |v| if (v == .float) {
        cfg.temperature = v.float;
    } else if (v == .integer) {
        cfg.temperature = @floatFromInt(v.integer);
    };
    if (obj.get("auto_copy")) |v| if (v == .bool) {
        cfg.auto_copy = v.bool;
    };
    if (obj.get("timeout")) |v| if (v == .float) {
        cfg.timeout = v.float;
    } else if (v == .integer) {
        cfg.timeout = @floatFromInt(v.integer);
    };
    return cfg;
}

fn defaultConfig() Config {
    return .{};
}

/// 把字符串转义为 JSON 字符串字面量（含两侧双引号）。分配在 allocator 上。
fn jsonEscape(allocator: std.mem.Allocator, s: []const u8) ![]u8 {
    var buf = std.array_list.Managed(u8).init(allocator);
    errdefer buf.deinit();
    try buf.append('"');
    for (s) |c| {
        switch (c) {
            '"' => try buf.appendSlice("\\\""),
            '\\' => try buf.appendSlice("\\\\"),
            '\n' => try buf.appendSlice("\\n"),
            '\r' => try buf.appendSlice("\\r"),
            '\t' => try buf.appendSlice("\\t"),
            else => {
                if (c < 0x20) {
                    var tmp: [6]u8 = undefined;
                    const seg = std.fmt.bufPrint(&tmp, "\\u{x:0>4}", .{c}) catch unreachable;
                    try buf.appendSlice(seg);
                } else {
                    try buf.append(c);
                }
            },
        }
    }
    try buf.append('"');
    return try buf.toOwnedSlice();
}

/// 把配置序列化为 JSON 字符串（UTF-8）。
pub fn toJson(allocator: std.mem.Allocator, cfg: Config) ![]u8 {
    const k = try jsonEscape(allocator, cfg.api_key);
    defer allocator.free(k);
    const u = try jsonEscape(allocator, cfg.base_url);
    defer allocator.free(u);
    const m = try jsonEscape(allocator, cfg.model);
    defer allocator.free(m);
    const p = try jsonEscape(allocator, cfg.prompt);
    defer allocator.free(p);
    const h = try jsonEscape(allocator, cfg.hotkey);
    defer allocator.free(h);
    return std.fmt.allocPrint(allocator, "{{\n  \"api_key\": {s},\n  \"base_url\": {s},\n  \"model\": {s},\n  \"prompt\": {s},\n  \"hotkey\": {s},\n  \"temperature\": {d},\n  \"auto_copy\": {s},\n  \"timeout\": {d}\n}}\n", .{ k, u, m, p, h, cfg.temperature, if (cfg.auto_copy) "true" else "false", cfg.timeout });
}

/// 保存配置到磁盘。
pub fn save(cfg: Config, allocator: std.mem.Allocator) !void {
    const json_bytes = try toJson(allocator, cfg);
    defer allocator.free(json_bytes);
    const path = try configPath(allocator);
    defer allocator.free(path);
    try writeFile(path, json_bytes);
}

// 编译期构造 UTF-16LE 字面量（用于环境变量名等）。
// 返回顶层 const 全局存储的切片，保证指针稳定（Debug 下局部 buf 会变垃圾）。
fn L(comptime s: []const u8) [:0]const u16 {
    const Storage = struct {
        const buf: [s.len + 1:0]u16 = blk: {
            var b: [s.len + 1:0]u16 = undefined;
            for (s, 0..) |c, i| b[i] = c;
            b[s.len] = 0;
            break :blk b;
        };
    };
    return Storage.buf[0..s.len :0];
}
