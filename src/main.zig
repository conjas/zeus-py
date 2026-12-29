const std = @import("std");
const app = @import("app.zig").app;
const Python = @import("python.zig").Python;

const str = []const u8;
pub const Vars = union(enum) {
    listen: struct { port: u16 },
    script: struct { file: str },
    blob: struct { file: str },
    stdin,
    package,
    emit,
};

pub const Default = struct {
    args: []const str = &.{""},
    stdout: bool = false,
    debug: bool = false,
    uv: bool = false,
};

pub const std_options: std.Options = .{
    .log_level = .warn,
};

pub fn main(init: std.process.Init) !void {
    const raw_args = try init.minimal.args.toSlice(init.gpa);
    defer init.gpa.free(raw_args);
    var p: Parser = .{};
    const v: Vars = if (raw_args.len < 2)
        .{ .listen = .{ .port = 3213 } }
    else
        p.parse(raw_args) catch std.process.fatal(msg, .{});

    var mem: Python = try .init(v, p.s, init.arena, init.io);
    defer mem.deinit();
    if (p.s.stdout or v == .package) return;
    try mem.run();
    try app(init.io, init.gpa, &mem);
}

const Parser = struct {
    s: Default = .{},

    const E = error{ UnkownArgs, Help };

    fn parse(self: *Parser, raw_args: []const str) !Vars {
        var i: usize = 1;
        while (i < raw_args.len) : (i += 1) {
            const a = raw_args[i];
            // std.log.debug("a {s}", .{a});
            if (a[0] == '-') {
                if (std.mem.eql(u8, a, "--stdout")) {
                    self.s.stdout = true;
                } else if (std.mem.eql(u8, a, "--uv")) {
                    self.s.uv = true;
                } else if (std.mem.eql(u8, a, "--no-uv")) {
                    self.s.uv = false;
                } else if (std.mem.eql(u8, a, "--debug")) {
                    self.s.debug = true;
                } else if (std.mem.eql(u8, a, "--help")) {
                    return E.Help;
                } else if (std.mem.eql(u8, a, "-h")) {
                    return E.UnkownArgs;
                } else if (std.mem.eql(u8, a, "--port")) {
                    if (i + 1 < raw_args.len) {
                        return .{ .listen = .{ .port = try std.fmt.parseInt(u16, raw_args[i + 1], 10) } };
                    } else return E.UnkownArgs;
                    self.s.stdout = true;
                } else if (std.mem.eql(u8, a, "--stdin")) {
                    return .stdin;
                } else if (std.mem.eql(u8, a, "--emit")) {
                    return .emit;
                } else if (std.mem.eql(u8, a, "--package")) {
                    if (i + 1 < raw_args.len) {
                        self.s.args = raw_args[i + 1 ..];
                    }
                    return .package;
                } else return E.UnkownArgs;
            } else {
                if (std.mem.endsWith(u8, a, ".py")) {
                    if (i + 1 < raw_args.len) {
                        self.s.args = raw_args[i + 1 ..];
                    }
                    return .{ .script = .{ .file = a } };
                } else {
                    return .{ .blob = .{ .file = a } };
                }
            }
        }
        return .{ .listen = .{ .port = 3213 } };
    }
};

const msg =
    \\ =Usage
    \\
    \\ ==Python kernel
    \\ zeus [--uv] [--stdout] [--port PORT]
    \\ Act like a Jupyter server. Start a python kernel behind a TCP listener on port PORT (default 3213).
    \\ Code chunks sent to the server are executed by the kernel and outputs are rendered by zeus.
    \\ If the --uv option is specified, the python venv is resolved via the uv run command.
    \\ Otherwise it uses the active venv. If the --stdout flag is set the outputs are echoed to stdout instead of rendered.
    \\ In order for this to work, you will need at the ipython package in your venv.
    \\
    \\ ==Script runner
    \\ zeus [--uv] [--stdout] FILE [...ARGS]
    \\ Render `FILE` with zeus. If `FILE` has a `.py` extention, the script is run by zeus and outputs are captured and rendered. `ARGS` are
    \\ arguments passed to the script. If `FILE` has another extension, it will be interpreted as a blob. If the blob has the same byte encoding
    \\ as zeus, the ouputs can be rendered.
    \\
    \\ ===Example
    \\
    \\ zeus examples/ex.py
    \\
    \\ (run the script and render the outputs, use e.g. the script from the repo)
    \\
    \\ zeus --stdout script.py --lr 0.01 --hdim 32 > logs.blob
    \\ zeus logs.blob 
    \\
    \\ (first run the script and record the output bytes to the file `logs.blob`, then replay the logs with zeus)
    \\
    \\ ==Package python modules
    \\ zeus --package --dir DIR [--main MAIN] 
    \\ package a python source directory into a .pyz zipped format 
;
