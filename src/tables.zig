const std = @import("std");
const dvui = @import("dvui");
const Size = dvui.Size;
const Rect = dvui.Rect;
const Options = dvui.Options;
const GridWidget = dvui.GridWidget;
const TextLayoutWidget = dvui.TextLayoutWidget;
const grid_panel_size: Size = .{ .w = 250 };
const Channel = @import("python.zig").Channel;
const frame = @import("frame.zig");
const elts = @import("elts.zig");
const dark = @import("theme.zig");

var scale_f: f32 = 1;
pub var start_col_idx: usize = 0;
pub var start_row_idx: usize = 0;
pub var visible_rows: usize = 0;
pub var visible_cols: usize = 0;
pub var p: dvui.Point.Physical = .{ .x = 0, .y = 0 };

const Inputs = union(enum) {
    df: struct { head: [][]const u8, body: [][]const u8, shape: [2]usize },
    array: struct { data: []f32, shape: [2]usize },
    // table: struct { title: [][]const u8, body: []f32 },
    table: struct { title: [][]u8, body: []std.ArrayList(f32), shape: [2]usize },
};

pub fn table(inp: Inputs) void {
    const local = struct {
        var borders: Rect = .all(1);
        var margin: f32 = 0;
        var padding: f32 = 0;
        var col_widths: [20]f32 = @splat(100);
    };

    var outer_hbox = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .both, .role = .tab_panel });
    defer outer_hbox.deinit();

    var scale = dvui.scale(@src(), .{ .scale = &scale_f }, .{});
    defer scale.deinit();

    var grid = dvui.grid(
        @src(),
        .colWidths(&local.col_widths),
        .{ .resize_rows = false, .scroll_opts = .{ .vertical = .none } },
        .{ .expand = .both, .border = Rect.all(0) },
    );
    defer grid.deinit();

    dvui.columnLayoutProportional(&local.col_widths, &local.col_widths, grid.data().contentRect().w);

    const cell_opts: GridWidget.CellStyle = .{
        .cell_opts = .{
            .border = local.borders,
            .background = true,
            .margin = Rect.all(local.margin),
            .padding = Rect.all(local.padding),
        },
    };

    // const blue = dvui.Color.blue.lighten(10);
    const blue = dark.cell.lighten(-65);
    // const blue = dark.tab.lighten(-20);
    const cell_opts_higlight: GridWidget.CellStyle = .{
        .opts = .{ .color_fill = blue, .corner_radius = .all(5) },
        .cell_opts = .{
            .border = local.borders,
            .background = true,
            .margin = Rect.all(local.margin),
            .padding = Rect.all(local.padding),
            .color_fill = blue,
        },
    };

    const shape = switch (inp) {
        .array => |a| a.shape,
        .df => |a| a.shape,
        .table => |a| a.shape,
    };

    const size = grid.data().rect_scale.?.r;
    const scle = grid.data().rect_scale.?.s;
    visible_cols = @min(@as(usize, @trunc(size.w / (scle * grid.col_widths[0]))), shape[1]);
    const rows = if (grid.row_height == 0) 10 else outer_hbox.data().rect_scale.?.r.h / (scle * grid.row_height);
    // const rows = if (grid.row_height == 0) 10 else size.h / (scle * grid.row_height);
    visible_rows = @min(@as(usize, @trunc(rows)), shape[0]);
    // std.log.debug("visible rows {}", .{visible_rows});

    const evts = dvui.events();
    for (evts) |*e| {
        if (!dvui.eventMatchSimple(e, grid.data())) continue;
        switch (e.evt) {
            .mouse => |me| {
                switch (me.action) {
                    .wheel_x => |w| {
                        if (w < 0) p.x -= 5 else p.x += 5;
                        // if (w < 0) start_col_idx += 1 else start_col_idx -= 1;
                        // start_col_idx = @min(@max(start_col_idx, 0), shape[0]);
                    },
                    .wheel_y => |w| {
                        if (me.mod == .lcontrol) scale_f += 0.001 * w;
                        scale_f = @min(@max(scale_f, 0.2), 4);
                        if (w < 0) p.y += 5 else p.y -= 5;
                        // if (w < 0) start_row_idx += 1 else start_row_idx -= 1;
                        // start_row_idx = @min(@max(start_row_idx, 0), shape[0]);
                    },
                    else => {},
                }
            },
            else => {},
        }
    }
    switch (inp) {
        .array => |a| {
            if (a.data.len > 0) {
                var buf: [100]u8 = undefined;
                for (0..visible_cols) |i| {
                    dvui.gridHeading(@src(), grid, i + 1, std.fmt.bufPrint(&buf, "{d}", .{i + start_col_idx}) catch unreachable, .fixed, cell_opts_higlight);
                }
                // this bounds check appears to cause major performance issues
                // for (start_row_idx..@max(start_row_idx + visible_rows, shape[0])) |row| {
                for (start_row_idx..start_row_idx + visible_rows) |row| {
                    var c = grid.bodyCell(@src(), .colRow(0, row - start_row_idx), cell_opts.cellOptions(.colRow(0, row)).override(.{ .color_fill = blue }));
                    defer c.deinit();
                    dvui.label(@src(), "{}", .{row}, .{ .gravity_x = 0.5 });
                }
                for (start_row_idx..start_row_idx + visible_rows) |row| {
                    for (start_col_idx..start_col_idx + visible_cols) |col| {
                        const idx = shape[1] * row + col;
                        if (idx < a.data.len) {
                            const d = a.data[idx];
                            var cell = grid.bodyCell(@src(), .colRow(col + 1 - start_col_idx, row - start_row_idx), cell_opts.cellOptions(.colRow(col, row)));
                            defer cell.deinit();
                            dvui.label(@src(), "{d:.4}", .{d}, .{ .gravity_x = 0.5, .expand = .horizontal });
                        }
                    }
                }
            }
        },
        .df => |a| {
            if (a.body.len > 0) {
                // std.log.debug("numbers {} {} {}", .{start_col_idx , visible_cols, shape[1]});
                if (start_col_idx >= shape[1]) start_col_idx = 0;
                if (start_row_idx >= shape[0]) start_row_idx = 0;
                for (start_col_idx..start_col_idx + visible_cols) |i| {
                    dvui.gridHeading(@src(), grid, i + 1 - start_col_idx, a.head[i], .fixed, cell_opts_higlight);
                }

                for (start_row_idx..start_row_idx + visible_rows) |row| {
                    var c = grid.bodyCell(@src(), .colRow(0, row - start_row_idx), cell_opts.cellOptions(
                        .colRow(0, row),
                    ).override(.{ .color_fill = blue }));
                    defer c.deinit();
                    dvui.label(@src(), "{}", .{row}, .{ .gravity_x = 0.5 });
                }

                for (start_row_idx..start_row_idx + visible_rows) |row| {
                    for (start_col_idx..start_col_idx + visible_cols) |col| {
                        const idx = shape[1] * row + col;
                        if (idx < a.body.len) {
                            const d = a.body[idx];
                            var cell = grid.bodyCell(@src(), .colRow(col + 1 - start_col_idx, row - start_row_idx), cell_opts.cellOptions(.colRow(col, row)));
                            defer cell.deinit();
                            dvui.label(@src(), "{s}", .{d}, .{ .gravity_x = 0.5, .expand = .horizontal });
                        }
                    }
                }
            }
        },
        .table => |a| {
            if (a.body.len > 0) {
                // std.log.debug("numbers {} {} {}", .{start_col_idx , visible_cols, shape[1]});
                if (start_col_idx >= shape[1]) start_col_idx = 0;
                if (start_row_idx >= shape[0]) start_row_idx = 0;
                for (start_col_idx..start_col_idx + visible_cols) |i| dvui.gridHeading(@src(), grid, i + 1 - start_col_idx, a.title[i], .fixed, cell_opts_higlight);
                var drawn = false;
                for (start_row_idx..start_row_idx + visible_rows) |row| {
                    var c = grid.bodyCell(@src(), .colRow(0, row - start_row_idx), cell_opts.cellOptions(.colRow(0, row)).override(.{ .color_fill = blue }));
                    defer c.deinit();
                    dvui.label(@src(), "{}", .{row}, .{ .gravity_x = 0.5 });
                }

                // std.log.debug("start col idx {d} vc {d} shape {any}", .{ start_col_idx, visible_cols, shape });
                for (start_col_idx..start_col_idx + visible_cols) |col| {
                    if (col >= a.body.len) break;
                    const dat = a.body[col].items;
                    for (start_row_idx..start_row_idx + visible_rows) |row| {
                        if (col < shape[1] and row < shape[0]) {
                            drawn = true;
                            const d = dat[row];
                            var cell = grid.bodyCell(@src(), .colRow(col + 1 - start_col_idx, row - start_row_idx), cell_opts.cellOptions(.colRow(col, row)));
                            defer cell.deinit();
                            dvui.label(@src(), "{d:.4}", .{d}, .{ .gravity_x = 0.5, .expand = .horizontal });
                        }
                    }
                }

                //     for (start_row_idx..start_row_idx + visible_rows) |row| {
                //         for (start_col_idx..start_col_idx + visible_cols) |col| {
                //             const idx = shape[1] * row + col;
                //             if (idx < a.body.len) {
                //                 drawn = true;
                //                 const d = a.body[idx];
                //                 var cell = grid.bodyCell(@src(), .colRow(col + 1 - start_col_idx, row - start_row_idx), cell_opts.cellOptions(.colRow(col, row)));
                //                 defer cell.deinit();
                //                 dvui.label(@src(), "{d:.4}", .{d}, .{ .gravity_x = 0.5, .expand = .horizontal });
                //             }
                //         }
                //         if (drawn) {
                //             var c = grid.bodyCell(@src(), .colRow(0, row - start_row_idx), cell_opts.cellOptions(.colRow(0, row)).override(.{ .color_fill = dvui.Color.red.lighten(10) }));
                //             defer c.deinit();
                //             dvui.label(@src(), "{}", .{row}, .{ .gravity_x = 0.5 });
                //             drawn = false;
                //         }
                //     }
            }
        },
    }
}

