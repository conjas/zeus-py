const dvui = @import("dvui");
const std = @import("std");
const Python = @import("python.zig").Python;
const elements = @import("elts.zig");
const plots = @import("plots.zig");

pub var id: dvui.Id = undefined;
var help_menu = false;
pub fn frame(py: *Python) bool {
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
        elements.tabBar(py);
    }
    if (help_menu) {
        const flt = dvui.floatingWindow(@src(), .{}, .{});
        defer flt.deinit();
        const tl = dvui.textLayout(@src(), .{}, .{});
        defer tl.deinit();
        tl.addText(help_msg, .{ .font = dvui.themeGet().font_body.larger(3) });
    }
    {
        var box = dvui.box(
            @src(),
            .{ .dir = elements.direction.invert() },
            .{ .style = .window, .name = "outer frame" },
        );
        defer box.deinit();
        elements.stdout(py, size, evts);
        if (elements.direction == .horizontal) {
            elements.tabBar(py);
        }
        elements.pyWidget(py, evts, size);
    }
    if (dvui.focusedWidgetId() != id and !plots.trigger) {
        for (evts) |*e| {
            // assume we only have a single window
            if (e.evt == .window and e.evt.window.action == .close) return false;
            if (e.evt == .app and e.evt.app.action == .quit) return false;

            if (e.evt == .key and e.evt.key.action == .down) switch (e.evt.key.code) {
                .q => return false,
                .e => py.cancel(),
                .slash => help_menu = !help_menu,
                .s => elements.tab_counter = 0,
                .right => elements.inc(),
                .left => elements.dec(),
                .t => elements.stdout_flag = !elements.stdout_flag,
                .l => elements.tab_lock = !elements.tab_lock,
                .w => elements.selector_flag = !elements.selector_flag,
                .d => dvui.toggleDebugWindow(),
                .equal => {
                    if (elements.scale < 3) elements.scale += 0.1;
                },
                .minus => {
                    if (elements.scale > 0.2) elements.scale -= 0.1;
                },
                .r => {
                    elements.tab_counter = 0;
                    py.reset();
                },
                .v => {
                    if (elements.direction == .vertical) {
                        elements.direction = .horizontal;
                    } else {
                        elements.direction = .vertical;
                    }
                    elements.resetLayout(size);
                },
                .k => {
                    elements.tab_counter = 0;
                    py.* = .{};
                    py.reset();
                    py.deinit();
                    py.restart() catch unreachable;
                },
                else => {},
            };
        }
    }

    return true;
}

const help_msg =
    \\ =Controls 
    \\ /                  -- this menu
    \\ q                  -- quit application
    \\ v                  -- switch between vertical and horizontal layout
    \\ k                  -- kill python kernel + restart
    \\ r                  -- reset the memory of arena
    \\ l                  -- lock the output output pane
    \\ e                  -- interrupt python interpreter (SIGINT)
    \\ w                  -- toggle selection widgets
    \\ s                  -- toggle stdout pane
    \\ t                  -- focus stdout pane
    \\ =                  -- increase font 
    \\ -                  -- decrease font 
    \\ mousewheel         -- zoom images/scroll tables
    \\ ctrl + mousewheel  -- zoom tables
    \\ escape             -- quit application
;
