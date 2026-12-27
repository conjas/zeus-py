const std = @import("std");
const dvui = @import("dvui");

fn stream_consume(stream: *std.Io.Reader, allocator: std.mem.Allocator) ![]u8 {
    const size = try stream.takeInt(u64, .little);
    // std.log.debug("size of bytes {}", .{size});
    return try stream.readAlloc(allocator, size);
}

pub const Table = struct {
    header: [][]u8 = undefined,
    data: []std.ArrayList(f32) = undefined,
    init: bool = false,

    pub fn append(self: *Table, stream: *std.Io.Reader, allocator: std.mem.Allocator) !void {
        if (!self.init) {
            const title = try stream_consume(stream, allocator);
            std.log.debug("header {s}", .{title});
            const ncols = std.mem.countScalar(u8, title, ',') + 1;
            self.header = try allocator.alloc([]u8, ncols);
            var words = std.mem.splitScalar(u8, title, ',');
            for (0..ncols) |i| self.header[i] = @constCast(words.next().?);
            self.init = true;
            self.data = try allocator.alloc(std.ArrayList(f32), ncols);
            for (self.data) |*d| d.* = .empty;
        } else {
            const size = try stream.takeInt(u64, .little);
            const load = try stream.take(size * @sizeOf(f32));
            const floats = std.mem.bytesAsSlice(f32, load);
            std.log.debug("floats read {any}", .{floats});
            for (0.., floats) |i, f| try self.data[i].append(allocator, f);
            std.log.debug("finished appending", .{});
            std.log.debug("data shape {} {}", .{ self.data.len, self.data[0].items.len });
        }
    }
};

pub const Video = struct {
    video: [][]dvui.Color.PMA,
    shape: [5]u64,
    x: []f32,
    y: []f32,
    starts: []f32,
    ends: []f32,
    minx: f64,
    maxx: f64,
    miny: f64,
    maxy: f64,

    pub fn from_stream(stream: *std.Io.Reader, allocator: std.mem.Allocator) !Video {
        var shape: [5]u64 = undefined;
        try stream.readSliceEndian(u64, &shape, .little);
        const f, const q, const n, const w, const h = shape;
        std.log.debug("shape: {any}", .{shape});
        const vec = try stream.readSliceEndianAlloc(allocator, f32, 2 * f, .little);
        const x = vec[0..f];
        const y = vec[f..];

        const qs = try stream.readSliceEndianAlloc(allocator, f32, 2 * q, .little);
        const starts = qs[0..q];
        const ends = qs[q..];
        std.log.debug("ends len : {} ", .{ends.len});

        std.log.debug("n w h : {} {} {}", .{ n, w, h });
        const size = n * w * h * 4;
        const new = try stream.readAlloc(allocator, size);

        var video = try allocator.alloc([]dvui.Color.PMA, n);
        std.log.debug("len video {any}", .{video.len / 512 * 512});
        const dim = h * w * 4;
        for (0..n) |idx| {
            video[idx] = @ptrCast(new[idx * dim .. (idx + 1) * dim]);
        }

        const mx, const mX = std.mem.minMax(f32, x);
        const my, const mY = std.mem.minMax(f32, y);

        return .{
            .video = video,
            .x = x,
            .y = y,
            .shape = shape,
            .minx = @floatCast(mx),
            .maxx = @floatCast(mX),
            .miny = @floatCast(my),
            .maxy = @floatCast(mY),
            .starts = starts,
            .ends = ends,
        };
    }

    pub fn frame(self: *const Video, idx: usize) dvui.ImageSource {
        // std.log.debug("idx {any}", .{idx});
        return .{ .pixelsPMA = .{
            .rgba = self.video[idx],
            .width = @intCast(self.shape[4]),
            .height = @intCast(self.shape[3]),
            .interpolation = .nearest,
        } };
    }

    const gridline_color = dvui.Color.fromHSLuv(0, 0, 50, 90);
    pub fn axes(self: *const Video) struct { dvui.PlotWidget.Axis, dvui.PlotWidget.Axis } {
        return .{ .{
            .name = "X",
            .min = self.minx,
            .max = self.maxx,
            .ticks = .{
                .side = .left_or_top,
                .subticks = true,
            },
            .gridline_color = gridline_color,
        }, .{
            .name = "Y",
            .min = self.miny,
            .max = self.maxy,
            .ticks = .{
                .side = .left_or_top,
                .subticks = true,
            },
            .gridline_color = gridline_color,
        } };
    }

    pub fn curve(self: *const Video, plt: *dvui.PlotWidget) void {
        for (0..self.starts.len) |i| {
            plt.bar(.{
                .x = @floatCast(self.starts[i]),
                .w = @floatCast(self.ends[i] - self.starts[i]),
                .y = self.miny,
                .h = self.maxy,
                .color = dvui.Color.green.opacity(0.9),
            });
        }
        var s = plt.line();
        defer s.deinit();
        if (self.x.len > 0) {
            for (0..self.x.len) |i| {
                s.point(@floatCast(self.x[i]), @floatCast(self.y[i]));
            }
            s.stroke(3, dvui.themeGet().focus);
        }
    }

    pub fn line(self: *const Video, plt: *dvui.PlotWidget, loc: f64) void {
        var s2 = plt.line();
        defer s2.deinit();
        s2.point(loc, self.miny);
        s2.point(loc, self.maxy);
        s2.stroke(1, dvui.themeGet().app1.border.?);
    }
};

