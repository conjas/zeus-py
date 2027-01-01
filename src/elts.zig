const dvui = @import("dvui");
const std = @import("std");
const tables = @import("tables.zig");
const scroller = @import("scrollim.zig");
const Python = @import("python.zig").Python;
const plots = @import("plots.zig");
const theme = @import("theme.zig");
const dark = theme.dark;

const C = @cImport({
    @cInclude("view.h");
    @cInclude("load_buffer.h");
});

/// handle for draggable separator
const DragHandle = struct {
    val: f32,
    dragging: bool = false,
    hovered: bool = false,
};

/// decrease the channel index
pub fn dec() void {
    if (channel_idx > 0) channel_idx = channel_idx - 1;
    reload = true;
}

/// increment the channel index
pub fn inc() void {
    if (channel_idx < max_idx - 1) channel_idx += 1;
    reload = true;
}

// global scale
pub var scale: f32 = 1;

// index of the currently selected element
pub var channel_idx: usize = 0;
// max id value for the current channel
pub var max_idx: usize = 0;
pub var tab_counter: usize = 0;
pub var tab_lock = false;
pub fn tabBar(py: *Python) void {
    var tbox = dvui.box(@src(), .{}, .{
        .border = .all(0),
        .expand = .both,
        .padding = .{ .x = 20 * @min(scale, 1), .w = 20 * @min(scale, 1) },
        .style = .window,
    });
    defer tbox.deinit();
    {
        var tabs = dvui.tabs(@src(), .{ .dir = .horizontal }, .{
            .expand = .horizontal,
            .corner_radius = .all(0),
            .border = .all(0),
        });
        defer tabs.deinit();
        for (0.., py.channels.items) |i, c| {
            const channel_length = c.len();
            if (channel_length > 0) {
                if (tabs.addTabLabel(tab_counter == i, switch (c) {
                    .txt => "Stdout",
                    .matrix => "Array",
                    .png => "Plots",
                    .compound => "Video",
                    .mesh => "Mesh",
                    .df => "DataFrame",
                    .table => "Table",
                }, .{
                    .color_fill = if (i == tab_counter) theme.accent.lighten(-40) else dvui.Color.gray.lighten(-30),
                    .color_text = if (i == tab_counter) theme.err else dvui.Color.white,
                    .font = dvui.themeGet().font_body.larger(2 * scale),
                    .expand = .horizontal,
                })) {
                    tables.start_row_idx = 0;
                    tables.start_row_idx = 0;
                    scroll_lock = true;
                    tab_counter = i;
                    channel_idx = channel_length - 1;
                    max_idx = channel_length;
                }
            }
        }
    }
}

/// flag whether the stdout pane is shown
pub var stdout_flag: bool = true;
/// flag whether the selector widget is shown
pub var selector_flag = false;
/// position handles
var offset_stdout: DragHandle = .{ .val = 0 };
var offset_plot_view: DragHandle = .{ .val = 0 };
var col_idx: usize = 0;