const gridline_color = dvui.Color.fromHSLuv(0, 0, 50, 90);

// pub fn simple_plot(columns: []std.ArrayList(f32), col: usize) void {
pub fn simple_plot(column: []f32) void {
    if (column.len == 0) return;
    const mn: f64 = 0;
    const max: f64 = @floatFromInt(column.len);
    const mn2 = @as(f64, std.mem.min(f32, column));
    const max2 = @as(f64, std.mem.max(f32, column));

    var outer_hbox = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .both, .role = .tab_panel });
    defer outer_hbox.deinit();

    var xaxis: dvui.PlotWidget.Axis = .{
        .name = "X",
        .min = mn,
        .max = max,
        .ticks = .{
            .side = .left_or_top,
            .subticks = true,
        },
        .gridline_color = gridline_color,
    };

    var yaxis: dvui.PlotWidget.Axis = .{
        .name = "Y",
        .min = mn2,
        .max = max2,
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
        s1.stroke(1, dvui.themeGet().focus);
    }
}

// pub fn selector(c: Channel, cur: *usize) void {
pub fn selector(meta: [][]u8, cur: *usize) void {
    const CellStyle = dvui.GridWidget.CellStyle;
    const local = struct {
        var initialized: bool = false;
        var selection_mode: enum { multi_select, single_select } = .multi_select;
        var row_select: bool = true;
        var filename_filter: []u8 = "";
        var multi_select: dvui.selection.MultiSelectMouse = .{};
        var kb_select: dvui.selection.SelectAllKeyboard = .{};
        var single_select: dvui.selection.SingleSelect = .{};
        var filtering: bool = false;
        var filtering_changed = false;
        var select_all_state: dvui.selection.SelectAllState = .select_none;
        var selection_info: dvui.selection.SelectionInfo = .{};
        var selections: std.StaticBitSet(512) = .initEmpty();
        var highlight_style: CellStyle.HoveredRow = .{ .cell_opts = .{ .color_fill_hover = .gray, .background = true } };

        pub fn isFiltered(entry: []u8) bool {
            if (filename_filter.len > 0) {
                return std.mem.indexOf(u8, entry, filename_filter) == null;
            }
            return false;
        }
    };
    var outer_vbox = dvui.box(@src(), .{}, .{ .expand = .horizontal });
    defer outer_vbox.deinit();
    {
        var top_controls = dvui.box(@src(), .{ .dir = .horizontal }, .{ .gravity_y = 0 });
        defer top_controls.deinit();
        // dvui.labelNoFmt(@src(), "Filter (contains): ", .{}, .{ .margin = dvui.TextEntryWidget.defaults.margin });
        var text = dvui.textEntry(@src(), .{}, .{ .expand = .horizontal });
        if (text.text_changed) {
            local.filename_filter = text.getText();
            local.filtering_changed = true;
        } else {
            local.filtering_changed = false;
        }
        frame.id = text.data().id;
        defer text.deinit();
    }
    local.selection_mode = .single_select;
    {
        // This is sort of subtle. We need to reset the kb select before the grid is created, so that grid focus is included in select all
        local.kb_select.reset();

        var cw: [2]f32 = @splat(0);
        var grid = dvui.grid(
            @src(),
            .{ .col_widths = &cw },
            // .numCols(2),
            .{ .scroll_opts = .{ .horizontal_bar = .auto, .vertical = .auto } },
            .{ .expand = .horizontal, .background = true },
        );
        defer grid.deinit();
        if (!local.initialized) {
            dvui.focusWidget(grid.data().id, null, null);
            local.initialized = true;
        }

        dvui.columnLayoutProportional(&.{ -0.1, -0.9 }, &cw, grid.data().contentRect().w);
        // Find out if any row was clicked on.
        const sel = blk: {
            if (!local.row_select) break :blk null;
            for (dvui.events()) |*e| {
                if (!dvui.eventMatchSimple(e, grid.data())) continue;
                if (e.evt != .mouse) continue;
                const me = e.evt.mouse;
                if (me.action == .press) dvui.dragStart(me.p, .{});
                if (dvui.dragging(me.p, null)) |_| {
                    if (grid.pointToCell(me.p)) |cell| {
                        if (cell.row_num < meta.len) {
                            // cur.* = cell.row_num;
                            elts.reload = true;
                            break :blk cell.row_num;
                        }
                    }
                }
                if (me.action == .release) dvui.dragEnd();
            }
            break :blk null;
        };

        local.selection_info.reset();

        // Note: The extra check here is because I've chosen to unselect anything that was filtered.
        // If we were just doing selection it just needs multi_select.selectionChanged();
        // OR user might prefer to check if everything in the current filter is selected and
        // set the select_all state based on that. So this gives quite a bit more flexibility
        // than previous.
        // if (local.filtering_changed or local.multi_select.selectionChanged()) {
        //     local.select_all_state = .select_none;
        // }
        dvui.gridHeading(@src(), grid, 0, "id", .fixed, .{});
        dvui.gridHeading(@src(), grid, 1, "Title", .fixed, .{});

        if (local.filtering_changed) local.select_all_state = .select_none;
        if (local.row_select) local.highlight_style.processEvents(grid);

        {
            var row_num: usize = 0;
            var entry_num: usize = 0;
            local.filtering = false;
            // for (buf.items) |entry| {
            // for (c.png.items) |i| {
            // const entry = i.meta;
            for (meta) |entry| {
                defer row_num += 1;
                if (local.isFiltered(entry)) {
                    local.filtering = true;
                    // local.selections.unset(row_num);
                    continue;
                }
                // std.log.debug("entry {d} sel {d} row {d}", .{ entry_num, sel, row_num });
                if (sel != null and sel == entry_num) cur.* = row_num;
                defer entry_num += 1;
                var cell_num: dvui.GridWidget.Cell = .colRow(0, entry_num);
                {
                    defer cell_num.col_num += 1;
                    var cell = grid.bodyCell(@src(), cell_num, local.highlight_style.cellOptions(cell_num));
                    defer cell.deinit();
                    // var is_set = if (row_num < local.selections.capacity()) local.selections.isSet(row_num) else false;
                    // _ = dvui.checkboxEx(@src(), &is_set, null, .{ .selection_id = row_num, .selection_info = &local.selection_info }, .{ .gravity_x = 0.5 });
                    var bf: [128]u8 = undefined;
                    dvui.labelNoFmt(@src(), std.fmt.bufPrint(&bf, "{d}", .{row_num}) catch "no", .{}, .{});
                    // // If this is the row that the user clicked on, add a selection event for it.
                    // if (row_num == row_clicked) {
                    //     local.selection_info.add(row_num, !is_set, cell.data());
                    // }
                }
                {
                    defer cell_num.col_num += 1;
                    var cell = grid.bodyCell(@src(), cell_num, local.highlight_style.cellOptions(cell_num));
                    defer cell.deinit();
                    dvui.labelNoFmt(@src(), entry, .{}, .{});
                }
            }
        }

        // local.single_select.processEvents(&local.selection_info, grid.data());
        // if (local.single_select.selectionChanged()) {
        //     if (local.single_select.id_to_unselect) |unselect_row| {
        //         local.selections.unset(unselect_row);
        //     }
        //     if (local.single_select.id_to_select) |select_row| {
        //         local.selections.set(select_row);
        //     }
        // }
    }
}

