const dvui = @import("dvui");
const std = @import("std");
const tables = @import("tables.zig");
const scroller = @import("scrollim.zig");
const Memory = @import("python.zig").Python;
const plots = @import("plots.zig");
const theme = @import("theme.zig");
const dark = theme.dark;

const C = @cImport({
    @cInclude("view.h");
    @cInclude("load_buffer.h");
});

const DragVal = struct {
    val: f32,
    dragging: bool = false,
    hovered: bool = false,
};

pub fn dec() void {
    if (pos > 0) pos = pos - 1;
    reload = true;
}

pub fn inc() void {
    if (pos < max_pos - 1) pos += 1;
    reload = true;
}

pub var pos: usize = 0;
pub var max_pos: usize = 0;
pub var tabct: usize = 0;
pub var locked = false;
pub fn tab_bar(mem: *Memory) void {
    var tbox = dvui.box(@src(), .{}, .{
        .border = .all(0),
        .expand = .both,
        .padding = .{ .x = 20, .w = 20 },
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
        for (0.., mem.channels.items) |i, c| {
            const l = c.len();
            if (l > 0) {
                if (tabs.addTabLabel(tabct == i, switch (c) {
                    .txt => "Stdout",
                    .matrix => "Array",
                    .png => "Plots",
                    .compound => "Video",
                    .mesh => "Mesh",
                    .df => "DataFrame",
                    .table => "Table",
                }, .{
                    .color_fill = if (i == tabct) theme.accent.lighten(-40) else dvui.Color.gray.lighten(-30),
                    .color_text = if (i == tabct) theme.err else dvui.Color.white,
                    .font = dvui.themeGet().font_body.larger(2).withWeight(.bold),
                    .expand = .horizontal,
                })) {
                    tables.p = .{ .x = 0, .y = 0 };
                    tables.start_row_idx = 0;
                    tables.start_row_idx = 0;
                    tabct = i;
                    pos = l - 1;
                    max_pos = l;
                }
            }
        }
    }
}

pub var table: bool = true;
var offset_y: DragVal = .{ .val = 0 };
var cmd = false;
var dv: DragVal = .{ .val = 0 };
pub var sw = false;
var col: usize = 0;
pub fn stdout(mem: *Memory, size: dvui.Rect.Natural, evts: []dvui.Event) void {
    var h: f32 = 0;
    var w: f32 = 0;
    if (direction == .vertical) {
        h = size.h;
        w = if (tabct == 0) size.w else size.w * 0.3 + offset_y.val;
    } else {
        h = if (tabct == 0) size.h - 50 else size.h * 0.3 + offset_y.val;
        w = size.w;
    }
    if (tabct == 0) dv.val = size.w else {
        if (dv.val == size.w) dv.val = size.w * 0.5;
    }
    // std.debug.print("{d},{d},{d}\n", .{ size.w, size.h, h });

    if (table) {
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
                                    font_size += 2;
                                } else if (we < 0) {
                                    font_size -= 2;
                                }
                            },
                            else => {},
                        }
                    }
                },
                else => {},
            }
        }

        if (tabct < mem.channels.items.len) {
            switch (mem.channels.items[tabct]) {
                .table => |t| {
                    {
                        var box = dvui.box(
                            @src(),
                            .{ .dir = .horizontal },
                            .{
                                .min_size_content = .{ .w = dv.val, .h = h },
                                .max_size_content = .{ .w = dv.val, .h = h },
                            },
                        );
                        defer box.deinit();
                        text_stream(mem, 0) catch {};
                    }
                    drag_sep(&dv, .horizontal);
                    var dbox = stylebox();
                    defer dbox.deinit();
                    tables.simple_plot(t.data[col].items);
                },
                else => {
                    text_stream(mem, 0) catch {};
                },
            }
        }
    }

    if (tabct > 0) drag_sep(&offset_y, direction.invert());
}