/// stdout widget
pub fn stdout(py: *Python, size: dvui.Rect.Natural, evts: []dvui.Event) void {
    var h: f32 = 0;
    var w: f32 = 0;
    if (direction == .vertical) {
        h = size.h;
        w = if (tab_counter == 0) size.w else size.w * 0.3 + offset_stdout.val;
    } else {
        h = if (tab_counter == 0) size.h - 50 else size.h * 0.3 + offset_stdout.val;
        w = size.w;
    }
    if (tab_counter == 0) offset_plot_view.val = size.w else {
        if (offset_plot_view.val == size.w) offset_plot_view.val = size.w * 0.5;
    }
    // std.debug.print("{d},{d},{d}\n", .{ size.w, size.h, h });

    if (stdout_flag) {
        var bbox = dvui.box(
            @src(),
            .{ .dir = .horizontal },
            .{
                .style = .control,
                .min_size_content = .{ .w = w, .h = h },
                .max_size_content = .{ .w = w, .h = h },
                .padding = .all(0),
            },
        );
        defer bbox.deinit();

        for (evts) |*e| {
            if (!dvui.eventMatchSimple(e, bbox.data())) {
                continue;
            }
            switch (e.evt) {
                .mouse => |me| {
                    if (me.mod == .lcontrol) {
                        e.handle(@src(), bbox.data());
                        switch (me.action) {
                            .wheel_y => |we| {
                                if (we > 0) {
                                    // font_size += 2;
                                    if (scale < 3) scale *= @exp(@log(1.001) * we);
                                } else if (we < 0) {
                                    // font_size -= 2;
                                    if (scale > 0.05) scale *= @exp(@log(1.001) * we);
                                }
                            },
                            else => {},
                        }
                    }
                },
                else => {},
            }
        }

        if (tab_counter < py.channels.items.len) {
            switch (py.channels.items[tab_counter]) {
                .table => |t| {
                    {
                        var box = dvui.box(
                            @src(),
                            .{ .dir = .horizontal },
                            .{
                                .min_size_content = .{ .w = offset_plot_view.val, .h = h },
                                .max_size_content = .{ .w = offset_plot_view.val, .h = h },
                            },
                        );
                        defer box.deinit();
                        textStream(py, 0) catch {};
                    }
                    dragSep(&offset_plot_view, .horizontal);
                    var dbox = styleBox();
                    defer dbox.deinit();
                    plots.simplePlot(t.data[col_idx].items);
                },
                else => {
                    textStream(py, 0) catch {};
                },
            }
        }
    }

    if (tab_counter > 0) dragSep(&offset_stdout, direction.invert());
}

/// Draggable separator
fn dragSep(handle: *DragHandle, dir: dvui.enums.Direction) void {
    const ex: dvui.Options.Expand = switch (dir) {
        .horizontal => .vertical,
        .vertical => .horizontal,
    };
    {
        const padding: f32 = 7;
        const padding_unhovered: f32 = 50;
        const margin_rect: dvui.Rect = switch (dir) {
            .vertical => .{ .x = padding_unhovered, .w = padding_unhovered, .y = padding, .h = padding },
            else => .{ .y = padding_unhovered, .h = padding_unhovered, .x = padding, .w = padding },
        };
        const color = if (handle.hovered or handle.dragging) theme.tab.lighten(-30) else null;
        var dbox = dvui.box(@src(), .{ .dir = dir }, .{
            .background = true,
            .min_size_content = .{ .w = 12, .h = 12 },
            .corner_radius = .all(20),
            .margin = margin_rect,
            .expand = ex,
            .name = "hold,er",
            .color_fill = color,
            .gravity_x = if (dir == .vertical) 0.5 else 0,
            .gravity_y = if (dir == .horizontal) 0.5 else 0,
        });
        defer dbox.deinit();
        if (!handle.hovered and !handle.dragging) {
            const p1 = switch (dir) {
                .vertical => dbox.data().rect_scale.?.r.bottomLeft().plus(.{ .x = 10, .y = -13 }),
                else => dbox.data().rect_scale.?.r.bottomLeft().plus(.{ .x = 13, .y = -10 }),
            };
            const p2 = switch (dir) {
                .vertical => dbox.data().rect_scale.?.r.bottomRight().plus(.{ .x = -10, .y = -13 }),
                else => dbox.data().rect_scale.?.r.topLeft().plus(.{ .x = 13, .y = 10 }),
            };

            var path: dvui.Path.Builder = .init(dvui.currentWindow().lifo());
            defer path.deinit();
            path.addPoint(p1);
            path.addPoint(p2);
            path.build().stroke(.{ .thickness = 2, .color = .gray, .after = true });
        }
        const evts = dvui.events();
        drag(dbox.data(), evts, handle, dir);
    }
}

