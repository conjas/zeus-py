const dvui = @import("dvui");

const Color = dvui.Color;
const Font = dvui.Font;
const Theme = dvui.Theme;
const Options = dvui.Options;

pub const dot = Color{ .r = 0xe2, .g = 0x9e, .b = 0xca };
pub const cell = Color{ .r = 0xb5, .g = 0x9e, .b = 0xfc };
pub const accent = Color{ .r = 0x99, .g = 0xbb, .b = 0xe0 };
pub const tab = Color{ .r = 0x90, .g = 0xb9, .b = 0x9f };

const accent_hsl = Color.HSLuv.fromColor(accent);

pub const err = Color{ .r = 0xe5, .g = 0xc8, .b = 0x90 };
const err_hsl = Color.HSLuv.fromColor(err);
const dark_fill = Color{ .r = 0x00, .g = 0x00, .b = 0x00 };
const dark_fill_hsl = Color.HSLuv.fromColor(dark_fill);
const dark_err = Color{ .r = 0xc0, .g = 0x1c, .b = 0x28 };
const dark_err_hsl = Color.HSLuv.fromColor(dark_err);

const dark_accent_accent = accent_hsl.lighten(12).color();
const dark_accent_fill_hover = accent_hsl.lighten(9).color();
const dark_accent_border = accent_hsl.lighten(17).color();

const dark_err_accent = dark_err_hsl.lighten(14).color();
const dark_err_fill_hover = err_hsl.lighten(9).color();
const dark_err_fill_press = err_hsl.lighten(16).color();
const dark_err_border = err_hsl.lighten(20).color();

const fonts: []const Font.Source = &.{.{
    .family = Font.array("JetBrains"),
    .bytes = @embedFile("font.ttf"),
}};

pub const dark = dark: {
    @setEvalBranchQuota(3023);
    break :dark Theme{
        // dvui.
        .name = "Earl Grey",
        .dark = true,

        .embedded_fonts = fonts,

        .font_body = .find(.{ .family = "JetBrains" }),
        .font_heading = .find(.{ .family = "JetBrains" }),
        .font_title = .find(.{ .family = "JetBrains", .size = dvui.Font.DefaultSize + 2, .weight = .bold }),
        .font_mono = .find(.{ .family = "JetBrains" }),

        .focus = accent.lighten(-30),

        .fill = dark_fill,
        .fill_hover = dark_fill_hsl.lighten(21).color(),
        .fill_press = dark_fill_hsl.lighten(30).color(),
        .text = Color.white,
        .text_select = .{ .r = 0x32, .g = 0x60, .b = 0x98 },
        .border = dark_fill_hsl.lighten(39).color(),

        .control = .{
            .fill = .{ .r = 0x00, .g = 0x00, .b = 0x00 },
            .fill_hover = dark_fill_hsl.lighten(21).color(),
            .fill_press = dark_fill_hsl.lighten(30).color(),
        },

        .window = .{
            // .fill = .{ .r = 0x2b, .g = 0x2b, .b = 0x2b },
            .fill = .{ .r = 0x10, .g = 0x10, .b = 0x10 },
        },

        .highlight = .{
            .fill = accent,
            .fill_hover = dark_accent_fill_hover,
            .fill_press = dark_accent_accent,
            .text = Color.white,
            .border = dark_accent_border,
        },
        .app1 = .{
            .fill = accent,
            .border = dot,
            .fill_hover = tab,
            .fill_press = cell,
            .text = err,
        },
        .err = .{
            .fill = err,
            .fill_hover = dark_err_fill_hover,
            .fill_press = dark_err_fill_press,
            .text = Color.white,
            .border = dark_err_border,
        },
    };
};
