//! WinHTTP 封装：发起 HTTPS POST 请求，返回状态码与响应体（UTF-8 字节流）。
//! 用 Windows 内置 WinHTTP，零外部 TLS 依赖。

const std = @import("std");
const win32 = @import("win32.zig");
const w = std.os.windows;

pub const Response = struct {
    status: u32,
    body: []u8,
};

pub const HttpError = error{
    WinHttpOpenFailed,
    WinHttpConnectFailed,
    WinHttpOpenRequestFailed,
    WinHttpAddHeadersFailed,
    WinHttpSendFailed,
    WinHttpReceiveFailed,
    WinHttpQueryFailed,
    ReadFailed,
    OutOfMemory,
    InvalidUtf8,
};

/// 发起 HTTPS POST 请求。
/// - host: 例如 "api.deepseek.com"
/// - path: 例如 "/v1/chat/completions"
/// - headers: 多行 "Key: Value\r\n" 拼成的字符串
/// - body: 请求体字节
pub fn postJson(
    allocator: std.mem.Allocator,
    host: []const u8,
    path: []const u8,
    headers: []const u8,
    body: []const u8,
) HttpError!Response {
    const host_w = try win32.toWide(allocator, host);
    defer allocator.free(host_w);
    const path_w = try win32.toWide(allocator, path);
    defer allocator.free(path_w);
    const headers_w = try win32.toWide(allocator, headers);
    defer allocator.free(headers_w);
    const agent_w = try win32.toWide(allocator, "DeepSeekTranslator/1.0");
    defer allocator.free(agent_w);

    // 1. Open
    const hSession = win32.WinHttpOpen(
        agent_w.ptr,
        win32.WINHTTP_ACCESS_TYPE_DEFAULT_PROXY,
        win32.WINHTTP_NO_PROXY_NAME,
        win32.WINHTTP_NO_PROXY_BYPASS,
        0,
    ) orelse return error.WinHttpOpenFailed;
    defer _ = win32.WinHttpCloseHandle(hSession);

    // 2. Connect
    const hConnect = win32.WinHttpConnect(
        hSession,
        host_w.ptr,
        win32.INTERNET_DEFAULT_HTTPS_PORT,
        0,
    ) orelse return error.WinHttpConnectFailed;
    defer _ = win32.WinHttpCloseHandle(hConnect);

    // 3. OpenRequest (POST, HTTPS)
    const verb_w = try win32.toWide(allocator, "POST");
    defer allocator.free(verb_w);
    const hRequest = win32.WinHttpOpenRequest(
        hConnect,
        verb_w.ptr,
        path_w.ptr,
        null,
        null,
        null,
        win32.WINHTTP_FLAG_SECURE,
    ) orelse return error.WinHttpOpenRequestFailed;
    defer _ = win32.WinHttpCloseHandle(hRequest);

    // 4. AddRequestHeaders
    if (win32.WinHttpAddRequestHeaders(
        hRequest,
        headers_w.ptr,
        @intCast(headers_w.len),
        win32.WINHTTP_ADDREQ_FLAG_ADD | win32.WINHTTP_ADDREQ_FLAG_REPLACE,
    ) == win32.FALSE) return error.WinHttpAddHeadersFailed;

    // 5. SendRequest
    const body_ptr: ?*anyopaque = if (body.len > 0) @constCast(body.ptr) else null;
    if (win32.WinHttpSendRequest(
        hRequest,
        null,
        0,
        body_ptr,
        @intCast(body.len),
        @intCast(body.len),
        0,
    ) == win32.FALSE) return error.WinHttpSendFailed;

    // 6. ReceiveResponse
    if (win32.WinHttpReceiveResponse(hRequest, null) == win32.FALSE) return error.WinHttpReceiveFailed;

    // 7. Query status code
    var status: w.DWORD = 0;
    var status_len: w.DWORD = @sizeOf(w.DWORD);
    if (win32.WinHttpQueryHeaders(
        hRequest,
        win32.WINHTTP_QUERY_STATUS_CODE | win32.WINHTTP_QUERY_FLAG_NUMBER,
        null,
        &status,
        &status_len,
        null,
    ) == win32.FALSE) return error.WinHttpQueryFailed;

    // 8. ReadData 循环读完
    var buf_list = std.array_list.Managed(u8).init(allocator);
    errdefer buf_list.deinit();
    var chunk: [8192]u8 = undefined;
    while (true) {
        var read: w.DWORD = 0;
        if (win32.WinHttpReadData(hRequest, &chunk, chunk.len, &read) == win32.FALSE) {
            return error.ReadFailed;
        }
        if (read == 0) break;
        try buf_list.appendSlice(chunk[0..read]);
    }

    return Response{
        .status = status,
        .body = try buf_list.toOwnedSlice(),
    };
}
