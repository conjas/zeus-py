const std = @import("std");
const dvui = @import("dvui");
const tables = @import("tables.zig");
const frame = @import("frame.zig");
const dark = @import("theme.zig");

const gridline_color = dvui.Color.fromHSLuv(0, 0, 50, 90);

var maxy: f64 = undefined;
var maxx: f64 = undefined;

fn formatYTick(gpa: std.mem.Allocator, tick: f64) std.mem.Allocator.Error![]const u8 {
    const factor: f64 = maxy; // choose your value
    return std.fmt.allocPrint(gpa, "{d:.0}", .{factor - tick});
}

fn adjust(shape: [2]usize, q: dvui.Point.Physical, plt: *dvui.PlotWidget) void {
    const x: f64 = @floatFromInt(tables.visible_cols);
    const y: f64 = @floatFromInt(tables.visible_rows);
    const delta_x = x / 2 / maxx;
    const frac_x = std.math.clamp((q.x - plt.data_rs.r.x) / plt.data_rs.r.w, delta_x, 1 - delta_x);
    const px = frac_x * maxx - x / 2;
    const delta_y = y / 2 / maxy;
    const frac_y = std.math.clamp(1 - (q.y - plt.data_rs.r.y) / plt.data_rs.r.h, delta_y, 1 - delta_y);
    const py = frac_y * maxy - y / 2;
    tables.start_col_idx = @trunc(px);
    tables.start_row_idx = shape[0] - @as(usize, @trunc(py + y));
}

var cursor_i: usize = 0;
var cursor_j: usize = 0;
pub var trigger = false;
pub fn selector(shape: [2]usize) void {
    var fired = false;
    dvui.labelNoFmt(@src(), "Array indices", .{}, .{ .gravity_x = 0.5 });
    {
        const hbox = dvui.box(@src(), .{ .dir = .horizontal }, .{ .gravity_x = 0.5 });
        defer hbox.deinit();

        dvui.labelNoFmt(@src(), "i", .{}, .{ .gravity_y = 0.5 });
        const text_i = dvui.textEntryNumber(@src(), usize, .{ .value = &cursor_j }, .{});
        _ = dvui.spacer(@src(), .{ .min_size_content = .{ .w = 15 } });
        dvui.labelNoFmt(@src(), "j", .{}, .{ .gravity_y = 0.5 });
        const text_j = dvui.textEntryNumber(@src(), usize, .{ .value = &cursor_i }, .{});

        if (text_j.changed or text_i.changed and text_j.value == .Valid and text_i.value == .Valid) trigger = true;
        fired = text_j.enter_pressed or text_i.enter_pressed;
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
        const q = plt.dataToScreen(.{ .x = @floatFromInt(cursor_i), .y = maxy - @as(f64, @floatFromInt(cursor_j)) });
        adjust(shape, q, plt);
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
                    trigger = false;
                    adjust(shape, me.p, plt);
                }
            },
            else => {},
        }
    }
    const x: f64 = @floatFromInt(tables.visible_cols);
    const y: f64 = @floatFromInt(tables.visible_rows);
    const px: f64 = @as(f64, @floatFromInt(tables.start_col_idx));
    const py: f64 = maxy - @as(f64, @floatFromInt(tables.start_row_idx));
    dvui.Path.stroke(.{ .points = &.{
        plt.dataToScreen(.{ .x = px, .y = py }),
        plt.dataToScreen(.{ .x = px + x, .y = py }),
        plt.dataToScreen(.{ .x = px + x, .y = py - y }),
        plt.dataToScreen(.{ .x = px, .y = py - y }),
        plt.dataToScreen(.{ .x = px, .y = py }),
    } }, .{ .thickness = 1, .color = dark.dot });
    dvui.Point.stroke(
        plt.dataToScreen(.{ .x = px + x / 2, .y = py - y / 2 }),
        .{ .thickness = 5, .color = dark.dot },
    );
    if (!trigger) {
        cursor_i = @trunc(px + x / 2);
        cursor_j = shape[0] - @as(usize, @trunc(py - y / 2));
    }
}

pub fn simplePlot(column: []f32) void {
    if (column.len == 0) return;
    const min_x: f64 = 0;
    const max_x: f64 = @floatFromInt(column.len);
    const min_y = @as(f64, std.mem.min(f32, column));
    const max_y = @as(f64, std.mem.max(f32, column));

    var outer_hbox = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .both, .role = .tab_panel });
    defer outer_hbox.deinit();

    var xaxis: dvui.PlotWidget.Axis = .{
        .name = "X",
        .min = min_x,
        .max = max_x,
        .ticks = .{
            .side = .left_or_top,
            .subticks = true,
        },
        .gridline_color = gridline_color,
    };

    var yaxis: dvui.PlotWidget.Axis = .{
        .name = "Y",
        .min = min_y,
        .max = max_y,
        .ticks = .{
            .side = .both,
        },
        .gridline_color = gridline_color,
    };
    const plot = dvui.plot(@src(), .{
        .title = "Plot",
        .x_axis = &xaxis,
        .y_axis = &yaxis,
        .border_thick = 1.0,
        .mouse_hover = true,
    }, .{ .expand = .both });
    defer plot.deinit();

    var s1 = plot.line();
    defer s1.deinit();

    if (column.len > 0) {
        for (0..column.len) |i| {
            s1.point(@floatFromInt(i), @as(f64, column[i]));
        }
        s1.stroke(2, dvui.themeGet().focus);
    }
}