pub fn select_grid_repo(buf: *std.ArrayList([]u8)) void {
    const CellStyle = dvui.GridWidget.CellStyle;
    const local = struct {
        var initialized: bool = false;
        var selection_mode: enum { multi_select, single_select } = .multi_select;
        var row_select: bool = true;
        var filename_filter: []u8 = "";
        var multi_select: dvui.selection.MultiSelectMouse = .{};
        var kb_select: dvui.selection.SelectAllKeyboard = .{};
        var single_select: dvui.selection.SingleSelect = .{};
        var filtering: bool = false;
        var filtering_changed = false;
        var select_all_state: dvui.selection.SelectAllState = .select_none;
        var selection_info: dvui.selection.SelectionInfo = .{};
        var selections: std.StaticBitSet(512) = .initEmpty();
        var highlight_style: CellStyle.HoveredRow = .{ .cell_opts = .{ .color_fill_hover = .gray, .background = true } };

        pub fn isFiltered(entry: []u8) bool {
            if (filename_filter.len > 0) {
                return std.mem.indexOf(u8, entry, filename_filter) == null;
            }
            return false;
        }

        // pub fn selectAll(state: dvui.selection.SelectAllState) void {
        //     switch (state) {
        //         .select_all => {
        //             selections = .initFull();
        //             // for (0..selections.capacity()) |i| {
        //             // if (isFiltered(&directory_examples[i])) {
        //             //     selections.unset(i);
        //             // }
        //             // }
        //         },
        //         .select_none => selections = .initEmpty(),
        //     }
        // }
    };
    var outer_vbox = dvui.box(@src(), .{}, .{ .expand = .both });
    defer outer_vbox.deinit();
    {
        var top_controls = dvui.box(@src(), .{ .dir = .horizontal }, .{ .gravity_y = 0 });
        defer top_controls.deinit();
        dvui.labelNoFmt(@src(), "Filter (contains): ", .{}, .{ .margin = dvui.TextEntryWidget.defaults.margin });
        var text = dvui.textEntry(@src(), .{}, .{ .expand = .horizontal });
        if (text.text_changed) {
            local.filename_filter = text.getText();
            local.filtering_changed = true;
        } else {
            local.filtering_changed = false;
        }
        defer text.deinit();
    }
    // {
    //     var vbox = dvui.box(@src(), .{}, .{ .gravity_y = 1.0 });
    //     defer vbox.deinit();
    //     if (dvui.expander(@src(), "Options", .{ .default_expanded = false }, .{ .expand = .horizontal })) {
    //         var hbox = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .horizontal });
    //         defer hbox.deinit();
    //         var selected = local.selection_mode == .multi_select;
    //         if (dvui.checkbox(@src(), &selected, "Multi-Select", .{ .margin = dvui.Rect.all(6) })) {
    //             local.selection_mode = if (selected) .multi_select else .single_select;
    //             local.selection_mode = .single_select;
    //             if (local.selection_mode == .single_select) {
    //                 local.selectAll(.select_none);
    //             }
    //         }
    //         // _ = dvui.checkbox(@src(), &local.row_select, "Row Select", .{ .margin = dvui.Rect.all(6) });
    //     }
    // }
    local.selection_mode = .single_select;
    // local.selectAll(.select_none);
    {
        // This is sort of subtle. We need to reset the kb select before the grid is created, so that grid focus is included in select all
        local.kb_select.reset();

        var grid = dvui.grid(@src(), .numCols(2), .{ .scroll_opts = .{ .horizontal_bar = .auto } }, .{ .expand = .both, .background = true });
        defer grid.deinit();
        if (!local.initialized) {
            dvui.focusWidget(grid.data().id, null, null);
            local.initialized = true;
        }

        // Find out if any row was clicked on.
        const row_clicked: ?usize = blk: {
            if (!local.row_select) break :blk null;
            for (dvui.events()) |*e| {
                if (!dvui.eventMatchSimple(e, grid.data())) continue;
                if (e.evt != .mouse) continue;
                const me = e.evt.mouse;
                if (me.action != .press) continue;
                if (grid.pointToCell(me.p)) |cell| {
                    if (cell.col_num > 0) break :blk cell.row_num;
                }
            }
            break :blk null;
        };

        local.selection_info.reset();

        // Note: The extra check here is because I've chosen to unselect anything that was filtered.
        // If we were just doing selection it just needs multi_select.selectionChanged();
        // OR user might prefer to check if everything in the current filter is selected and
        // set the select_all state based on that. So this gives quite a bit more flexibility
        // than previous.
        if (local.filtering_changed or local.multi_select.selectionChanged()) {
            local.select_all_state = .select_none;
        }
        if (local.selection_mode == .multi_select) {
            if (dvui.gridHeadingCheckbox(@src(), grid, 0, &local.select_all_state, .{})) {
                local.selectAll(local.select_all_state);
            }
        }
        dvui.gridHeading(@src(), grid, 1, "Title", .fixed, .{});
        // dvui.gridHeading(@src(), grid, 2, "Kind", .fixed, .{});
        // dvui.gridHeading(@src(), grid, 3, "Size", .fixed, .{});
        // dvui.gridHeading(@src(), grid, 4, "Mode", .fixed, .{});
        // dvui.gridHeading(@src(), grid, 5, "MTime", .fixed, .{});

        if (local.row_select)
            local.highlight_style.processEvents(grid);

        {
            // var itr: DirEntry.Iterator = .init(&directory_examples);
            // var itr = std.mem.splitScalar(u8, buf, ',');
            var dir_num: usize = 0;
            var row_num: usize = 0;
            local.filtering = false;
            // while (itr.next()) |entry| : (dir_num += 1) {
            for (buf.items) |entry| {
                if (local.isFiltered(entry)) {
                    local.filtering = true;
                    local.selections.unset(dir_num);
                    continue;
                }
                defer row_num += 1;
                defer dir_num += 1;
                var cell_num: dvui.GridWidget.Cell = .colRow(0, row_num);
                {
                    defer cell_num.col_num += 1;
                    var cell = grid.bodyCell(@src(), cell_num, local.highlight_style.cellOptions(cell_num));
                    defer cell.deinit();
                    var is_set = if (dir_num < local.selections.capacity()) local.selections.isSet(dir_num) else false;
                    _ = dvui.checkboxEx(@src(), &is_set, null, .{ .selection_id = dir_num, .selection_info = &local.selection_info }, .{ .gravity_x = 0.5 });
                    // If this is the row that the user clicked on, add a selection event for it.
                    if (row_num == row_clicked) {
                        local.selection_info.add(dir_num, !is_set, cell.data());
                    }
                }
                {
                    defer cell_num.col_num += 1;
                    var cell = grid.bodyCell(@src(), cell_num, local.highlight_style.cellOptions(cell_num));
                    defer cell.deinit();
                    dvui.labelNoFmt(@src(), entry, .{}, .{});
                }
                // {
                //     defer cell_num.col_num += 1;
                //     var cell = grid.bodyCell(@src(), cell_num, local.highlight_style.cellOptions(cell_num));
                //     defer cell.deinit();
                //     dvui.labelNoFmt(@src(), @tagName(entry.kind), .{}, .{});
                // }
                // if (entry.kind == .file) {
                //     {
                //         defer cell_num.col_num += 1;
                //         var cell = grid.bodyCell(@src(), cell_num, local.highlight_style.cellOptions(cell_num));
                //         defer cell.deinit();
                //         dvui.label(@src(), "{d}", .{entry.size}, .{ .gravity_x = 1.0 });
                //     }
                //     {
                //         defer cell_num.col_num += 1;
                //         var cell = grid.bodyCell(@src(), cell_num, local.highlight_style.cellOptions(cell_num));
                //         defer cell.deinit();
                //         dvui.label(@src(), "{o}", .{entry.mode}, .{});
                //     }
                //     {
                //         defer cell_num.col_num += 1;
                //         var cell = grid.bodyCell(@src(), cell_num, local.highlight_style.cellOptions(cell_num));
                //         defer cell.deinit();
                //         dvui.label(@src(), "{[year]:0>4}-{[month]:0>2}-{[day]:0>2} {[hour]:0>2}:{[minute]:0>2}:{[second]:0>2}", local.fromNsTimestamp(entry.mtime), .{});
                //     }
                // } else {
                //     const end_col = cell_num.col_num + 3;
                //     while (cell_num.col_num != end_col) : (cell_num.col_num += 1) {
                //         var cell = grid.bodyCell(@src(), cell_num, local.highlight_style.cellOptions(cell_num));
                //         defer cell.deinit();
                //     }
                // }
            }
        }

        // if (local.selection_mode == .multi_select) {
        //     local.kb_select.processEvents(&local.select_all_state, grid.data());
        //     if (local.kb_select.selectionChanged()) {
        //         local.selectAll(local.select_all_state);
        //     }

        //     local.multi_select.processEvents(&local.selection_info, grid.data());
        //     if (local.multi_select.selectionChanged()) {
        //         for (local.multi_select.selectionIdStart()..local.multi_select.selectionIdEnd() + 1) |row_num| {
        //             local.selections.setValue(row_num, local.multi_select.should_select);
        //         }
        //     }
        // } else {
        local.single_select.processEvents(&local.selection_info, grid.data());
        if (local.single_select.selectionChanged()) {
            if (local.single_select.id_to_unselect) |unselect_row| {
                local.selections.unset(unselect_row);
            }
            if (local.single_select.id_to_select) |select_row| {
                local.selections.set(select_row);
            }
        }
        // }
    }
}