fn drag_sep(val: *DragVal, dir: dvui.enums.Direction) void {
    const ex: dvui.Options.Expand = switch (dir) {
        .horizontal => .vertical,
        .vertical => .horizontal,
    };
    {
        const pad: f32 = 7;
        const pretty: f32 = 50;
        const m: dvui.Rect = switch (dir) {
            .vertical => .{ .x = pretty, .w = pretty, .y = pad, .h = pad },
            else => .{ .y = pretty, .h = pretty, .x = pad, .w = pad },
        };
        const color = if (val.hovered or val.dragging) theme.tab.lighten(-30) else null;
        var dbox = dvui.box(@src(), .{ .dir = dir }, .{
            .background = true,
            .min_size_content = .{ .w = 12, .h = 12 },
            .corner_radius = .all(20),
            .margin = m,
            .expand = ex,
            .name = "hold,er",
            .color_fill = color,
            .gravity_x = if (dir == .vertical) 0.5 else 0,
            .gravity_y = if (dir == .horizontal) 0.5 else 0,
        });
        defer dbox.deinit();
        if (!val.hovered and !val.dragging) {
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
        drag(dbox.data(), evts, val, dir);
    }
}

fn drag(box: *dvui.WidgetData, evts: []dvui.Event, f: *DragVal, d: dvui.enums.Direction) void {
    for (evts) |*e| {
        if (dvui.eventMatchSimple(e, box) and e.evt.mouse.action == .press) {
            f.dragging = true;
            f.hovered = true;
        } else if (dvui.eventMatchSimple(e, box) and e.evt.mouse.action == .position) {
            f.hovered = true;
        } else f.hovered = false;
        switch (e.evt) {
            .mouse => |me| {
                if (me.action == .release and f.dragging) {
                    f.dragging = false;
                    f.hovered = false;
                } else if (me.action == .press and me.button.pointer() and me.mod == .lcontrol) {
                    e.handle(@src(), box);
                    f.dragging = true;
                } else if (me.action == .motion and f.dragging) {
                    e.handle(@src(), box);
                    const v = switch (d) {
                        .horizontal => me.action.motion.x,
                        .vertical => me.action.motion.y,
                    };
                    // f.val = @max(@min(f.val + v, 1000), -1000);
                    f.val = f.val + v;
                } else if (me.action == .position) {
                    dvui.cursorSet(.hand);
                }
            },
            else => {},
        }
    }
}

fn splitbox(box: *dvui.BoxWidget) *dvui.BoxWidget {
    const h = if (direction == .horizontal) box.data().rect.h else wd.val;
    const w = if (direction == .horizontal) wd.val else box.data().rect.w;
    return dvui.box(@src(), .{}, .{
        .max_size_content = .{ .h = h, .w = w },
        .min_size_content = .{ .h = h, .w = w },
        .padding = .all(7),
        .corner_radius = .all(5),
    });
}

fn stylebox() *dvui.BoxWidget {
    return dvui.box(@src(), .{}, .{
        .expand = .both,
        .margin = .all(5),
        // .border = .all(2),
        .corner_radius = .all(5),
    });
}

pub fn reset_layout(size: dvui.Rect.Natural) void {
    if (direction == .horizontal) {
        wd.val = size.w * 0.5;
    } else {
        wd.val = size.h * 0.5;
    }
    offset_y.val = 0;
}

var loc: f64 = 0;
var idx: usize = 0;
const gridline_color = dvui.Color.fromHSLuv(0, 0, 50, 90);
var wd: DragVal = .{ .val = 0 };
pub var direction: dvui.enums.Direction = .horizontal;
pub fn outputs(mem: *Memory, evts: []dvui.Event, size: dvui.Rect.Natural) void {
    if (direction == .horizontal) {
        if (wd.val == 0) wd.val = size.w * 0.8;
    } else {
        if (wd.val == 0) wd.val = size.h * 0.8;
    }

    if (tabct > 0) {
        const box = outerbox();
        defer box.deinit();
        {
            mem.lock() catch {};
            defer mem.unlock();
            switch (mem.channels.items[tabct]) {
                .table => |tt| {
                    if (tt.data[0].items.len > 0) {
                        const shape: [2]usize = .{ tt.data[0].items.len, tt.header.len };
                        {
                            const bbox = splitbox(box);
                            defer bbox.deinit();
                            tables.table(.{ .table = .{ .body = tt.data, .title = tt.header, .shape = shape } });
                        }
                        drag_sep(&wd, direction);
                        {
                            const bbox = stylebox();
                            defer bbox.deinit();
                            if (sw) {
                                tables.selector(tt.header, &col);
                            } else {
                                plots.selector(shape);
                            }
                        }
                    }
                },
                .df => |dF| {
                    const df = dF.items[pos];
                    {
                        const bbox = splitbox(box);
                        defer bbox.deinit();
                        tables.table(.{ .df = .{ .head = df.title, .body = df.body, .shape = df.shape } });
                    }
                    drag_sep(&wd, direction);
                    {
                        const bbox = stylebox();
                        defer bbox.deinit();
                        plots.selector(df.shape);
                    }
                },
                .txt => text_stream(mem, tabct) catch {},
                .png => image(mem._io(), mem),
                .mesh => gltf(mem, evts, size),
                .matrix => |channel| {
                    const a = channel.items[pos];
                    const shape = [2]usize{ a.nrows, a.ncols };
                    {
                        const bbox = splitbox(box);
                        defer bbox.deinit();
                        tables.table(.{ .array = .{ .data = a.data, .shape = shape } });
                    }
                    drag_sep(&wd, direction);
                    {
                        const bbox = stylebox();
                        defer bbox.deinit();
                        plots.selector(shape);
                    }
                },
                .compound => |vid| if (vid.items.len > 0) {
                    const v = vid.items[pos];
                    const img = v.frame(idx);
                    {
                        const bbox = splitbox(box);
                        defer bbox.deinit();
                        scroller.scrollCanvas(mem._io(), img);
                    }
                    drag_sep(&wd, direction);
                    {
                        const bbox = stylebox();
                        defer bbox.deinit();
                        var xaxis, var yaxis = v.axes();
                        const plt = dvui.plot(@src(), .{ .title = "Plot", .x_axis = &xaxis, .y_axis = &yaxis, .border_thick = 1.0 }, .{ .expand = .both });
                        defer plt.deinit();

                        v.curve(plt);
                        v.line(plt, loc);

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
                                        loc = frac * l;
                                        idx = @trunc(frac * lm);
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

fn image(io: std.Io, mem: *Memory) void {
    const images = mem.channels.items[tabct].png.slice();

    if (images.len > 0) {
        const box = dvui.box(@src(), .{ .dir = direction }, .{ .expand = .both });
        defer box.deinit();
        const bytes = images.items(.bytes)[pos];
        const heads = images.items(.meta);
        const img: dvui.ImageSource = .{ .imageFile = .{ .bytes = bytes, .invalidation = .ptr } };
        if (!sw) {
            scroller.scrollCanvas(io, img);
            return;
        }
        {
            const bbox = splitbox(box);
            defer bbox.deinit();
            scroller.scrollCanvas(io, img);
        }
        if (!sw) return;
        drag_sep(&wd, direction);
        {
            const bbox = stylebox();
            defer bbox.deinit();
            tables.selector(heads, &pos);
        }
    }
}

var len: usize = 0;
const custom_font = dvui.Font.find(.{ .family = "cfont", .size = 12 });
var font_size: f32 = 6;
pub var scroll_lock: bool = true;
var bf: [300]u8 = undefined;
var b: []u8 = undefined;
pub fn text_stream(mem: *Memory, c: usize) !void {
    var scroll = dvui.scrollArea(@src(), .{}, .{
        .expand = .horizontal,
        .margin = .{ .x = 12, .y = 12, .w = 12 },
        .border = .all(0),
        .padding = .all(8),
        .corner_radius = .all(7),
        .color_border = dark.focus,
        .background = false,
    });
    defer scroll.deinit();

    var tl = dvui.textLayout(@src(), .{}, .{
        .expand = .horizontal,
        .font = .theme(.title),
    });
    defer tl.deinit();

    try mem.lock();
    defer mem.unlock();

    if (c < mem.channels.items.len) {
        const b1, const b2 = mem.channels.items[c].txt.slices();
        tl.addText(b1, .{ .font = dvui.themeGet().font_body.larger(font_size), .color_text = dvui.Color.gray.lighten(20) });
        tl.addText(b2, .{ .font = dvui.themeGet().font_body.larger(font_size) });
        const buf = mem.time();
        if (buf.len > 0) tl.addText(buf, .{ .gravity_y = 1, .font = dvui.themeGet().font_body.larger(font_size) });

        if (scroll_lock) {
            scroll.si.scrollToFraction(.vertical, 1);
            mem.refresh();
            scroll_lock = false;
        }
        if (mem.channels.items[c].txt.head != len) {
            len = mem.channels.items[c].txt.head;
            scroll_lock = true;
            mem.refresh();
        }
    }
}

pub var info: C.Info = std.mem.zeroes(C.Info);
pub var reload: bool = false;
var first = true;
fn gltf(mem: *Memory, evts: []dvui.Event, size: dvui.Rect.Natural) void {
    _ = size;

    if (reload) {
        C.UnloadRenderTexture(info.target);
        C.UnloadModel(info.model);
        const data = mem.channels.items[tabct].mesh.get(pos).data;
        // const data = l[pos].data;
        if (first) {
            _ = C.init(@ptrCast(&info), data.ptr, data.len);
            first = false;
        } else {
            C.init_data(@ptrCast(&info), data.ptr, data.len);
        }
        reload = false;
    }

    const box = dvui.box(@src(), .{ .dir = direction }, .{
        .expand = .both,
    });
    defer box.deinit();
    {
        const bbox = splitbox(box);
        defer bbox.deinit();
        const rs = if (sw) bbox.data().contentRectScale() else box.data().contentRectScale();
        const r = rs.r.scale(1 / rs.s, dvui.Rect.Physical);

        for (evts) |*e| {
            if (dvui.eventMatchSimple(e, bbox.data())) {
                C.keys(@ptrCast(&info));
            }
        }
        C.refresh_info(@ptrCast(&info), @trunc(r.w), @trunc(r.h));
        _ = C.show(@ptrCast(@constCast(&info)), @trunc(r.x), @trunc(r.y), @trunc(r.w), @trunc(r.h));
    }
    if (!sw) return;
    drag_sep(&wd, direction);
    {
        const bbox = stylebox();
        defer bbox.deinit();
        const heads = mem.channels.items[tabct].mesh.items(.meta);
        tables.selector(heads, &pos);
    }
}

fn outerbox() *dvui.BoxWidget {
    const size = dvui.windowRectScale().r;
    const h = if (direction == .vertical) size.h else size.h - offset_y.val;
    const w = if (direction == .vertical) size.w - offset_y.val else size.w;
    return dvui.box(@src(), .{ .dir = direction }, .{
        .max_size_content = .{ .h = h, .w = w },
        .min_size_content = .{ .h = h, .w = w },
        // .expand = .both,
        .margin = .{ .h = 12, .w = 12, .x = 12 },
        .corner_radius = .all(7),
        .padding = .all(6),
        .color_border = dark.focus,
        .border = .{ .x = 3, .h = 3, .w = 3, .y = 3 },
    });
}
