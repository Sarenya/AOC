const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast main.zig < input.txt

const BUFFER_SIZE = 1024 * 32;

fn go(input: *std.Io.Reader, io: std.Io) !void {
    var required_instructions: usize = 0;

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

        const corrupted_trimed: []const u8 = corrupted[first_color_pos..];

        var pattern_size: usize = 1;

        check_instructions: while (true) : (pattern_size += 1) {

            for (0..pattern_size) |i| {
                var index_check = i;
                while (index_check < corrupted_trimed.len) : (index_check += pattern_size) {
                    if (corrupted_trimed[index_check] != '?') {
                        const color = corrupted_trimed[index_check];

                        index_check += pattern_size;

                        while (index_check < corrupted_trimed.len) : (index_check += pattern_size) {
                            if (corrupted_trimed[index_check] != '?' and corrupted_trimed[index_check] != color) {
                                continue :check_instructions;
                            }
                        }
                    }
                }
            }
            break;
        }
        required_instructions += pattern_size;
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "required instructions = {d}\n", .{required_instructions}));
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