/// drag routine for separator
fn drag(box: *dvui.WidgetData, evts: []dvui.Event, handle: *DragHandle, dir: dvui.enums.Direction) void {
    for (evts) |*e| {
        if (dvui.eventMatchSimple(e, box) and e.evt.mouse.action == .press) {
            handle.dragging = true;
            handle.hovered = true;
        } else if (dvui.eventMatchSimple(e, box) and e.evt.mouse.action == .position) {
            handle.hovered = true;
        } else handle.hovered = false;
        switch (e.evt) {
            .mouse => |me| {
                if (me.action == .release and handle.dragging) {
                    handle.dragging = false;
                    handle.hovered = false;
                } else if (me.action == .press and me.button.pointer() and me.mod == .lcontrol) {
                    e.handle(@src(), box);
                    handle.dragging = true;
                } else if (me.action == .motion and handle.dragging) {
                    e.handle(@src(), box);
                    const v = switch (dir) {
                        .horizontal => me.action.motion.x,
                        .vertical => me.action.motion.y,
                    };
                    // f.val = @max(@min(f.val + v, 1000), -1000);
                    handle.val = handle.val + v;
                } else if (me.action == .position) {
                    dvui.cursorSet(.hand);
                }
            },
            else => {},
        }
    }
}

/// drag handle for split output widgets
var widget_handle: DragHandle = .{ .val = 0 };

/// box widget primitive, used for split layout
fn splitBox(box: *dvui.BoxWidget) *dvui.BoxWidget {
    const h = if (direction == .horizontal) box.data().rect.h else widget_handle.val;
    const w = if (direction == .horizontal) widget_handle.val else box.data().rect.w;
    return dvui.box(@src(), .{}, .{
        .max_size_content = .{ .h = h, .w = w },
        .min_size_content = .{ .h = h, .w = w },
        .padding = .all(7),
        .corner_radius = .all(5),
    });
}

pub fn resetLayout(size: dvui.Rect.Natural) void {
    if (direction == .horizontal) {
        widget_handle.val = size.w * 0.5;
    } else {
        widget_handle.val = size.h * 0.5;
    }
    offset_stdout.val = 0;
}

/// box widget primitive
fn styleBox() *dvui.BoxWidget {
    return dvui.box(@src(), .{}, .{
        .expand = .both,
        .margin = .all(5),
        // .border = .all(2),
        .corner_radius = .all(5),
    });
}
fn outerBox() *dvui.BoxWidget {
    const size = dvui.windowRectScale().r;
    const h = if (direction == .vertical) size.h else size.h - offset_stdout.val;
    const w = if (direction == .vertical) size.w - offset_stdout.val else size.w;
    const m = 12 * @min(scale, 1);
    return dvui.box(@src(), .{ .dir = direction }, .{
        .max_size_content = .{ .h = h, .w = w },
        .min_size_content = .{ .h = h, .w = w },
        // .expand = .both,
        .margin = .{ .h = m, .w = m, .x = m },
        .corner_radius = .all(7),
        .padding = .all(6),
        .color_border = dark.focus,
        .border = .all(3 * @min(scale, 1)),
    });
}

/// global orientation of layout
pub var direction: dvui.enums.Direction = .horizontal;

/// TODO move into pytypes
var scrubber_location: f64 = 0;
var frame_idx: usize = 0;

