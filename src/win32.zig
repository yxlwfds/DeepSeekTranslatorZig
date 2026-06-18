//! 集中声明本程序用到的 Win32 API 函数、常量与结构体。
//! std.os.windows 已提供 HWND/HICON/HMODULE/HMENU/HINSTANCE/ATOM/DWORD/UINT/
//! LPARAM/LPCWSTR/BOOL(枚举) 等，这里只补充缺失的部分。

const std = @import("std");
const w = std.os.windows;

// ---------- std.os.windows 中缺失的指针尺寸类型 ----------
pub const WPARAM = w.ULONG_PTR;
pub const LRESULT = w.LONG_PTR;
pub const LPARAM = w.LONG_PTR;
pub const UINT_PTR = w.ULONG_PTR;

// BOOL 便捷常量（std.os.windows.BOOL 是枚举，FALSE 是其成员）
pub const FALSE: w.BOOL = .FALSE;
pub const TRUE: w.BOOL = w.BOOL.TRUE;

// ---------- 句柄别名 ----------
pub const HINTERNET = *opaque {};
pub const HBRUSH = *opaque {};
pub const HMENU = *opaque {};
pub const HGDIOBJ = *opaque {};

// ---------- 通用常量 ----------
pub const VOID = anyopaque;
pub const MAX_PATH: w.UINT = 260;

// 消息
pub const WM_DESTROY: w.UINT = 0x0002;
pub const WM_COMMAND: w.UINT = 0x0111;
pub const WM_HOTKEY: w.UINT = 0x0312;
pub const WM_APP: w.UINT = 0x8000;
pub const WM_LBUTTONDBLCLK: w.UINT = 0x0203;
pub const WM_RBUTTONUP: w.UINT = 0x0205;
pub const WM_QUIT: w.UINT = 0x0012;
pub const WM_CLOSE: w.UINT = 0x0010;

// 窗口风格
pub const WS_OVERLAPPEDWINDOW: w.DWORD = 0x00CF0000;
pub const WS_VISIBLE: w.DWORD = 0x10000000;
pub const WS_CHILD: w.DWORD = 0x40000000;
pub const WS_BORDER: w.DWORD = 0x00800000;
pub const WS_TABSTOP: w.DWORD = 0x00010000;
pub const WS_GROUP: w.DWORD = 0x00020000;
pub const WS_EX_DLGMODALFRAME: w.DWORD = 0x00000001;
pub const WS_EX_APPWINDOW: w.DWORD = 0x00040000;

// 窗口位置
pub const CW_USEDEFAULT: c_int = @bitCast(@as(u32, 0x80000000));

// ShowWindow
pub const SW_HIDE: c_int = 0;
pub const SW_SHOW: c_int = 5;

// 颜色
pub const COLOR_WINDOW: c_int = 5;

// 菜单
pub const MF_STRING: w.UINT = 0x00000000;
pub const MF_SEPARATOR: w.UINT = 0x00000800;
pub const MF_GRAYED: w.UINT = 0x00000001;
pub const MF_DISABLED: w.UINT = 0x00000002;
pub const MF_POPUP: w.UINT = 0x00000010;
pub const TPM_RIGHTBUTTON: w.UINT = 0x0002;
pub const TPM_LEFTALIGN: w.UINT = 0x0000;
pub const TPM_BOTTOMALIGN: w.UINT = 0x0020;
pub const TPM_RETURNCMD: w.UINT = 0x0100;
pub const TPM_NONOTIFY: w.UINT = 0x0080;

// 菜单项信息
pub const MIIM_STRING: w.DWORD = 0x00000040;
pub const MIIM_FTYPE: w.DWORD = 0x00000100;
pub const MIIM_ID: w.DWORD = 0x00000002;
pub const MIIM_STATE: w.DWORD = 0x00000001;