pub const Blob = struct {
    bytes: []u8,
    meta: []u8,

    pub fn from_stream(stream: *std.Io.Reader, allocator: std.mem.Allocator) !Blob {
        const meta_size = try stream.takeInt(usize, .little);
        const data_size = try stream.takeInt(usize, .little);
        const meta = try stream.readAlloc(allocator, meta_size);
        // std.log.debug("new meta {s}", .{meta});
        const bytes = try stream.readAlloc(allocator, data_size);
        return .{ .bytes = bytes, .meta = meta };
    }
};

pub const Panda = struct {
    shape: [2]usize,
    title: [][]const u8,
    body: [][]const u8,
    const Self = @This();

    pub fn from_stream(stream: *std.Io.Reader, allocator: std.mem.Allocator) !Self {
        var shape: [2]u64 = undefined;
        try stream.readSliceEndian(u64, &shape, .little);
        const size = try stream.takeInt(u64, .little);
        const data = try stream.readAlloc(allocator, size);
        // std.log.debug("data size {d}", .{size});
        // std.log.debug("data read {s}", .{data});
        // std.log.debug("shape {any}", .{shape});

        // std.log.debug("next loc {any}", .{ std.mem.findScalarPos(u8, data, 1, ',')});
        const title = try allocator.alloc([]const u8, shape[1]);
        // const body = try allocator.alloc([]u8, s - shape[1]);
        const body = try allocator.alloc([]const u8, shape[0] * shape[1]);

        var lines = std.mem.splitScalar(u8, data, '\n');
        var first = std.mem.splitScalar(u8, lines.next().?, ',');
        _ = first.next();
        for (0..shape[1]) |i| title[i] = first.next().?;
        for (0..shape[0]) |i| {
            var line = std.mem.splitScalar(u8, lines.next().?, ',');
            _ = line.next();
            for (0..shape[1]) |j| {
                body[i * shape[1] + j] = line.next().?;
            }
        }

        return .{
            .shape = shape,
            .title = title,
            .body = body,
        };
    }
};

pub const Matrix = struct {
    data: []f32,
    nrows: u64,
    ncols: u64,

    pub fn from_stream(stream: *std.Io.Reader, allocator: std.mem.Allocator) !Matrix {
        var shape: [2]u64 = undefined;
        try stream.readSliceEndian(u64, &shape, .little);
        const nrows = shape[0];
        const ncols = shape[1];
        const arr = try stream.readSliceEndianAlloc(allocator, f32, nrows * ncols, .little);
        return .{ .data = arr, .nrows = nrows, .ncols = ncols };
    }
};

pub const Mesh = struct {
    data: []align(4) u8,
    meta: []u8,

    pub fn from_stream(stream: *std.Io.Reader, allocator: std.mem.Allocator) !Mesh {
        const sizemeta = try stream.takeInt(u64, .little);
        const size = try stream.takeInt(u64, .little);
        const meta = try stream.readAlloc(allocator, sizemeta);
        const data = try allocator.alignedAlloc(u8, .fromByteUnits(4), size);
        std.log.debug("read mesh data {}", .{data.len});
        try stream.readSliceAll(data);
        return .{ .data = data, .meta = meta };
    }
};

pub const Text = struct {
    buffer: [20000]u8 = undefined,
    head: usize = 0,
    full: bool = false,

    const Self = @This();

    pub fn from_stream(self: *Self, stream: *std.Io.Reader, _: std.mem.Allocator) !void {
        const size = try stream.takeInt(u64, .little);
        // if (self.head > 0) std.log.debug("buffer at head {d}", .{self.buffer[self.head - 1]});
        if (self.head > 0 and (self.buffer[self.head - 1] == '\r' or try stream.peekByte() == '\r')) {
            if (std.mem.findScalarLast(u8, self.buffer[0..self.head], '\n')) |i| {
                self.head = i + 1;
            }
        }
        const headroom = self.buffer.len - self.head;
        if (size < headroom) {
            @branchHint(.likely);
            // const msg = try stream.peek(size);
            // std.log.debug("message {s}", .{msg});
            try stream.readSliceAll(self.buffer[self.head .. self.head + size]);
            self.head += size;
        } else {
            self.full = true;
            const n = size - headroom;
            try stream.readSliceAll(self.buffer[self.head..]);
            try stream.readSliceAll(self.buffer[0..n]);
            self.head = n;
        }
    }

    pub fn slices(self: *Self) struct { []u8, []u8 } {
        if (self.full) {
            return .{ self.buffer[self.head..], self.buffer[0..self.head] };
        } else {
            return .{ self.buffer[0..self.head], &.{} };
        }
    }

    pub const empty: Self = .{};
};
