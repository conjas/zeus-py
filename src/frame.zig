const dvui = @import("dvui");
const std = @import("std");
const Memory = @import("python.zig").Python;
const elements = @import("elts.zig");
const plots = @import("plots.zig");

pub var id: dvui.Id = undefined;
var info = false;
pub fn dvui_frame(mem: *Memory) bool {
    const evts = dvui.events();
    const size = dvui.windowRect();

    if (elements.direction == .vertical) {
        var box = dvui.box(@src(), .{ .dir = .vertical }, .{
            .style = .window,
            .background = false,
            .expand = .horizontal,
            .name = "main",
        });
        defer box.deinit();
        elements.tab_bar(mem);
    }
    if (info) {
        const flt = dvui.floatingWindow(@src(), .{}, .{});
        defer flt.deinit();
        const tl = dvui.textLayout(@src(), .{}, .{});
        defer tl.deinit();
        tl.addText(
            \\ =Controls 
            \\ ?           -- this menu
            \\ q           -- quit application
            \\ v           -- switch between vertical and horizontal layout
            \\ k           -- kill python kernel + restart
            \\ r           -- reset the memory of arena
            \\ l           -- lock the output output pane
            \\ e           -- interrupt python interpreter (SIGINT)
            \\ w           -- toggle selection widgets
            \\ s           -- toggle stdout pane
            \\ t           -- focus stdout pane
            \\ mousewheel  -- zoom images
            \\ escape      -- quit application
        , .{ .font = dvui.themeGet().font_body.larger(3) });
    }
    {
        var box = dvui.box(
            @src(),
            .{ .dir = elements.direction.invert() },
            .{
                .style = .window,
                .name = "outer frame",
            },
        );
        defer box.deinit();
        elements.stdout(mem, size, evts);
        if (elements.direction == .horizontal) {
            elements.tab_bar(mem);
        }
        elements.pyWidget(mem, evts, size);
    }
    if (dvui.focusedWidgetId() != id and !plots.trigger) {
        for (evts) |*e| {
            // assume we only have a single window
            if (e.evt == .window and e.evt.window.action == .close) return false;
            if (e.evt == .app and e.evt.app.action == .quit) return false;
            if (e.evt == .key and e.evt.key.code == .q) return false;
            if (e.evt == .key and e.evt.key.code == .e) {
                mem.cancel();
            }
            if (e.evt == .key and e.evt.key.code == .r) {
                elements.tab_counter = 0;
                mem.reset();
            }
            if (e.evt == .key and e.evt.key.code == .slash and e.evt.key.action == .down) {
                info = !info;
            }
            if (e.evt == .key and e.evt.key.code == .t and e.evt.key.action == .down) {
                elements.tab_counter = 0;
            }
            if (e.evt == .key and e.evt.key.code == .right and e.evt.key.action == .down) {
                elements.inc();
            }
            if (e.evt == .key and e.evt.key.code == .left and e.evt.key.action == .down) {
                elements.dec();
            }
            if (e.evt == .key and e.evt.key.code == .s and e.evt.key.action == .down) {
                elements.stdout_flag = !elements.stdout_flag;
            }
            if (e.evt == .key and e.evt.key.code == .l and e.evt.key.action == .down) {
                elements.tab_lock = !elements.tab_lock;
            }
            if (e.evt == .key and e.evt.key.code == .w and e.evt.key.action == .down) {
                elements.selector_flag = !elements.selector_flag;
            }
            if (e.evt == .key and e.evt.key.code == .d and e.evt.key.action == .down) {
                dvui.toggleDebugWindow();
            }
            if (e.evt == .key and e.evt.key.code == .v and e.evt.key.action == .down) {
                if (elements.direction == .vertical) {
                    elements.direction = .horizontal;
                } else {
                    elements.direction = .vertical;
                }
                elements.reset_layout(size);
            }
            if (e.evt == .key and e.evt.key.code == .k) {
                elements.tab_counter = 0;
                mem.* = .{};
                mem.reset();
                mem.deinit();
                mem.restart() catch unreachable;
            }
        }
    }

    return true;
}
