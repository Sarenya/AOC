const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast part1.zig < input.txt
fn go(input: *std.Io.Reader, io: std.Io) !void{
    var map: [256]u256 = @splat(0);

    var map_size: usize = 0;

    var squares: usize = 0;

    if (try input.takeDelimiter('\n')) |line| {
        if (line.len > 256) {
            return error.MapTooBig;
        }

        map_size = line.len;

        var line_pre: [256]u8 = @splat(0);
        @memcpy(line_pre[0..line.len], line);
        map[0] = @bitCast(line_pre == @as(@Vector(256, u8), @splat('#')));

    } else {
        return error.BadInput;
    }

    for (1..map_size) |line_index| {
        const line = (try input.take(map_size + 1))[0..map_size];

        var line_pre: [256]u8 = @splat(0);
        @memcpy(line_pre[0..line.len], line);

        const line_int: u256 = @bitCast(line_pre == @as(@Vector(256, u8), @splat('#')));

        var cursor = line_index;
        while (cursor != 0) {
            cursor -= 1;

            const other_line_int = map[cursor];

            const maybe_squares = other_line_int & line_int;

            const maybe_squares_shifted = maybe_squares >> (@as(u8, @truncate(line_index - cursor)));
            squares += @popCount(maybe_squares & maybe_squares_shifted);
        }

        map[line_index] = line_int;
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "squares : {d}\n", .{squares}));
}


pub fn main(init: std.process.Init) !void {
    var args_it = init.minimal.args.iterate();
    _ = args_it.skip();

    var file: ?std.Io.File = null;

    if (args_it.next()) |arg| {
        file = try std.Io.Dir.cwd().openFile(init.io, arg, .{ .mode = .read_only });
    }

    var input_buffer: [2048]u8 = undefined;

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