// 控件风格（按钮/编辑框/静态文本）
pub const SS_LEFT: w.DWORD = 0x00000000;
pub const SS_CENTER: w.DWORD = 0x00000001;
pub const BS_PUSHBUTTON: w.DWORD = 0x00000000;
pub const BS_DEFPUSHBUTTON: w.DWORD = 0x00000001;
pub const BS_CHECKBOX: w.DWORD = 0x00000002;
pub const BS_AUTOCHECKBOX: w.DWORD = 0x00000003;
pub const ES_AUTOHSCROLL: w.DWORD = 0x00000080;
pub const ES_AUTOVSCROLL: w.DWORD = 0x00000040;
pub const ES_PASSWORD: w.DWORD = 0x00000020;
pub const ES_MULTILINE: w.DWORD = 0x00000004;
pub const ES_WANTRETURN: w.DWORD = 0x00001000;
pub const CBS_DROPDOWN: w.DWORD = 0x00000002;
pub const CBS_DROPDOWNLIST: w.DWORD = 0x00000003;
pub const CBS_AUTOHSCROLL: w.DWORD = 0x00000040;
pub const WS_VSCROLL: w.DWORD = 0x00200000;
pub const ES_NOHIDESEL: w.DWORD = 0x00000100;

// BM_GETCHECK / BST_CHECKED
pub const BM_GETCHECK: w.UINT = 0x00F0;
pub const BST_CHECKED: LRESULT = 1;
pub const BST_UNCHECKED: LRESULT = 0;

// WM_COMMAND 高字通知码
pub const BN_CLICKED: u16 = 0;
pub const CBN_SELCHANGE: u16 = 1;

// 注册类
pub const CS_HREDRAW: w.UINT = 0x0002;
pub const CS_VREDRAW: w.UINT = 0x0001;

// LoadIcon / LoadCursor
pub const IDI_APPLICATION: w.LPCWSTR = @ptrFromInt(32512);
pub const IDC_ARROW: w.LPCWSTR = @ptrFromInt(32512);

// 注册热键修饰符
pub const MOD_ALT: w.UINT = 0x0001;
pub const MOD_CONTROL: w.UINT = 0x0002;
pub const MOD_SHIFT: w.UINT = 0x0004;
pub const MOD_WIN: w.UINT = 0x0008;
pub const MOD_NOREPEAT: w.UINT = 0x4000;

// 虚拟键码
pub const VK_CONTROL: c_int = 0x11;
pub const VK_SHIFT: c_int = 0x10;
pub const VK_MENU: c_int = 0x12; // Alt
pub const VK_LWIN: c_int = 0x5B;
pub const VK_RWIN: c_int = 0x5C;
pub const VK_LCONTROL: c_int = 0xA2;
pub const VK_RCONTROL: c_int = 0xA3;
pub const VK_LSHIFT: c_int = 0xA0;
pub const VK_RSHIFT: c_int = 0xA1;
pub const VK_LMENU: c_int = 0xA4;
pub const VK_RMENU: c_int = 0xA5;
pub const VK_C: c_int = 0x43;
pub const VK_V: c_int = 0x56;

// SendInput
pub const INPUT_KEYBOARD: w.DWORD = 1;
pub const INPUT_MOUSE: w.DWORD = 0;
pub const KEYEVENTF_KEYUP: w.DWORD = 0x0002;

// 剪贴板格式
pub const CF_UNICODETEXT: w.UINT = 13;

// Shell_NotifyIcon
pub const NIM_ADD: w.DWORD = 0x00000000;
pub const NIM_MODIFY: w.DWORD = 0x00000001;
pub const NIM_DELETE: w.DWORD = 0x00000002;
pub const NIF_MESSAGE: w.DWORD = 0x00000001;
pub const NIF_ICON: w.DWORD = 0x00000002;
pub const NIF_TIP: w.DWORD = 0x00000004;
pub const NIF_INFO: w.DWORD = 0x00000010;
pub const NIIF_INFO: w.DWORD = 0x00000001;
pub const NIIF_ERROR: w.DWORD = 0x00000003;

