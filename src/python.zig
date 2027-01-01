const std = @import("std");
const elts = @import("elts.zig");
const tables = @import("tables.zig");
const types = @import("pytypes.zig");
const listen = @import("tcp.zig").listen;
const builtin = @import("builtin");
const C = @import("raylib-backend").c;

const list = std.ArrayList;
const mlist = std.MultiArrayList;
const Type = enum {
    txt,
    matrix,
    png,
    compound,
    mesh,
    df,
    table,
};

fn resetTables() void {
    tables.visible_cols = 0;
    tables.visible_rows = 0;
    tables.start_col_idx = 0;
    tables.start_row_idx = 0;
}

pub const Channel = union(Type) {
    txt: types.Text,
    matrix: list(types.Matrix),
    png: std.MultiArrayList(types.Blob),
    compound: list(types.Video),
    mesh: std.MultiArrayList(types.Mesh),
    df: list(types.Panda),
    table: types.Table,

    fn consume(self: *Channel) !void {
        const f = &reader_handle.interface;
        switch (self.*) {
            .txt => |*a| {
                try a.fromStream(f, allocator);
                elts.scroll_lock = true;
            },
            .matrix => |*a| {
                try a.append(allocator, try .fromStream(f, allocator));
                resetTables();
            },
            .png => |*a| try a.append(allocator, try .fromStream(f, allocator)),
            .compound => |*a| try a.append(allocator, try .fromStream(f, allocator)),
            .df => |*a| {
                try a.append(allocator, try .fromStream(f, allocator));
                resetTables();
            },
            .mesh => |*a| {
                try a.append(allocator, try .fromStream(f, allocator));
                elts.reload = true;
            },
            .table => |*a| try a.append(f, allocator),
        }
    }
    fn emptyChannel(t: Type) Channel {
        return switch (t) {
            .txt => .{ .txt = .empty },
            .matrix => .{ .matrix = .empty },
            .png => .{ .png = .empty },
            .compound => .{ .compound = .empty },
            .df => .{ .df = .empty },
            .mesh => .{ .mesh = .empty },
            .table => .{ .table = .{} },
        };
    }

    pub fn len(self: Channel) usize {
        return switch (self) {
            .txt => 1,
            .matrix => |a| a.items.len,
            .png => |a| a.len,
            .compound => |a| a.items.len,
            .df => |a| a.items.len,
            .mesh => |a| a.len,
            .table => |a| if (a.data.len > 0) 1 else 0,
        };
    }
};

var b: []u8 = "";
const Timer = struct {
    awake: bool = false,
    time: std.Io.Timestamp = .zero,
    buffer: [300]u8 = undefined,
    thread: std.Io.Future(void) = undefined,

    fn wake(self: *Timer) void {
        self.awake = true;
        self.time = .now(io, .real);
        self.thread = io.async(Timer.ping, .{self});
    }

    pub fn ping(self: *Timer) void {
        while (true) {
            self.update();
            C.glfwPostEmptyEvent();
            std.Io.sleep(io, .fromMilliseconds(100), .real) catch return;
        }
    }

    fn update(self: *Timer) void {
        const ms = @as(f32, @floatFromInt(self.time.durationTo(.now(io, .real)).toMilliseconds())) / 1000;
        b = std.fmt.bufPrint(self.buffer[0..], "+++ {d:.1}s", .{ms}) catch @constCast("err");
    }

    fn sleep(self: *Timer) void {
        self.awake = false;
        self.thread.cancel(io);
        b = "";
    }
};

var io: std.Io = undefined;
var reader_handle: std.Io.File.Reader = undefined;
var allocator: std.mem.Allocator = undefined;

const main = @import("main.zig");
const hermes = @embedFile("hermes.pyz");
const import = @embedFile("import.py");

