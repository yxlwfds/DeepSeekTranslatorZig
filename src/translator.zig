//! DeepSeek API 调用：把中文文本翻译成口语化英文。
//! 对应 Python 版 translator.py。

const std = @import("std");
const win32 = @import("win32.zig");
const config = @import("config.zig");
const http = @import("http.zig");

pub const TranslationError = error{
    EmptyInput,
    NetworkFailed,
    ApiError,
    ParseFailed,
    EmptyResult,
    OutOfMemory,
    InvalidUtf8,
};

/// 从 base_url 提取 host 和 path 前缀。
/// "https://api.deepseek.com"        -> host="api.deepseek.com",        path_prefix=""
/// "https://api.deepseek.com/"       -> host="api.deepseek.com",        path_prefix=""
/// "https://api.deepseek.com/proxy"  -> host="api.deepseek.com",        path_prefix="/proxy"
///
/// host 是给 WinHttpConnect 用的纯域名；path_prefix 是域名之后、API 路径之前的
/// 前缀（含开头的 '/'，或为空串），拼到 "/chat/completions" 前面。
/// 注意：path_prefix 绝不能等于 host，否则会拼出 "host/host/chat/completions"
/// 这种重复路径，导致 404。
fn splitUrl(base_url: []const u8, allocator: std.mem.Allocator) !struct { host: []u8, path_prefix: []u8 } {
    var s = base_url;
    if (std.mem.startsWith(u8, s, "https://")) {
        s = s[8..];
    } else if (std.mem.startsWith(u8, s, "http://")) {
        s = s[7..];
    }

    // 在第一个 '/' 处把域名与路径分开（域名不含 '/')。
    const slash_idx = std.mem.indexOfScalar(u8, s, '/');
    const host_part = if (slash_idx) |i| s[0..i] else s;
    var path_part = if (slash_idx) |i| s[i..] else "";

    // 去掉末尾斜杠，避免 path_prefix 结尾多一个 '/' 拼出双斜杠。
    while (path_part.len > 0 and path_part[path_part.len - 1] == '/') {
        path_part = path_part[0 .. path_part.len - 1];
    }

    return .{
        .host = try allocator.dupe(u8, host_part),
        .path_prefix = try allocator.dupe(u8, path_part),
    };
}

/// 把文本翻译成英文。返回的字符串分配在 allocator 上，调用方负责释放。
///
/// `err_detail`：调用方提供的一个可选输出参数。当返回 `error.ApiError` 时，
/// 本函数会尝试从响应体里提取服务端的 `error.message`，分配在 allocator 上
/// 写入 `err_detail.*`（调用方负责释放）；提取不到则置为 null。
/// 这样调用方就能把服务端的真实报错（如 model_not_found、invalid_api_key）
/// 透传给用户，而不是给一句写死的猜测。
pub fn translate(
    text: []const u8,
    cfg: config.Config,
    allocator: std.mem.Allocator,
    err_detail: *?[]u8,
) TranslationError![]u8 {
    err_detail.* = null;
    const trimmed = std.mem.trim(u8, text, " \t\r\n");
    if (trimmed.len == 0) return error.EmptyInput;

    // 解析 base_url：拆出 host 与 path 前缀
    const parts = splitUrl(cfg.base_url, allocator) catch return error.NetworkFailed;
    defer allocator.free(parts.host);
    defer allocator.free(parts.path_prefix);

    // 构造请求体 JSON
    const body = buildRequestBody(allocator, trimmed, cfg) catch return error.OutOfMemory;
    defer allocator.free(body);

    // 构造 headers
    const headers = std.fmt.allocPrint(
        allocator,
        "Content-Type: application/json\r\nAuthorization: Bearer {s}\r\n",
        .{cfg.api_key},
    ) catch return error.OutOfMemory;
    defer allocator.free(headers);

    // 路径：path_prefix + "/chat/completions"
    // DeepSeek 官方端点为 /chat/completions（不带 /v1）。
    // path_prefix 为空串或 "/xxx"（含前导斜杠），所以直接拼接不会出现双斜杠。
    const path = std.fmt.allocPrint(allocator, "{s}/chat/completions", .{parts.path_prefix}) catch return error.OutOfMemory;
    defer allocator.free(path);

    const resp = http.postJson(allocator, parts.host, path, headers, body) catch return error.NetworkFailed;
    defer allocator.free(resp.body);

    if (resp.status != 200) {
        // 把服务端真实错误信息透传给调用方，避免给一句写死的猜测性提示。
        if (extractErrorMessage(allocator, resp.body) catch null) |msg| {
            err_detail.* = msg;
        } else {
            // 提取不到时，至少把状态码带出来，方便排查。
            err_detail.* = std.fmt.allocPrint(allocator, "HTTP {d}", .{resp.status}) catch null;
        }
        return error.ApiError;
    }

    // 解析 choices[0].message.content
    return parseContent(allocator, resp.body);
}