pub const NOTIFYICONDATAW_SIZE: w.DWORD = @sizeOf(NOTIFYICONDATAW);

// GetSystemMetrics
pub const SM_CXSCREEN: c_int = 0;
pub const SM_CYSCREEN: c_int = 1;

// MB_ICON
pub const MB_OK: w.UINT = 0x00000000;
pub const MB_ICONWARNING: w.UINT = 0x00000030;
pub const MB_ICONERROR: w.UINT = 0x00000010;
pub const MB_ICONINFORMATION: w.UINT = 0x00000040;

// GWL
pub const GWL_STYLE: c_int = -16;

// ---------- 结构体 ----------

pub const POINT = extern struct {
    x: c_long,
    y: c_long,
};

pub const MSG = extern struct {
    hWnd: ?w.HWND,
    message: w.UINT,
    wParam: WPARAM,
    lParam: w.LPARAM,
    time: w.DWORD,
    pt: POINT,
};

pub const WNDCLASSW = extern struct {
    style: w.UINT,
    lpfnWndProc: ?*const fn (?w.HWND, w.UINT, WPARAM, w.LPARAM) callconv(.winapi) LRESULT,
    cbClsExtra: c_int = 0,
    cbWndExtra: c_int = 0,
    hInstance: ?w.HINSTANCE,
    hIcon: ?w.HICON,
    hCursor: ?w.HANDLE,
    hbrBackground: ?HBRUSH,
    lpszMenuName: ?w.LPCWSTR,
    lpszClassName: w.LPCWSTR,
};

pub const MENUITEMINFOW = extern struct {
    cbSize: w.UINT,
    fMask: w.DWORD,
    fType: w.DWORD = 0,
    fState: w.DWORD = 0,
    wID: w.UINT,
    hSubMenu: ?HMENU = null,
    hbmpChecked: ?w.HANDLE = null,
    hbmpUnchecked: ?w.HANDLE = null,
    dwItemData: usize = 0,
    dwTypeData: ?w.LPWSTR = null,
    cch: w.UINT = 0,
};

pub const TPMPARAMS = extern struct {
    cbSize: w.UINT,
    rcExclude: RECT,
};

pub const RECT = extern struct {
    left: c_long,
    top: c_long,
    right: c_long,
    bottom: c_long,
};

pub const KEYBDINPUT = extern struct {
    wVk: w.WORD,
    wScan: w.WORD,
    dwFlags: w.DWORD,
    time: w.DWORD,
    dwExtraInfo: usize,
};

pub const MOUSEINPUT = extern struct {
    dx: c_long,
    dy: c_long,
    mouseData: w.DWORD,
    dwFlags: w.DWORD,
    time: w.DWORD,
    dwExtraInfo: usize,
};

pub const INPUT_UNION = extern union {
    ki: KEYBDINPUT,
    mi: MOUSEINPUT,
};

pub const INPUT = extern struct {
    type: w.DWORD,
    u: INPUT_UNION,
};

pub const NOTIFYICONDATAW = extern struct {
    cbSize: w.DWORD,
    hWnd: ?w.HWND,
    uID: w.UINT,
    uFlags: w.UINT,
    uCallbackMessage: w.UINT,
    hIcon: ?w.HICON,
    szTip: [128]w.WCHAR,
    dwState: w.DWORD,
    dwStateMask: w.DWORD,
    szInfo: [256]w.WCHAR,
    uVersion: w.UINT,
    szInfoTitle: [64]w.WCHAR,
    dwInfoFlags: w.DWORD,
};

// WinHTTP 常量
pub const WINHTTP_ACCESS_TYPE_DEFAULT_PROXY: w.DWORD = 0;
pub const WINHTTP_NO_PROXY_NAME: ?*w.WCHAR = null;
pub const WINHTTP_NO_PROXY_BYPASS: ?*w.WCHAR = null;
pub const WINHTTP_NO_ADDITIONAL_HEADERS: ?*w.WCHAR = null;
pub const WINHTTP_NO_REQUEST_DATA: ?*anyopaque = null;

