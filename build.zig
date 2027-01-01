const std = @import("std");
const builtin = @import("builtin");
pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const dvui_dep = b.dependency("dvui", .{ .target = target, .optimize = optimize, .backend = .raylib });
    const raylib_artifact = dvui_dep.artifact("raylib"); // raylib C library
    const dvui = dvui_dep.module("dvui_raylib");

    const mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    const exe = b.addExecutable(.{
        .name = "zeus",
        .root_module = mod,
    });
    exe.root_module.addImport("dvui", dvui);
    exe.root_module.addImport("raylib-backend", dvui_dep.module("raylib")); // for zls

    exe.root_module.addCSourceFile(.{
        .file = b.path("vendor/view.c"),
        .flags = &.{},
    });
    exe.root_module.addCSourceFile(.{
        .file = b.path("vendor/load_buffer.c"),
        .flags = &.{},
    });
    // exe.root_module.addIncludePath(b.path("src")); // Look for C source files
    exe.root_module.addIncludePath(b.path("vendor")); // Look for C source files
    if (builtin.os.tag == .linux) {
        exe.root_module.linkSystemLibrary("X11", .{});
        exe.root_module.linkSystemLibrary("GL", .{});
    }
    exe.root_module.linkLibrary(raylib_artifact);

    const compile_step = b.step("zeus", "Compile zeus");
    compile_step.dependOn(&b.addInstallArtifact(exe, .{}).step);
    b.getInstallStep().dependOn(compile_step);

    b.installArtifact(exe);
    const run_exe = b.addRunArtifact(exe);
    const run_step = b.step("run", "Run the application");
    run_step.dependOn(&run_exe.step);
}
