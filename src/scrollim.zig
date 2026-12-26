fn save_plot(io: std.Io, image: []const u8) void {
    const filename: []const u8 = "plot.png";
    const maybe_path = dvui.dialogNativeFileSave(dvui.currentWindow().lifo(), .{ .path = filename }) catch null;
    if (maybe_path) |path| blk: {
        defer dvui.currentWindow().lifo().free(path);

        var file = std.Io.Dir.createFileAbsolute(io, path, .{}) catch |err| {
            dvui.log.debug("Failed to create file {s}, got {any}", .{ path, err });
            dvui.toast(@src(), .{ .message = "Failed to create file" });
            break :blk;
        };
        defer file.close(io);

        var buffer: [256]u8 = undefined;
        var writer = file.writer(io, &buffer);
        // writer.interface.writeAll(mem.memory.get(2).?.items[S.cur]) catch {};
        writer.interface.writeAll(image) catch {};

        // End writing to file and potentially truncate any additional preexisting data
        writer.end() catch |err| {
            dvui.logError(@src(), err, "Failed to end file write for {s}", .{path});
        };
    }
}

var shutter = false;
pub fn scrollCanvas(io: std.Io, image: dvui.ImageSource) void {
    var vbox = dvui.box(@src(), .{}, .{ .expand = .both });
    defer vbox.deinit();

    const scroll_info = dvui.dataGetPtrDefault(
        null,
        vbox.data().id,
        "scroll_info",
        ScrollInfo,
        .{ .vertical = .given, .horizontal = .given },
    );
    const origin = dvui.dataGetPtrDefault(null, vbox.data().id, "origin", Point, .{});
    const scale = dvui.dataGetPtrDefault(null, vbox.data().id, "scale", f32, 1.1);

    var scrollArea = dvui.scrollArea(
        @src(),
        .{ .scroll_info = scroll_info, .vertical_bar = .hide, .horizontal_bar = .hide },
        .{ .style = .content, .expand = .both },
    );
    var scrollContainer = &scrollArea.scroll.?;

    // can use this to convert between viewport/virtual_size and screen coords
    const scrollRectScale = scrollContainer.screenRectScale(.{});

    var scaler = dvui.scale(@src(), .{ .scale = scale }, .{ .rect = .{ .x = -origin.x, .y = -origin.y } });

    // can use this to convert between data and screen coords
    const dataRectScale = scaler.screenRectScale(.{});

    // get current mouse position
    var mousePosPhysical: dvui.Point.Physical = .{};
    var mousePosData: dvui.Point = .{};
    for (dvui.events()) |*e| {
        // using eventMatch means we will only get the mouse position if it is
        // inside scrollContainer, and not in a floating subwindow above or
        // captured by another widget
        if (!dvui.eventMatchSimple(e, scrollContainer.data())) {
            continue;
        }

        if (e.evt == .mouse and e.evt.mouse.action == .position) {
            mousePosPhysical = e.evt.mouse.p;
            mousePosData = dataRectScale.pointFromPhysical(mousePosPhysical);
        }
    }

    // keep record of bounding box
    var mbbox: ?Rect.Physical = null;

    const evts = dvui.events();

    if (shutter) {
        save_plot(io, image.imageFile.bytes);
        shutter = false;
    }

    {
        var dragBox = dvui.box(@src(), .{}, .{
            .rect = dvui.Rect{ .x = 40, .y = 0 },
            .padding = .{ .h = 5, .w = 5, .x = 5, .y = 5 },
            .background = true,
            .style = .window,
            .border = .{ .h = 1, .w = 1, .x = 1, .y = 1 },
            .corner_radius = .{ .h = 5, .w = 5, .x = 5, .y = 5 },
            .color_border = null,
            .box_shadow = .{},
        });

        _ = dvui.image(@src(), .{ .source = image }, .{ .gravity_y = 0.0 });

        const boxRect = dragBox.data().rectScale().r;
        if (mbbox) |bb| {
            mbbox = bb.unionWith(boxRect);
        } else {
            mbbox = boxRect;
        }
        defer dragBox.deinit();
    }

    var zoom: f32 = 1;
    var zoomP: Point.Physical = .{};

    // process scroll area events after boxes so the boxes get first pick (so
    // the button works)
    for (evts) |*e| {
        if (!scrollContainer.matchEvent(e))
            continue;

        switch (e.evt) {
            .mouse => |me| {
                if (me.action == .press and me.button.pointer()) {
                    e.handle(@src(), scrollContainer.data());
                    dvui.captureMouse(scrollContainer.data(), e.num);
                    dvui.dragPreStart(me.p, .{});
                } else if (me.action == .release and me.button.pointer()) {
                    if (dvui.captured(scrollContainer.data().id)) {
                        e.handle(@src(), scrollContainer.data());
                        dvui.captureMouse(null, e.num);
                        dvui.dragEnd();
                    }
                } else if (me.action == .motion) {
                    if (me.button.touch()) {
                        // eat touch motion events so they don't scroll
                        e.handle(@src(), scrollContainer.data());
                    }
                    if (dvui.captured(scrollContainer.data().id)) {
                        if (dvui.dragging(me.p, null)) |dps| {
                            e.handle(@src(), scrollContainer.data());
                            const rs = scrollRectScale;
                            scroll_info.viewport.x -= dps.x / rs.s;
                            scroll_info.viewport.y -= dps.y / rs.s;
                            dvui.refresh(null, @src(), scrollContainer.data().id);
                        }
                    }
                    // } else if (me.action == .wheel_y and me.mod.matchBind("ctrl/cmd")) {
                } else if (me.action == .wheel_y) {
                    e.handle(@src(), scrollContainer.data());
                    const base: f32 = 1.001;
                    const zs = @exp(@log(base) * me.action.wheel_y);
                    if (zs != 1.0) {
                        zoom *= zs;
                        zoomP = me.p;
                    }
                }
            },
            else => {},
        }
    }

    if (zoom != 1.0) {
        // scale around mouse point
        // first get data point of mouse
        const prevP = dataRectScale.pointFromPhysical(zoomP);

        // scale
        var pp = prevP.scale(1 / scale.*, Point);
        scale.* *= zoom;
        pp = pp.scale(scale.*, Point);

        // get where the mouse would be now
        const newP = dataRectScale.pointToPhysical(pp);

        // convert both to viewport
        const diff = scrollRectScale.pointFromPhysical(newP).diff(scrollRectScale.pointFromPhysical(zoomP));
        scroll_info.viewport.x += diff.x;
        scroll_info.viewport.y += diff.y;

        dvui.refresh(null, @src(), scrollContainer.data().id);
    }

    scaler.deinit();

    const scrollContainerId = scrollContainer.data().id;

    // deinit is where scroll processes events
    scrollArea.deinit();

    // don't mess with scrolling if we aren't being shown (prevents weirdness
    // when starting out)
    if (!scroll_info.viewport.empty()) {
        // add current viewport plus padding
        const pad = 10;
        var bbox = scroll_info.viewport.outsetAll(pad);
        if (mbbox) |bb| {
            // convert bb from screen space to viewport space
            const scrollbbox = scrollRectScale.rectFromPhysical(bb);
            bbox = bbox.unionWith(scrollbbox);
        }

        // adjust top if needed
        if (bbox.y != 0) {
            const adj = -bbox.y;
            scroll_info.virtual_size.h += adj;
            scroll_info.viewport.y += adj;
            origin.y -= adj;
            dvui.refresh(null, @src(), scrollContainerId);
        }

        // adjust left if needed
        if (bbox.x != 0) {
            const adj = -bbox.x;
            scroll_info.virtual_size.w += adj;
            scroll_info.viewport.x += adj;
            origin.x -= adj;
            dvui.refresh(null, @src(), scrollContainerId);
        }

        // adjust bottom if needed
        if (bbox.h != scroll_info.virtual_size.h) {
            scroll_info.virtual_size.h = bbox.h;
            dvui.refresh(null, @src(), scrollContainerId);
        }

        // adjust right if needed
        if (bbox.w != scroll_info.virtual_size.w) {
            scroll_info.virtual_size.w = bbox.w;
            dvui.refresh(null, @src(), scrollContainerId);
        }
    }
}

const dvui = @import("dvui");
const std = @import("std");
const entypo = dvui.entypo;
const Point = dvui.Point;
const Rect = dvui.Rect;
const ScrollInfo = dvui.ScrollInfo;
