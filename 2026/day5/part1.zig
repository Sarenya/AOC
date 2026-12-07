const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast main.zig < input.txt

const BUFFER_SIZE = 1024 * 32;

const DISPLAY_SIZE = 64;

const Op = enum {
    append,
    mul,
    div,
    replace,
    octal,
    remove,
};

const Button = union(Op) {
    append: u8,
    mul: u8,
    div: u8,
    replace: [2]u8,
    octal: void,
    remove: void,

    fn parse(command: []const u8) !Button {
        switch (command[0]) {
            '*' => return .{ .mul = try std.fmt.parseInt(u8, command[1..], 10) },
            '/' => return .{ .div = try std.fmt.parseInt(u8, command[1..], 10) },
            'o' => return .octal,
            'b' => return .remove,
            else => {
                var arrow_pos: usize = 0;
                for (1..command.len) |i| {
                    if (command[i] == '-') {
                        arrow_pos = i;
                        break;
                    }
                }
                if (arrow_pos > 0) {
                    return .{ .replace = [2]u8{ command[0], command[3] } };
                }
                return .{ .append = command[0] };
            },
        }
    }

    fn press(self: Button, display: []u8) ![]u8 {
        switch (self) {
            .append => {
                if (display.len == 1 and display[0] == '0') {
                    display[0] = self.append;
                    return display;
                }
                var new_display = display;
                new_display.len += 1;
                new_display[display.len] = self.append;
                return new_display;
            },
            .mul => {
                const displayed = try std.fmt.parseInt(u32, display, 10);
                const new_value = displayed * self.mul;
                var new_display = display;
                new_display.len = DISPLAY_SIZE;
                new_display = try std.mem.print(new_display, "{d}", .{new_value});
                return new_display;
            },
            .div => {
                const displayed = try std.fmt.parseInt(u32, display, 10);
                const new_value = displayed / self.div;
                var new_display = display;
                new_display.len = DISPLAY_SIZE;
                new_display = try std.mem.print(new_display, "{d}", .{new_value});
                return new_display;
            },
            .replace => {
                for (0..display.len) |i| {
                    if (display[i] == self.replace[0]) {
                        display[i] = self.replace[1];
                    }
                }
                return display;
            },
            .octal => {
                const displayed = try std.fmt.parseInt(u32, display, 10);
                var new_display = display;
                new_display.len = DISPLAY_SIZE;
                new_display = try std.mem.print(new_display, "{o}", .{displayed});
                return new_display;
            },
            .remove => {
                if (display.len == 1) {
                    display[0] = '0';
                    return display;
                }
                var new_display = display;
                new_display.len -= 1;
                return new_display;
            },
        }
    }
};

fn go(input: *std.Io.Reader, io: std.Io) !void {
    var buttons: [64]Button = undefined;
    var nb_buttons: usize = 0;

    var results: [2048]u32 = undefined;
    var nb_results: usize = 0;

    while (try input.takeDelimiter(']')) |command| {
        if (command[0] == '\n') {
            break;
        }

        const start = std.mem.findScalar(u8, command, '[') orelse return error.BadInput;
        buttons[nb_buttons] = try Button.parse(command[start + 1 ..]);
        nb_buttons += 1;
    }

    const buttons_available: []const Button = buttons[0..nb_buttons];
    var display_buffer: [DISPLAY_SIZE]u8 = undefined;

    for (buttons_available) |first| {
        for (buttons_available) |second| {
            loop: for (buttons_available) |third| {
                var display: []u8 = display_buffer[0..1];
                display[0] = '0';

                display = try first.press(display);
                display = try second.press(display);
                display = try third.press(display);

                const val = try std.fmt.parseInt(u32, display, 10);
                if (val == 0) {
                    continue;
                }
                for (0..nb_results) |i| {
                    if (results[i] == val) {
                        continue :loop;
                    }
                }

                results[nb_results] = val;
                nb_results += 1;
            }
        }
    }

    var sum: usize = 0;

    for (0..nb_results) |i| {
        sum += results[i];
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "sum = {d}\n", .{sum}));
}

fn isCorrect(noalias corrupted: []const u8, noalias pattern: []const u8) bool {
    for (0..corrupted.len) |i| {
        if (corrupted[i] == '?') continue;

        if (corrupted[i] != pattern[i % pattern.len]) {
            return false;
        }
    }
    return true;
}

pub fn main(init: std.process.Init) !void {
    var args_it = init.minimal.args.iterate();
    _ = args_it.skip();

    var file: ?std.Io.File = null;

    if (args_it.next()) |arg| {
        file = try std.Io.Dir.cwd().openFile(init.io, arg, .{ .mode = .read_only });
    }

    var input_buffer: [BUFFER_SIZE]u8 = undefined;

    var input_reader = blk: {
        if (file) |f| {
            break :blk f.reader(init.io, &input_buffer);
        } else {
            break :blk std.Io.File.stdin().reader(init.io, &input_buffer);
        }
    };

    const input = &input_reader.interface;

    const before = std.Io.Clock.real.now(init.io);

    try go(input, init.io);

    std.debug.print("time : {d}µs\n", .{before.durationTo(std.Io.Clock.real.now(init.io)).toMicroseconds()});

    if (file) |f| {
        f.close(init.io);
    }
}
