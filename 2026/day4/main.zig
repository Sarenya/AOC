const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast main.zig < input.txt

const BUFFER_SIZE = 1024 * 32;

fn go(input: *std.Io.Reader, io: std.Io) !void {
    var required_instructions: usize = 0;

    var pattern_buffer: [BUFFER_SIZE]u8 = undefined;

    while (try input.takeDelimiter('\n')) |corrupted| {
        const first_color_pos = blk: {
            for (0..corrupted.len) |i| {
                if (corrupted[i] != '?') {
                    break :blk i;
                }
            }
            required_instructions += 1;
            continue;
        };

        const corrupted_trimed = corrupted[first_color_pos..];

        var pattern: []u8 = pattern_buffer[0..1];
        pattern[0] = corrupted_trimed[0];

        if (isCorrect(corrupted_trimed, pattern)) {
            required_instructions += 1;
            continue;
        }

        var number_of_instructions: usize = 0;

        var i: usize = 2;
        while (number_of_instructions == 0) : (i += 1) {
            pattern = pattern_buffer[0..i];
            checks(corrupted_trimed, pattern, i - 1, &number_of_instructions);
        }
        required_instructions += number_of_instructions;
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "required instructions = {d}\n", .{required_instructions}));
}

fn checks(corrupted: []const u8, pattern: []u8, index: usize, number_of_instructions: *usize) void {
    if (index == 0) {
        if (isCorrect(corrupted, pattern)) {
            number_of_instructions.* = pattern.len;
        }
        return;
    }

    var index_check = index;
    while (index_check < corrupted.len) : (index_check += pattern.len) {
        if (corrupted[index_check] != '?') {
            const color = corrupted[index_check];
            pattern[index] = color;
            index_check += pattern.len;
            while (index_check < corrupted.len) : (index_check += pattern.len) {
                if (corrupted[index_check] != '?' and corrupted[index_check] != color) {
                    return;
                }
            }
            checks(corrupted, pattern, index - 1, number_of_instructions);
            return;
        }
    }

    pattern[index] = 'r';
    checks(corrupted, pattern, index - 1, number_of_instructions);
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