/// outputs widget
pub fn pyWidget(py: *Python, evts: []dvui.Event, size: dvui.Rect.Natural) void {
    if (direction == .horizontal) {
        if (widget_handle.val == 0) widget_handle.val = size.w * 0.8;
    } else {
        if (widget_handle.val == 0) widget_handle.val = size.h * 0.8;
    }

    if (tab_counter > 0) {
        const box = outerBox();
        defer box.deinit();
        {
            py.lock() catch {};
            defer py.unlock();
            switch (py.channels.items[tab_counter]) {
                .table => |t| {
                    if (t.data[0].items.len > 0) {
                        const shape: [2]usize = .{ t.data[0].items.len, t.header.len };
                        {
                            const bbox = splitBox(box);
                            defer bbox.deinit();
                            tables.table(.{ .table = .{ .body = t.data, .title = t.header, .shape = shape } });
                        }
                        dragSep(&widget_handle, direction);
                        {
                            const bbox = styleBox();
                            defer bbox.deinit();
                            if (selector_flag) {
                                tables.selector(t.header, &col_idx);
                            } else {
                                plots.selector(shape);
                            }
                        }
                    }
                },
                .df => |dF| {
                    const df = dF.items[channel_idx];
                    {
                        const bbox = splitBox(box);
                        defer bbox.deinit();
                        tables.table(.{ .df = .{ .head = df.title, .body = df.body, .shape = df.shape } });
                    }
                    dragSep(&widget_handle, direction);
                    {
                        const bbox = styleBox();
                        defer bbox.deinit();
                        plots.selector(df.shape);
                    }
                },
                .txt => textStream(py, tab_counter) catch {},
                .png => image(py),
                .mesh => gltf(py, evts, size),
                .matrix => |channel| {
                    const a = channel.items[channel_idx];
                    const shape = [2]usize{ a.nrows, a.ncols };
                    {
                        const bbox = splitBox(box);
                        defer bbox.deinit();
                        tables.table(.{ .array = .{ .data = a.data, .shape = shape } });
                    }
                    dragSep(&widget_handle, direction);
                    {
                        const bbox = styleBox();
                        defer bbox.deinit();
                        plots.selector(shape);
                    }
                },
                .compound => |vid| if (vid.items.len > 0) {
                    const v = vid.items[channel_idx];
                    const img = v.frame(frame_idx);
                    {
                        const bbox = splitBox(box);
                        defer bbox.deinit();
                        scroller.scrollCanvas(py._io(), img);
                    }
                    dragSep(&widget_handle, direction);
                    {
                        const bbox = styleBox();
                        defer bbox.deinit();
                        var xaxis, var yaxis = v.axes();
                        const plt = dvui.plot(
                            @src(),
                            .{ .title = "Scrubber", .x_axis = &xaxis, .y_axis = &yaxis, .border_thick = 1.0 },
                            .{ .expand = .both },
                        );
                        defer plt.deinit();

                        v.curve(plt); // draw the scrubber curve
                        v.line(plt, scrubber_location); // draw the scrubber line

                        for (evts) |*e| {
                            if (!dvui.eventMatchSimple(e, plt.box.data())) continue;
                            dvui.cursorSet(.hand);
                            switch (e.evt) {
                                .mouse => |me| {
                                    if (me.action == .press) {
                                        dvui.dragStart(me.p, .{ .offset = me.p });
                                    }
                                    if (dvui.dragging(me.p, null)) |_| {
                                        const l: f64 = v.maxx;
                                        const lm: f64 = @floatFromInt(v.shape[2] - 1);
                                        const frac = @min((me.p.x - plt.data_rs.r.x) / (plt.data_rs.r.w), 1);
                                        dvui.Point.stroke(me.p, .{ .thickness = 3, .color = theme.dot });
                                        scrubber_location = frac * l;
                                        frame_idx = @trunc(frac * lm);
                                    }
                                    if (me.action == .release) dvui.dragEnd();
                                },
                                else => {},
                            }
                        }
                    }
                },
            }
        }
    }
}

fn image(py: *Python) void {
    const images = py.channels.items[tab_counter].png.slice();

    if (images.len > 0) {
        const box = dvui.box(@src(), .{ .dir = direction }, .{ .expand = .both });
        defer box.deinit();
        const bytes = images.items(.bytes)[channel_idx];
        const heads = images.items(.meta);
        const img: dvui.ImageSource = .{ .imageFile = .{ .bytes = bytes, .invalidation = .ptr } };
        if (!selector_flag) {
            scroller.scrollCanvas(py._io(), img);
            return;
        }
        {
            const bbox = splitBox(box);
            defer bbox.deinit();
            scroller.scrollCanvas(py._io(), img);
        }
        dragSep(&widget_handle, direction);
        {
            const bbox = styleBox();
            defer bbox.deinit();
            tables.selector(heads, &channel_idx);
        }
    }
}

