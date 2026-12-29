const dvui = @import("dvui");
const std = @import("std");
const Memory = @import("python.zig").Python;
const dvui_frame = @import("frame.zig").dvui_frame;
const theme = @import("theme.zig");

const RaylibBackend = @import("raylib-backend");
pub const raylib = RaylibBackend.c;
comptime {
    std.debug.assert(@hasDecl(RaylibBackend, "RaylibBackend"));
}

pub fn app(io: std.Io, gpa: std.mem.Allocator, mem: *Memory) !void {
    if (@import("builtin").os.tag == .windows) { // optional
        dvui.Backend.Common.windowsAttachConsole() catch {};
    }
    RaylibBackend.enableRaylibLogging();

    var backend = try RaylibBackend.initWindow(.{
        .io = io,
        .gpa = gpa,
        .size = .{ .w = 800.0, .h = 600.0 },
        .vsync = true,
        .title = "Zeus",
    });
    defer backend.deinit();
    // backend.log_events = true;

    var win = try dvui.Window.init(@src(), gpa, backend.backend(), .{
        .theme = theme.dark,
    });
    defer win.deinit();

    try main_loop(&backend, &win, mem, gpa);
}

fn main_loop(backend: *RaylibBackend, win: *dvui.Window, mem: *Memory, _: std.mem.Allocator) !void {
    main_loop: while (true) {
        raylib.BeginDrawing();

        // beginWait coordinates with waitTime below to run frames only when needed
        //
        // Raylib does not directly support waiting with event interruption.
        // In this example we assume raylib is using glfw, but
        // glfwWaitEventsTimeout doesn't tell you if it was interrupted or not.
        // So always pass true.
        const nstime = win.beginWait(true);

        // marks the beginning of a frame for dvui, can call dvui functions after this
        try win.begin(nstime);

        // send all events to dvui for processing
        try backend.addAllEvents(win);

        // if dvui widgets might not cover the whole window, then need to clear
        // the previous frame's render
        backend.clear();

        const keep_running = dvui_frame(mem);
        if (!keep_running) break :main_loop;

        // marks end of dvui frame, don't call dvui functions after this
        // - sends all dvui stuff to backend for rendering, must be called before renderPresent()
        const end_micros = try win.end(.{});
        // _ = end_micros;

        // cursor management
        backend.setCursor(win.cursorRequested());

        // waitTime and beginWait combine to achieve variable framerates
        const wait_event_micros = win.waitTime(end_micros);
        backend.EndDrawingWaitEventTimeout(wait_event_micros);
    }
}