pub const Python = struct {
    var mutex: std.Io.Mutex = .init;
    var thread: std.Io.Future(void) = undefined;
    var arena: *std.heap.ArenaAllocator = undefined;
    var timer: Timer = .{};
    var stdin: std.Io.File.Writer = undefined;
    var pthread: std.Io.Future(void) = undefined;
    var cmd: []const [:0]const u8 = undefined;
    var child: std.process.Child = undefined;
    var variant: main.Variants = undefined;
    var defaults: main.Default = undefined;
    var channel_buf: [20]Channel = undefined;
    var stdout_buf: [4096]u8 = undefined;
    var port: u16 = undefined;

    channels: std.ArrayList(Channel) = .initBuffer(&channel_buf),

    fn populateRader() !void {
        std.log.debug("variant {any} defaults {any}", .{ variant, defaults });
        reader_handle = switch (variant) {
            .stdin => std.Io.File.stdin().reader(io, &stdout_buf),
            .blob => |l| blk: {
                const f = try std.Io.Dir.openFile(.cwd(), io, l.file, .{});
                break :blk f.reader(io, &stdout_buf);
            },
            .listen => |l| blk: {
                var args_storage = [_][]const u8{ "python", "-u", "-c", import, "--listen" };
                var args: [][]const u8 = &args_storage;
                if (defaults.uv) args = try std.mem.concat(allocator, []const u8, &.{ &.{ "uv", "run" }, args });
                child = std.process.spawn(io, .{
                    .argv = args,
                    .stdin = .pipe,
                    .stdout = if (defaults.stdout) .inherit else .pipe,
                }) catch {
                    std.process.fatal(msg, .{});
                };
                stdin = child.stdin.?.writer(io, &.{});
                try stdin.interface.writeInt(u64, hermes.len, .little);
                try stdin.interface.writeAll(hermes);
                try stdin.interface.flush();
                pthread = io.async(listen, .{ io, &stdin.interface, l.port });
                if (defaults.stdout) {
                    std.process.exit((try child.wait(io)).exited);
                } else {
                    break :blk child.stdout.?.reader(io, &stdout_buf);
                }
            },
            .debug => blk: {
                child = try std.process.spawn(io, .{
                    .argv = &.{ "uv", "run", "python", "-u", "-m", "hermes", "--listen" },
                    .stdin = .pipe,
                    .stdout = if (defaults.stdout) .inherit else .pipe,
                });
                stdin = child.stdin.?.writer(io, &.{});
                pthread = io.async(listen, .{ io, &stdin.interface, 3213 });
                if (defaults.stdout) {
                    std.process.exit((try child.wait(io)).exited);
                } else {
                    break :blk child.stdout.?.reader(io, &stdout_buf);
                }
            },
            .script => |l| blk: {
                var args = try std.mem.concat(allocator, []const u8, &.{
                    &.{ "python", "-u", "-c", import, "--script", l.file, "--" },
                    defaults.args,
                });
                if (defaults.uv) {
                    args = try std.mem.concat(allocator, []const u8, &.{ &.{ "uv", "run" }, args });
                }
                // for (defaults.args) |a| std.log.debug("args {s}", .{a});
                child = std.process.spawn(io, .{
                    .argv = args,
                    .stdin = .pipe,
                    .stdout = if (defaults.stdout) .inherit else .pipe,
                }) catch {
                    std.process.fatal(msg, .{});
                };
                stdin = child.stdin.?.writer(io, &.{});
                try stdin.interface.writeInt(u64, hermes.len, .little);
                try stdin.interface.writeAll(hermes);
                try stdin.interface.flush();
                if (defaults.stdout) {
                    std.process.exit((try child.wait(io)).exited);
                } else {
                    break :blk child.stdout.?.reader(io, &stdout_buf);
                }
            },
            .package => {
                var args_storage = [_][]const u8{
                    "python", "-c", import, "--package",
                };
                var args: [][]const u8 = &args_storage;
                if (defaults.uv) args = try std.mem.concat(
                    allocator,
                    []const u8,
                    &.{ &.{ "uv", "run" }, args },
                );
                // if (s.embed) args = try std.mem.concat(allocator, []const u8, &.{ args, &.{"--embed"} });
                // if (s.raw) args = try std.mem.concat(allocator, []const u8, &.{ args, &.{"--raw"} });
                // if (l.main) |m| args = try std.mem.concat(allocator, []const u8, &.{ args, &.{ "--main", m } });
                args = try std.mem.concat(allocator, []const u8, &.{ args, defaults.args });
                child = try std.process.spawn(io, .{
                    .argv = args,
                    .stdin = .pipe,
                    .stdout = .inherit,
                });
                stdin = child.stdin.?.writer(io, &.{});
                try stdin.interface.writeInt(u64, hermes.len, .little);
                try stdin.interface.writeAll(hermes);
                try stdin.interface.flush();
                std.process.exit((try child.wait(io)).exited);
            },
            .emit => {
                const out: std.Io.File = .stdout();
                var buf: [4096]u8 = undefined;
                var writer = out.writerStreaming(io, &buf);
                const w = &writer.interface;
                try w.writeInt(u64, import.len, .little);
                try w.writeAll(import);
                try w.writeInt(u64, hermes.len, .little);
                try w.writeAll(hermes);
                std.process.exit(0);
            },
        };
    }

    pub fn init(Variant: main.Variants, Defaults: main.Default, a: *std.heap.ArenaAllocator, Io: std.Io) !Python {
        arena = a;
        allocator = arena.allocator();
        io = Io;
        variant = Variant;
        defaults = Defaults;
        try Python.populateRader();
        return .{};
    }

    pub fn restart(self: *Python) !void {
        try Python.populateRader();
        try self.run();
    }

    fn newChannel(self: *Python) !void {
        const t = try reader_handle.interface.takeByte();
        std.log.debug("new channel type {}", .{@as(Type, @enumFromInt(t))});
        const tt: Type = @enumFromInt(t);
        self.channels.appendAssumeCapacity(.emptyChannel(tt));
    }

    pub fn time(_: Python) []u8 {
        return b;
    }

    fn activate(self: *Python) void {
        while (true) {
            var trigger = false;
            const c = reader_handle.interface.takeByte() catch break;
            std.log.debug("channel : {d}\n", .{c});

            switch (c) {
                255 => {
                    self.newChannel() catch {};
                    continue;
                },
                254 => {
                    if (timer.awake) timer.sleep() else timer.wake();
                    continue;
                },
                0 => {},
                else => trigger = true,
            }
            if (c >= self.channels.items.len) continue;
            const channel = &self.channels.items[c];

            mutex.lock(io) catch {};
            defer mutex.unlock(io);

            channel.consume() catch {};
            if (trigger) {
                if (!elts.tab_lock and self.channels.items[c] != .table) {
                    const l = self.channels.items[c].len();
                    if (l > 0) {
                        elts.channel_idx = l - 1;
                        elts.max_idx = l;
                        elts.tab_counter = c;
                    }
                }
            }
            elts.scroll_lock = true;
            C.glfwPostEmptyEvent();
        }
    }

    pub fn refresh(_: *Python) void {
        C.glfwPostEmptyEvent();
    }

    pub fn run(self: *Python) !void {
        thread = io.async(Python.activate, .{self});
    }

    pub fn reset(self: *Python) void {
        _ = arena.reset(.free_all);
        for (self.channels.items) |*cc| {
            if (cc.* != .txt) cc.* = .emptyChannel(cc.*);
        }
    }

    pub fn lock(_: *Python) !void {
        try mutex.lock(io);
    }

    pub fn unlock(_: *Python) void {
        mutex.unlock(io);
    }

    pub fn _io(_: Python) std.Io {
        return io;
    }

    // send SIGINT to the child
    pub fn cancel(_: *Python) void {
        // TODO: Windows implementation
        if (variant == .listen or variant == .script) {
            if (builtin.os.tag != .windows) {
                std.log.debug("sigint to child", .{});
                std.posix.kill(child.id.?, .INT) catch {};
            }
        }
    }

    pub fn deinit(_: *Python) void {
        thread.cancel(io);
        switch (variant) {
            .listen => {
                pthread.cancel(io);
                child.kill(io);
            },
            .debug => {
                pthread.cancel(io);
                child.kill(io);
            },
            .package => {
                _ = child.wait(io) catch {};
            },
            .script => {
                _ = child.wait(io) catch {};
            },
            else => {},
        }
    }
};

const msg = "Could not start python process. Pass --uv if you want uv to resolve venv, or activate venv by hand.";
