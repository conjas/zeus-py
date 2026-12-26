const std = @import("std");
const dvui = @import("dvui");
const tables = @import("tables.zig");
const frame = @import("frame.zig");
const dark = @import("theme.zig");

var maxy: f64 = 100;
fn formatYTick(gpa: std.mem.Allocator, tick: f64) std.mem.Allocator.Error![]const u8 {
    const factor: f64 = maxy; // choose your value
    return std.fmt.allocPrint(gpa, "{d:.0}", .{factor - tick});
}

var maxx: f64 = 100;

const gridline_color = dvui.Color.fromHSLuv(0, 0, 50, 90);
var tu: usize = 0;
var tv: usize = 0;
pub var trigger = false;
pub fn selector(shape: [2]usize) void {
    var fired = false;
    {
        const hbox = dvui.box(@src(), .{ .dir = .horizontal }, .{ .gravity_x = 0.5 });
        defer hbox.deinit();

        const ty = dvui.textEntryNumber(@src(), usize, .{ .value = &tv }, .{});
        const tx = dvui.textEntryNumber(@src(), usize, .{ .value = &tu }, .{});

        if (tx.changed or ty.changed and tx.value == .Valid and ty.value == .Valid) trigger = true;
        fired = tx.enter_pressed or ty.enter_pressed;
    }

    maxx = @floatFromInt(shape[1]);
    var xaxis: dvui.PlotWidget.Axis = .{
        .name = "",
        .min = 0,
        .max = maxx,
        .ticks = .{ .side = .left_or_top, .subticks = true, .format = .{ .normal = .{ .precision = 0 } } },
        .gridline_color = gridline_color,
    };

    maxy = @floatFromInt(shape[0]);
    var yaxis: dvui.PlotWidget.Axis = .{
        .name = "",
        .min = 0,
        .max = maxy,
        .ticks = .{ .side = .both, .format = .{ .custom = &formatYTick } },
        .gridline_color = gridline_color,
    };
    const plt = dvui.plot(
        @src(),
        .{ .title = "", .x_axis = &xaxis, .y_axis = &yaxis, .border_thick = 1.0 },
        .{ .expand = .both },
    );
    defer plt.deinit();
    const evts = dvui.events();
    if (trigger and fired) {
        const q = plt.dataToScreen(.{ .x = @floatFromInt(tu), .y = maxy - @as(f64, @floatFromInt(tv)) });
        tables.p.x = q.x;
        tables.p.y = q.y;
        trigger = false;
    }
    for (evts) |*e| {
        if (!dvui.eventMatchSimple(e, plt.box.data())) continue;
        dvui.cursorSet(.hand);
        switch (e.evt) {
            .mouse => |me| {
                if (me.action == .press) {
                    dvui.dragStart(me.p, .{ .offset = me.p });
                }
                if (dvui.dragging(me.p, null)) |_| {
                    tables.p = me.p;
                    trigger = false;
                }
            },
            else => {},
        }
    }
    const xx: f64 = @floatFromInt(tables.visible_cols);
    const yy: f64 = @floatFromInt(tables.visible_rows);
    const fracx = @max(@min((tables.p.x - plt.data_rs.r.x) / plt.data_rs.r.w, 1), 0);
    const px = @min(@max(fracx * xaxis.max.? - xx / 2, 0), xaxis.max.? - xx);
    const fracy = @max(@min(1 - (tables.p.y - plt.data_rs.r.y) / plt.data_rs.r.h, 1), 0);
    const py = @min(@max(fracy * yaxis.max.? - yy / 2, 0), yaxis.max.? - yy);
    dvui.Path.stroke(.{ .points = &.{
        plt.dataToScreen(.{ .x = px, .y = py }),
        plt.dataToScreen(.{ .x = px + xx, .y = py }),
        plt.dataToScreen(.{ .x = px + xx, .y = py + yy }),
        plt.dataToScreen(.{ .x = px, .y = py + yy }),
        plt.dataToScreen(.{ .x = px, .y = py }),
    } }, .{ .thickness = 1, .color = dark.dot });
    dvui.Point.stroke(tables.p, .{ .thickness = 5, .color = dark.dot });
    const window = [2]usize{ @trunc(px), shape[0] - @as(usize, @trunc(py + yy)) };
    tables.start_col_idx = window[0];
    tables.start_row_idx = window[1];
    if (!trigger) {
        tu = @trunc(px + xx / 2);
        tv = shape[0] - @as(usize, @trunc(py + yy / 2));
    }
}
