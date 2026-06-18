const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const exe_mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    // 链接 Windows 系统库（WinHTTP 做 HTTPS，其余做托盘/窗口/剪贴板/按键模拟）。
    exe_mod.linkSystemLibrary("winhttp", .{});
    exe_mod.linkSystemLibrary("user32", .{});
    exe_mod.linkSystemLibrary("shell32", .{});
    exe_mod.linkSystemLibrary("gdi32", .{});
    exe_mod.linkSystemLibrary("ole32", .{});
    exe_mod.linkSystemLibrary("kernel32", .{});

    const exe = b.addExecutable(.{
        .name = "DeepSeekTranslator",
        .root_module = exe_mod,
    });
    // GUI 子系统：不弹控制台黑窗。
    exe.subsystem = .windows;
    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    if (b.args) |args| run_cmd.addArgs(args);
    const run_step = b.step("run", "Run the DeepSeekTranslator tray app");
    run_step.dependOn(&run_cmd.step);

    // ---- 单元测试 ----
    // `zig build test` 运行 src 下各模块的 test 块（如 translator.zig 的 splitUrl 回归测试）。
    const test_mod = b.createModule(.{
        .root_source_file = b.path("src/translator.zig"),
        .target = target,
        .optimize = optimize,
    });
    // translator.zig 间接 import win32.zig（含 extern 声明），需要链接这些系统库才能链接通过。
    test_mod.linkSystemLibrary("winhttp", .{});
    test_mod.linkSystemLibrary("user32", .{});
    test_mod.linkSystemLibrary("shell32", .{});
    test_mod.linkSystemLibrary("gdi32", .{});
    test_mod.linkSystemLibrary("ole32", .{});
    test_mod.linkSystemLibrary("kernel32", .{});

    const tests = b.addTest(.{
        .root_module = test_mod,
    });
    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&run_tests.step);
}