fn buildRequestBody(allocator: std.mem.Allocator, text: []const u8, cfg: config.Config) ![]u8 {
    const m = try jsonEscape(allocator, cfg.model);
    defer allocator.free(m);
    const p = try jsonEscape(allocator, cfg.prompt);
    defer allocator.free(p);
    const t = try jsonEscape(allocator, text);
    defer allocator.free(t);
    return std.fmt.allocPrint(allocator, "{{\"model\":{s},\"temperature\":{d},\"stream\":false,\"messages\":[{{\"role\":\"system\",\"content\":{s}}},{{\"role\":\"user\",\"content\":{s}}}]}}", .{ m, cfg.temperature, p, t });
}

/// 把字符串转义为 JSON 字符串字面量（含两侧双引号）。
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

/// 从错误响应体提取 error.message。
fn extractErrorMessage(allocator: std.mem.Allocator, body: []const u8) !?[]u8 {
    var parsed = std.json.parseFromSlice(std.json.Value, allocator, body, .{}) catch return null;
    defer parsed.deinit();
    const root = parsed.value;
    if (root != .object) return null;
    const err = root.object.get("error") orelse return null;
    if (err != .object) return null;
    const msg = err.object.get("message") orelse return null;
    if (msg != .string) return null;
    return try allocator.dupe(u8, msg.string);
}

/// 解析 choices[0].message.content。
fn parseContent(allocator: std.mem.Allocator, body: []const u8) TranslationError![]u8 {
    var parsed = std.json.parseFromSlice(std.json.Value, allocator, body, .{}) catch return error.ParseFailed;
    defer parsed.deinit();
    const root = parsed.value;
    if (root != .object) return error.ParseFailed;
    const choices = root.object.get("choices") orelse return error.ParseFailed;
    if (choices != .array) return error.ParseFailed;
    if (choices.array.items.len == 0) return error.ParseFailed;
    const first = choices.array.items[0];
    if (first != .object) return error.ParseFailed;
    const message = first.object.get("message") orelse return error.ParseFailed;
    if (message != .object) return error.ParseFailed;
    const content = message.object.get("content") orelse return error.ParseFailed;
    if (content != .string) return error.ParseFailed;
    const trimmed = std.mem.trim(u8, content.string, " \t\r\n");
    if (trimmed.len == 0) return error.EmptyResult;
    return try allocator.dupe(u8, trimmed);
}

// ---------- 单元测试 ----------
// 用 `zig test src/translator.zig` 运行（需链接系统库，或直接在 build 里加 test step）。
// 这里只测纯逻辑函数 splitUrl，不触网。

const testing = std.testing;

test "splitUrl: 纯域名，无路径前缀" {
    const a = testing.allocator;
    const r = try splitUrl("https://api.deepseek.com", a);
    defer a.free(r.host);
    defer a.free(r.path_prefix);
    try testing.expectEqualStrings("api.deepseek.com", r.host);
    try testing.expectEqualStrings("", r.path_prefix);
}

test "splitUrl: 带末尾斜杠的纯域名" {
    const a = testing.allocator;
    const r = try splitUrl("https://api.deepseek.com/", a);
    defer a.free(r.host);
    defer a.free(r.path_prefix);
    try testing.expectEqualStrings("api.deepseek.com", r.host);
    try testing.expectEqualStrings("", r.path_prefix); // 末尾斜杠被去掉
}

test "splitUrl: 带路径前缀（代理场景）" {
    const a = testing.allocator;
    const r = try splitUrl("https://api.deepseek.com/proxy", a);
    defer a.free(r.host);
    defer a.free(r.path_prefix);
    try testing.expectEqualStrings("api.deepseek.com", r.host);
    try testing.expectEqualStrings("/proxy", r.path_prefix);
}

test "splitUrl: 路径前缀带末尾斜杠" {
    const a = testing.allocator;
    const r = try splitUrl("https://api.deepseek.com/proxy/", a);
    defer a.free(r.host);
    defer a.free(r.path_prefix);
    try testing.expectEqualStrings("api.deepseek.com", r.host);
    try testing.expectEqualStrings("/proxy", r.path_prefix); // 末尾斜杠被去掉
}

test "splitUrl: host 不等于 path_prefix（回归 404 bug）" {
    // 旧 bug：path_prefix 被错设成 host，导致请求 URL 变成
    // api.deepseek.com/api.deepseek.com/v1/... -> 404。
    const a = testing.allocator;
    const r = try splitUrl("https://api.deepseek.com", a);
    defer a.free(r.host);
    defer a.free(r.path_prefix);
    try testing.expect(r.host.len > 0);
    try testing.expectEqualStrings("", r.path_prefix);
    try testing.expect(!std.mem.eql(u8, r.host, r.path_prefix));
}

test "path 拼接：空前缀 -> /chat/completions" {
    const a = testing.allocator;
    const path = try std.fmt.allocPrint(a, "{s}/chat/completions", .{""});
    defer a.free(path);
    try testing.expectEqualStrings("/chat/completions", path);
}

test "path 拼接：/proxy 前缀 -> /proxy/chat/completions" {
    const a = testing.allocator;
    const path = try std.fmt.allocPrint(a, "{s}/chat/completions", .{"/proxy"});
    defer a.free(path);
    try testing.expectEqualStrings("/proxy/chat/completions", path);
}
