const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast main.zig < input.txt

const BUFFER_SIZE = 1024;

const BUTTONS_NUMBER = 16;
const DEPTH_MAX = 2048 * 16;
const MEMORY_SIZE_PER_BUTTON = 2048 * 8;
const DISPLAY_SIZE = 4;

const Op = enum {
    append,
    mul,
    div,
    replace,
    octal,
    remove,
};

const ButtonWithMemory = struct {
    memory: []u16,
    button: Button,

    fn press(self: *ButtonWithMemory, display: []u8) ![]u8 {
        const displayed = try std.fmt.parseInt(u16, display, 10);
        for (self.memory) |n| {
            if (n == displayed) {
                return error.AlreadySeen;
            }
        }
        if (self.memory.len == MEMORY_SIZE_PER_BUTTON) {
            return error.ButtonOutOfMemory;
        }
        const new_mem = self.memory.len;
        self.memory.len += 1;
        self.memory[new_mem] = displayed;
        return self.button.press(display);
    }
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
                if (display.len == 4) {
                    new_display.len = 0;
                    return new_display;
                }
                new_display.len += 1;
                new_display[display.len] = self.append;
                return new_display;
            },
            .mul => {
                const displayed = try std.fmt.parseInt(u32, display, 10);
                const new_value = displayed * self.mul;
                var new_display = display;
                if (new_value > 9999) {
                    new_display.len = 0;
                    return new_display;
                }
                new_display.len = DISPLAY_SIZE;
                new_display = try std.mem.print(new_display, "{d}", .{new_value});
                return new_display;
            },
            .div => {
                const displayed = try std.fmt.parseInt(u32, display, 10);
                const new_value = displayed / self.div;
                var new_display = display;
                if (new_value == 0) {
                    new_display.len = 0;
                    return new_display;
                }
                new_display.len = DISPLAY_SIZE;
                new_display = try std.mem.print(new_display, "{d}", .{new_value});
                return new_display;
            },
            .replace => {
                var changed = false;
                for (0..display.len) |i| {
                    if (display[i] == self.replace[0]) {
                        display[i] = self.replace[1];
                        changed = true;
                    }
                }
                if (changed) {
                    return display;
                } else {
                    var new_display = display;
                    new_display.len = 0;
                    return new_display;
                }
            },
            .octal => {
                const displayed = try std.fmt.parseInt(u32, display, 10);
                var new_display = display;
                new_display.len = DISPLAY_SIZE;
                new_display = std.mem.print(new_display, "{o}", .{displayed}) catch {
                    new_display.len = 0;
                    return new_display;
                };
                return new_display;
            },
            .remove => {
                if (display.len == 1) {
                    if (display[0] == '0') {
                        var new_display = display;
                        new_display.len = 0;
                        return new_display;
                    }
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
    var buttons: [BUTTONS_NUMBER]Button = undefined;
    var nb_buttons: usize = 0;
    var starting_buttons: [BUTTONS_NUMBER]Button = undefined;
    var nb_starting_buttons: usize = 0;

    var results_buffer: [1024 * 32]u16 = undefined;
    var results: []u16 = results_buffer[0..0];

    while (try input.takeDelimiter(']')) |command| {
        if (command[0] == '\n') {
            break;
        }

        const start = std.mem.findScalar(u8, command, '[') orelse return error.BadInput;
        const button = try Button.parse(command[start + 1 ..]);
        buttons[nb_buttons] = button;
        nb_buttons += 1;
        switch (button) {
            .append => {
                starting_buttons[nb_starting_buttons] = button;
                nb_starting_buttons += 1;
            },
            .replace => {
                if (button.replace[0] == '0') {
                    starting_buttons[nb_starting_buttons] = button;
                    nb_starting_buttons += 1;
                }
            },
            else => {},
        }
    }

    const buttons_available: []const Button = buttons[0..nb_buttons];
    var buttons_with_memory: [BUTTONS_NUMBER]ButtonWithMemory = undefined;
    var memory_buffer: [BUTTONS_NUMBER * MEMORY_SIZE_PER_BUTTON]u16 = undefined;
    for (buttons_available, 0..) |b, i| {
        buttons_with_memory[i] = .{ .memory = memory_buffer[i * MEMORY_SIZE_PER_BUTTON .. (i + 1) * MEMORY_SIZE_PER_BUTTON][0..0], .button = b };
    }
    const buttons_start: []const Button = starting_buttons[0..nb_starting_buttons];
    var depth: [DEPTH_MAX]u8 = @splat(0);
    var display_size: [DEPTH_MAX]u8 = @splat(0);
    var display_buffer: [DISPLAY_SIZE * DEPTH_MAX]u8 = @splat('0');

    for (buttons_start) |first| {
        const d = try first.press(display_buffer[0..1]);
        results = try addNewResult(results, d);

        display_size[0] = @as(u8, @truncate(d.len));
        var depth_index: usize = 1;

        while (depth_index > 0) {
            const button_index = depth[depth_index];
            if (button_index == buttons_available.len) {
                depth[depth_index] = 0;
                depth_index -= 1;
                continue;
            }

            const button = &buttons_with_memory[button_index];
            const previous_display = display_buffer[(depth_index - 1) * 4 ..][0..display_size[depth_index - 1]];

            var display: []u8 = display_buffer[depth_index * 4 ..][0..display_size[depth_index - 1]];
            @memcpy(display, previous_display);

            display = button.press(display) catch |err| {
                if (err == error.AlreadySeen) {
                    depth[depth_index] += 1;
                    continue;
                }
                return err;
            };
            display_size[depth_index] = @as(u8, @truncate(display.len));

            depth[depth_index] += 1;

            results = try addNewResult(results, previous_display);

            if (display.len != 0) {
                //std.debug.print("{s}\n", .{previous_display[0..display_size[depth_index-1]]});
                depth_index += 1;
            }
        }
    }

    var sum: usize = 0;

    for (results) |r| {
        sum += r;
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "sum = {d}\n", .{sum}));
}

fn addNewResult(results: []u16, display: []const u8) ![]u16 {
    const val = try std.fmt.parseInt(u16, display, 10);
    if (val == 0) {
        return results;
    }
    for (results) |r| {
        if (r == val) {
            return results;
        }
    }
    var new_results = results;
    new_results.len += 1;
    new_results[results.len] = val;
    return new_results;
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

    std.debug.print("time : {d}ms\n", .{before.durationTo(std.Io.Clock.real.now(init.io)).toMilliseconds()});

    if (file) |f| {
        f.close(init.io);
    }
}