var len: usize = 0;
// const custom_font = dvui.Font.find(.{ .family = "font", .size = 12 });
var font_size: f32 = 6;
pub var scroll_lock: bool = true;
var bf: [300]u8 = undefined;
var b: []u8 = undefined;
pub fn textStream(py: *Python, c: usize) !void {
    var scroll = dvui.scrollArea(@src(), .{}, .{
        .expand = .horizontal,
        .margin = .{ .x = 12 * @min(scale, 1), .y = 12 * @min(scale, 1), .w = 12 * @min(scale, 1) },
        .border = .all(0),
        .padding = .all(8 * @min(scale, 1)),
        .corner_radius = .all(7 * @min(scale, 1)),
        .color_border = dark.focus,
        .background = false,
    });
    defer scroll.deinit();

    var tl = dvui.textLayout(@src(), .{}, .{
        .expand = .horizontal,
        .font = .theme(.title),
    });
    defer tl.deinit();

    try py.lock();
    defer py.unlock();

    if (c < py.channels.items.len) {
        const b1, const b2 = py.channels.items[c].txt.slices();
        tl.addText(b1, .{ .font = dvui.themeGet().font_body.larger(font_size * scale), .color_text = dvui.Color.gray.lighten(20) });
        tl.addText(b2, .{ .font = dvui.themeGet().font_body.larger(font_size * scale) });
        const buf = py.time();
        if (buf.len > 0) tl.addText(buf, .{ .gravity_y = 1, .font = dvui.themeGet().font_body.larger(font_size * scale) });

        if (scroll_lock) {
            scroll.si.scrollToFraction(.vertical, 1);
            // py.refresh();
            scroll_lock = false;
        }
        // if (py.channels.items[c].txt.head != len) {
        //     len = py.channels.items[c].txt.head;
        //     scroll_lock = true;
        //     py.refresh();
        // }
    }
}

var gltf_handle: C.Info = std.mem.zeroes(C.Info);
pub var reload: bool = false;
var first_frame = true;
fn gltf(py: *Python, evts: []dvui.Event, size: dvui.Rect.Natural) void {
    _ = size;

    if (reload) {
        C.UnloadRenderTexture(gltf_handle.target);
        C.UnloadModel(gltf_handle.model);
        const data = py.channels.items[tab_counter].mesh.get(channel_idx).data;
        if (first_frame) {
            _ = C.init(@ptrCast(&gltf_handle), data.ptr, data.len);
            first_frame = false;
        } else {
            C.init_data(@ptrCast(&gltf_handle), data.ptr, data.len);
        }
        reload = false;
    }

    const box = dvui.box(@src(), .{ .dir = direction }, .{
        .expand = .both,
    });
    defer box.deinit();
    if (selector_flag) {
        const bbox = splitBox(box);
        defer bbox.deinit();
        const rs = if (selector_flag) bbox.data().contentRectScale() else box.data().contentRectScale();
        const r = rs.r.scale(1 / rs.s, dvui.Rect.Physical);

        for (evts) |*e| {
            if (dvui.eventMatchSimple(e, bbox.data())) {
                C.keys(@ptrCast(&gltf_handle));
            }
        }
        C.refresh_info(@ptrCast(&gltf_handle), @trunc(r.w), @trunc(r.h));
        _ = C.show(@ptrCast(@constCast(&gltf_handle)), @trunc(r.x), @trunc(r.y), @trunc(r.w), @trunc(r.h));
    } else {
        const rs = box.data().contentRectScale();
        const r = rs.r.scale(1 / rs.s, dvui.Rect.Physical);
        for (evts) |*e| {
            if (dvui.eventMatchSimple(e, box.data())) {
                C.keys(@ptrCast(&gltf_handle));
            }
        }
        C.refresh_info(@ptrCast(&gltf_handle), @trunc(r.w), @trunc(r.h));
        _ = C.show(@ptrCast(@constCast(&gltf_handle)), @trunc(r.x), @trunc(r.y), @trunc(r.w), @trunc(r.h));
        return;
    }
    dragSep(&widget_handle, direction);
    {
        const bbox = styleBox();
        defer bbox.deinit();
        const heads = py.channels.items[tab_counter].mesh.items(.meta);
        tables.selector(heads, &channel_idx);
    }
}
