const std = @import("std");
const app = @import("app.zig").app;
const Python = @import("python.zig").Python;

pub const Vars = union(enum) {
    listen: struct { port: u16 },
    script: struct { file: str },
    // package: struct { dir: str, main: ?str },
    blob: struct { file: str },
    stdin,
    package,
    emit,
};

pub const Default = struct {
    uv: bool = true,
    args: []const str = &.{""},
    stdout: bool = false,
};

pub fn main(init: std.process.Init) !void {
    const raw_args = try init.minimal.args.toSlice(init.gpa);
    defer init.gpa.free(raw_args);
    var p: Parser = .init(init);
    defer p.deinit();
    const v: Vars = if (raw_args.len < 2)
        .{ .listen = .{ .port = 3213 } }
    else
        p.parse(raw_args) catch {
            const err: std.Io.File = .stderr();
            try err.writeStreamingAll(init.io,
                \\ Usage
                \\ zeus [--port] [PORT] 
                \\ run shell inside zeus and listen for inputs over TCP at PORT
                \\ Flags
                \\ --port    port to use for TCP listener
                \\
                \\ zeus FILE [...ARGS]
                \\ FILE is a file on disk that is evaluated by zeus. If FILE has a .py extension
                \\ zeus will run the file in a python shell with stdout connected to the zig python parser
                \\ and displayed by the GUI
                \\ Flags
                \\ ...ARGS   arguments to be passed to the script 
                \\ --stoudt  echo script outputs to stdout instead of GUI capture
                \\
                \\ zeus --package --dir DIR [...ARGS] 
                \\ package a python source directory into a .pyz zipped format 
                \\ Flags
                \\ --dir DIR 
            );
            std.process.exit(1);
        };
    std.log.debug("v {any}", .{v});
    var mem: Python = try .init(v, p.s, init.arena, init.io);
    defer mem.deinit();
    if (p.s.stdout or v == .package) return;
    try mem.run();
    try app(init.io, init.gpa, &mem);
}

const str = []const u8;
const Parser = struct {
    h: std.StringHashMap([]const u8),
    s: Default = .{},

    fn init(in: std.process.Init) Parser {
        return .{ .h = .init(in.gpa) };
    }

    fn parse(self: *Parser, raw_args: []const str) !Vars {
        var i: usize = 1;
        for (raw_args) |a| std.log.debug("arg: {s}", .{a});
        while (i < raw_args.len) : (i += 1) {
            const a = raw_args[i];
            std.log.debug("a {s}", .{a});
            if (std.mem.eql(u8, a, "--")) {
                self.s.args = raw_args[i + 1 ..];
                break;
            } else if (std.mem.eql(u8, a, "--stdout")) {
                self.s.stdout = true;
            } else if (std.mem.eql(u8, a, "--stdin")) {
                return .stdin;
            } else if (std.mem.eql(u8, a, "--emit")) {
                return .emit;
            } else if (std.mem.eql(u8, a, "--package")) {
                self.s.args = raw_args[i + 1 ..];
                return .package;
            }
            if (std.mem.startsWith(u8, a, "--")) {
                if (i + 1 < raw_args.len) {
                    const b = raw_args[i + 1];
                    if (b[0] != '-') {
                        i += 1;
                        try self.h.put(std.mem.trim(u8, a, "-"), b);
                    }
                } else try self.h.put(std.mem.trim(u8, a, "-"), "na");
            } else {
                if (std.mem.endsWith(u8, a, ".py")) {
                    self.s.args = raw_args[i + 1 ..];
                    return .{ .script = .{ .file = a } };
                } else {
                    return .{ .blob = .{ .file = a } };
                    // try self.h.put("blob", a);
                }
            }
        }
        return self.emit();
    }

    fn emit(self: Parser) !Vars {
        if (self.h.get(".py")) |x| {
            return .{ .script = .{ .file = x } };
        } else if (self.h.get("blob")) |x| {
            return .{ .blob = .{ .file = x } };
        } else if (self.h.contains("package")) {
            return .package;
            // return .{ .package = .{ .dir = self.h.get("dir") orelse "src", .main = self.h.get("main") } };
        } else {
            return .{ .listen = .{ .port = try std.fmt.parseInt(u16, self.h.get("port") orelse "3213", 10) } };
        }
    }

    fn deinit(self: *Parser) void {
        self.h.deinit();
    }
};