pub const WINHTTP_QUERY_STATUS_CODE: w.DWORD = 19;
pub const WINHTTP_QUERY_HEADER_CODE_PAGE: w.DWORD = 0;
pub const WINHTTP_QUERY_FLAG_NUMBER: w.DWORD = 0x20000000;

pub const WINHTTP_FLAG_SECURE: w.DWORD = 0x00800000;

pub const INTERNET_DEFAULT_HTTPS_PORT: u16 = 443;

// ---------- user32 ----------

pub extern "user32" fn RegisterClassW(
    lpWndClass: *const WNDCLASSW,
) callconv(.winapi) w.ATOM;

pub extern "user32" fn UnregisterClassW(
    lpClassName: w.LPCWSTR,
    hInstance: ?w.HINSTANCE,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn CreateWindowExW(
    dwExStyle: w.DWORD,
    lpClassName: ?w.LPCWSTR,
    lpWindowName: ?w.LPCWSTR,
    dwStyle: w.DWORD,
    X: c_int,
    Y: c_int,
    nWidth: c_int,
    nHeight: c_int,
    hWndParent: ?w.HWND,
    hMenu: ?HMENU,
    hInstance: ?w.HINSTANCE,
    lpParam: ?*anyopaque,
) callconv(.winapi) ?w.HWND;

pub extern "user32" fn DestroyWindow(
    hWnd: w.HWND,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn ShowWindow(
    hWnd: w.HWND,
    nCmdShow: c_int,
) callconv(.winapi) c_int;

pub extern "user32" fn DefWindowProcW(
    hWnd: ?w.HWND,
    Msg: w.UINT,
    wParam: WPARAM,
    lParam: w.LPARAM,
) callconv(.winapi) LRESULT;

pub extern "user32" fn GetMessageW(
    lpMsg: *MSG,
    hWnd: ?w.HWND,
    wMsgFilterMin: w.UINT,
    wMsgFilterMax: w.UINT,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn TranslateMessage(
    lpMsg: *const MSG,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn DispatchMessageW(
    lpMsg: *const MSG,
) callconv(.winapi) LRESULT;

pub extern "user32" fn PostQuitMessage(
    nExitCode: c_int,
) callconv(.winapi) void;

pub extern "user32" fn PostMessageW(
    hWnd: ?w.HWND,
    Msg: w.UINT,
    wParam: WPARAM,
    lParam: w.LPARAM,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn SendMessageW(
    hWnd: ?w.HWND,
    Msg: w.UINT,
    wParam: WPARAM,
    lParam: w.LPARAM,
) callconv(.winapi) LRESULT;

pub extern "user32" fn LoadIconW(
    hInstance: ?w.HINSTANCE,
    lpIconName: w.LPCWSTR,
) callconv(.winapi) ?w.HICON;

pub extern "user32" fn LoadCursorW(
    hInstance: ?w.HINSTANCE,
    lpCursorName: w.LPCWSTR,
) callconv(.winapi) ?w.HANDLE;

pub extern "user32" fn RegisterHotKey(
    hWnd: ?w.HWND,
    id: c_int,
    fsModifiers: w.UINT,
    vk: w.UINT,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn UnregisterHotKey(
    hWnd: ?w.HWND,
    id: c_int,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn SendInput(
    cInputs: w.UINT,
    pInputs: *const INPUT,
    cbSize: c_int,
) callconv(.winapi) w.UINT;

/// 查询指定虚拟键的物理状态（是否正被按下）。最高位为 1 表示按下。
pub extern "user32" fn GetAsyncKeyState(
    vKey: c_int,
) callconv(.winapi) i16;

pub extern "user32" fn GetForegroundWindow() callconv(.winapi) ?w.HWND;

pub extern "user32" fn GetSystemMetrics(
    nIndex: c_int,
) callconv(.winapi) c_int;

pub extern "user32" fn GetCursorPos(
    lpPoint: *POINT,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn SetForegroundWindow(
    hWnd: w.HWND,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn EnableWindow(
    hWnd: w.HWND,
    bEnable: w.BOOL,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn GetDlgItemTextW(
    hDlg: w.HWND,
    nIDDlgItem: c_int,
    lpString: w.LPWSTR,
    cchMax: c_int,
) callconv(.winapi) w.UINT;

pub extern "user32" fn SetDlgItemTextW(
    hDlg: w.HWND,
    nIDDlgItem: c_int,
    lpString: w.LPCWSTR,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn MessageBoxW(
    hWnd: ?w.HWND,
    lpText: w.LPCWSTR,
    lpCaption: w.LPCWSTR,
    uType: w.UINT,
) callconv(.winapi) c_int;

pub extern "user32" fn IsDialogMessageW(
    hDlg: w.HWND,
    lpMsg: *const MSG,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn GetWindowLongPtrW(
    hWnd: w.HWND,
    nIndex: c_int,
) callconv(.winapi) isize;

pub extern "user32" fn SetWindowLongPtrW(
    hWnd: w.HWND,
    nIndex: c_int,
    dwNewLong: isize,
) callconv(.winapi) isize;

pub extern "user32" fn GetDlgItem(
    hDlg: w.HWND,
    nIDDlgItem: c_int,
) callconv(.winapi) ?w.HWND;

pub extern "user32" fn SetFocus(
    hWnd: ?w.HWND,
) callconv(.winapi) ?w.HWND;

pub extern "user32" fn ScreenToClient(
    hWnd: w.HWND,
    lpPoint: *POINT,
) callconv(.winapi) w.BOOL;

// ---------- shell32 ----------

pub extern "shell32" fn Shell_NotifyIconW(
    dwMessage: w.DWORD,
    lpData: *NOTIFYICONDATAW,
) callconv(.winapi) w.BOOL;

// ---------- kernel32 ----------

pub extern "kernel32" fn GetModuleHandleW(
    lpModuleName: ?w.LPCWSTR,
) callconv(.winapi) ?w.HMODULE;

pub extern "kernel32" fn Sleep(
    dwMilliseconds: w.DWORD,
) callconv(.winapi) void;

pub extern "kernel32" fn GetLastError() callconv(.winapi) w.DWORD;

pub extern "kernel32" fn GetEnvironmentVariableW(
    lpName: w.LPCWSTR,
    lpBuffer: w.LPWSTR,
    nSize: w.DWORD,
) callconv(.winapi) w.DWORD;

pub extern "kernel32" fn lstrlenW(
    lpString: w.LPCWSTR,
) callconv(.winapi) c_int;

// ---------- gdi32 ----------

pub extern "gdi32" fn CreateSolidBrush(
    color: w.DWORD,
) callconv(.winapi) ?HBRUSH;

pub extern "gdi32" fn DeleteObject(
    ho: w.HANDLE,
) callconv(.winapi) w.BOOL;

pub extern "gdi32" fn CreateBitmap(
    nWidth: c_int,
    nHeight: c_int,
    nPlanes: w.UINT,
    nBitCount: w.UINT,
    lpBits: ?*const anyopaque,
) callconv(.winapi) ?w.HANDLE;

pub extern "gdi32" fn CreateCompatibleDC(
    hdc: ?w.HANDLE,
) callconv(.winapi) ?w.HANDLE;

pub extern "gdi32" fn SelectObject(
    hdc: w.HANDLE,
    h: w.HANDLE,
) callconv(.winapi) w.HANDLE;

pub extern "gdi32" fn DeleteDC(
    hdc: w.HANDLE,
) callconv(.winapi) w.BOOL;

pub extern "gdi32" fn SetTextColor(
    hdc: w.HANDLE,
    color: w.DWORD,
) callconv(.winapi) w.DWORD;

pub extern "gdi32" fn SetBkColor(
    hdc: w.HANDLE,
    color: w.DWORD,
) callconv(.winapi) w.DWORD;

pub extern "gdi32" fn CreateFontW(
    cHeight: c_int,
    cWidth: c_int,
    cEscapement: c_int,
    cOrientation: c_int,
    cWeight: c_int,
    bItalic: w.UINT,
    bUnderline: w.UINT,
    bStrikeOut: w.UINT,
    iCharSet: w.UINT,
    iOutPrecision: w.UINT,
    iClipPrecision: w.UINT,
    iQuality: w.UINT,
    iPitchAndFamily: w.UINT,
    pszFaceName: ?w.LPCWSTR,
) callconv(.winapi) ?w.HANDLE;

pub extern "gdi32" fn TextOutW(
    hdc: w.HANDLE,
    x: c_int,
    y: c_int,
    lpString: w.LPCWSTR,
    c: c_int,
) callconv(.winapi) w.BOOL;

pub extern "gdi32" fn Rectangle(
    hdc: w.HANDLE,
    left: c_int,
    top: c_int,
    right: c_int,
    bottom: c_int,
) callconv(.winapi) w.BOOL;

pub extern "gdi32" fn FillRect(
    hdc: w.HANDLE,
    lprc: *const RECT,
    hbr: ?HBRUSH,
) callconv(.winapi) c_int;

// 字体常量
pub const FW_BOLD: c_int = 700;
pub const FW_NORMAL: c_int = 400;
pub const DEFAULT_CHARSET: w.UINT = 1;
pub const OUT_DEFAULT_PRECIS: w.UINT = 0;
pub const CLIP_DEFAULT_PRECIS: w.UINT = 0;
pub const DEFAULT_QUALITY: w.UINT = 0;
pub const DEFAULT_PITCH: w.UINT = 0;
pub const FF_DONTCARE: w.UINT = 0;
pub const TRANSPARENT: c_int = 1;
pub const OPAQUE: c_int = 2;
pub const TA_CENTER: w.UINT = 6;
pub const TA_BASELINE: w.UINT = 24;
pub const SetTextAlign_default: w.UINT = 0;

// CreateIconIndirect 相关
pub const ICONINFO = extern struct {
    fIcon: w.BOOL,
    xHotspot: w.DWORD,
    yHotspot: w.DWORD,
    hbmMask: ?w.HANDLE,
    hbmColor: ?w.HANDLE,
};

pub extern "user32" fn CreateIconIndirect(
    piconinfo: *ICONINFO,
) callconv(.winapi) ?w.HICON;

pub extern "user32" fn DestroyIcon(
    hIcon: w.HICON,
) callconv(.winapi) w.BOOL;

// ---------- 剪贴板 ----------

pub extern "user32" fn OpenClipboard(
    hWndNewOwner: ?w.HWND,
) callconv(.winapi) w.BOOL;

pub extern "user32" fn CloseClipboard() callconv(.winapi) w.BOOL;

pub extern "user32" fn EmptyClipboard() callconv(.winapi) w.BOOL;

pub extern "user32" fn GetClipboardData(
    uFormat: w.UINT,
) callconv(.winapi) ?w.HANDLE;

pub extern "user32" fn SetClipboardData(
    uFormat: w.UINT,
    hMem: ?w.HANDLE,
) callconv(.winapi) ?w.HANDLE;

// ---------- 全局内存（剪贴板用） ----------

pub extern "kernel32" fn GlobalAlloc(
    uFlags: w.UINT,
    dwBytes: usize,
) callconv(.winapi) ?w.HANDLE;

pub extern "kernel32" fn GlobalLock(
    hMem: w.HANDLE,
) callconv(.winapi) ?*anyopaque;

pub extern "kernel32" fn GlobalUnlock(
    hMem: w.HANDLE,
) callconv(.winapi) w.BOOL;

pub extern "kernel32" fn GlobalSize(
    hMem: w.HANDLE,
) callconv(.winapi) usize;

pub const GMEM_MOVEABLE: w.UINT = 0x0002;

// ---------- WinHTTP ----------

pub extern "winhttp" fn WinHttpOpen(
    pszAgentW: ?w.LPCWSTR,
    dwAccessType: w.DWORD,
    pszProxyW: ?*w.WCHAR,
    pszProxyBypassW: ?*w.WCHAR,
    dwFlags: w.DWORD,
) callconv(.winapi) ?HINTERNET;

pub extern "winhttp" fn WinHttpCloseHandle(
    hInternet: HINTERNET,
) callconv(.winapi) w.BOOL;

pub extern "winhttp" fn WinHttpConnect(
    hSession: HINTERNET,
    pswzServerName: w.LPCWSTR,
    nServerPort: u16,
    dwReserved: w.DWORD,
) callconv(.winapi) ?HINTERNET;

pub extern "winhttp" fn WinHttpOpenRequest(
    hConnect: HINTERNET,
    pwszVerb: w.LPCWSTR,
    pwszObjectName: w.LPCWSTR,
    pwszVersion: ?w.LPCWSTR,
    pwszReferrer: ?w.LPCWSTR,
    ppwszAcceptTypes: ?*?w.LPCWSTR,
    dwFlags: w.DWORD,
) callconv(.winapi) ?HINTERNET;

pub extern "winhttp" fn WinHttpAddRequestHeaders(
    hRequest: HINTERNET,
    pwszHeaders: w.LPCWSTR,
    dwHeadersLength: w.DWORD,
    dwModifiers: w.DWORD,
) callconv(.winapi) w.BOOL;

pub extern "winhttp" fn WinHttpSendRequest(
    hRequest: HINTERNET,
    lpszHeaders: ?w.LPCWSTR,
    dwHeadersLength: w.DWORD,
    lpOptional: ?*anyopaque,
    dwOptionalLength: w.DWORD,
    dwTotalLength: w.DWORD,
    dwContext: usize,
) callconv(.winapi) w.BOOL;

pub extern "winhttp" fn WinHttpReceiveResponse(
    hRequest: HINTERNET,
    lpReserved: ?*anyopaque,
) callconv(.winapi) w.BOOL;

pub extern "winhttp" fn WinHttpQueryHeaders(
    hRequest: HINTERNET,
    dwInfoLevel: w.DWORD,
    pwszName: ?w.LPCWSTR,
    lpBuffer: ?*anyopaque,
    lpdwBufferLength: *w.DWORD,
    lpdwIndex: ?*w.DWORD,
) callconv(.winapi) w.BOOL;

pub extern "winhttp" fn WinHttpReadData(
    hRequest: HINTERNET,
    lpBuffer: *anyopaque,
    dwNumberOfBytesToRead: w.DWORD,
    lpdwNumberOfBytesRead: *w.DWORD,
) callconv(.winapi) w.BOOL;

pub const WINHTTP_ADDREQ_FLAG_ADD: w.DWORD = 0x20000000;
pub const WINHTTP_ADDREQ_FLAG_REPLACE: w.DWORD = 0x80000000;

// ---------- 辅助函数 ----------

/// UTF-8 字符串转宽字符串（分配器分配，含 \0 终止）。
pub fn toWide(allocator: std.mem.Allocator, s: []const u8) ![:0]u16 {
    return std.unicode.utf8ToUtf16LeAllocZ(allocator, s);
}

/// 宽字符串转 UTF-8（分配器分配）。len 个 wchar（不含终止符）。
pub fn fromWide(allocator: std.mem.Allocator, ws: []const u16) ![]u8 {
    return std.unicode.utf16LeToUtf8Alloc(allocator, ws);
}

/// 宽字符串（以 \0 结束）的长度。
pub fn wcslen(ws: [*:0]const u16) usize {
    var i: usize = 0;
    while (ws[i] != 0) : (i += 1) {}
    return i;
}
