const std = @import("std");
const net = std.Io.net;
const print = std.debug.print;

pub fn listen(io: std.Io, in: *std.Io.Writer, port: u16) void {
    const localhost: net.IpAddress = .{ .ip4 = .{ .bytes = .{ 127, 0, 0, 1 }, .port = port } };

    var server = localhost.listen(io, .{
        .reuse_address = true,
    }) catch @panic("port already in use");
    defer server.deinit(io);

    var stream_buf: [4096]u8 = undefined;
    while (true) {
        std.debug.print("waiting for msg \n", .{});
        const client = server.accept(io) catch break;
        defer client.close(io);
        var reader = client.reader(io, &stream_buf);
        var r = reader.stream.reader(io, &stream_buf);
        var q = &r.interface;
        const n = q.readSliceShort(&stream_buf) catch break;
        // std.debug.print("msg: {s}", .{stream_buf[0..n]});
        if (n == 0) continue;
        in.writeAll(stream_buf[0..n]) catch @panic("fail");
        in.flush() catch break;
    }
}

fn handleClient(client: net.Server.Connection, buf: []u8) ![]u8 {
    var reader = client.stream.reader(&buf);
    const r = &reader.interface();
    const n = try r.*.readSliceShort(&buf);
    return buf[0..n];
}
