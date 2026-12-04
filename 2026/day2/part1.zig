const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast part1.zig < input.txt

fn go(input: *std.Io.Reader, io: std.Io) !void {
    comptime var vec_size = 16;

    if (std.simd.suggestVectorLength(u8)) |new_size| {
        if (new_size > 16) {
            vec_size = new_size;
        }

        // compiler stuck with vec_size == 64 in ReleaseFast -mcpu znver5
        vec_size /= 2;
        vec_size = @min(vec_size, 32);
    }

    const mask = 0b00011100;

    const distances_precomputed: @Vector(64, u8) = comptime blk: {
        var precompute: [64]u8 = @splat(0);

        const arr = [_]u8{ 'r', 'o', 'y', 'g', 'b', 'v' };

        for (arr, 0..) |e1, i_e1| {
            const v_e1 = (e1 & mask) >> 2;

            for (arr, 0..) |e2, i_e2| {
                const v_e2 = (e2 & mask) << 1;
                const index = v_e1 | v_e2;

                const present = precompute[index];
                if (present > 0) return error.Collision;

                if (i_e1 == i_e2) {
                    precompute[index] = arr.len;
                    continue;
                }

                if (i_e1 < i_e2) {
                    precompute[index] = @as(u8, @truncate(i_e2 - i_e1));
                    continue;
                }
                precompute[index] = @as(u8, @truncate(arr.len - (i_e1 - i_e2)));
            }
        }
        break :blk precompute;
    };

    var distance: usize = 0;
    var previous: u8 = ('r' & mask) >> 2;

    while (input.peek(vec_size)) |next_wps| {
        const wps: @Vector(vec_size, u8) = next_wps[0..vec_size].*;

        var starts_arr: [vec_size]u8 = undefined;
        @memcpy(starts_arr[1..vec_size], next_wps[0 .. vec_size - 1]);
        var starts = (starts_arr & @as(@Vector(vec_size, u8), @splat(mask))) >> @splat(2);
        starts[0] = previous;

        const ends = (wps & @as(@Vector(vec_size, u8), @splat(mask))) << @splat(1);

        const indices = starts | ends;

        inline for (0..vec_size) |i| {
            const indice = indices[i];
            distance += distances_precomputed[indice];
        }

        previous = ends[vec_size - 1] >> 3;

        input.toss(vec_size);
    } else |err| {
        if (err != error.EndOfStream) {
            return err;
        }
    }

    for (input.buffer[input.seek..input.end]) |next_wp| {
        const next = (next_wp & mask) << 1;

        distance += distances_precomputed[previous | next];

        previous = next >> 3;
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "distance : {d}\n", .{distance}));
}

pub fn main(init: std.process.Init) !void {
    var args_it = init.minimal.args.iterate();
    _ = args_it.skip();

    var file: ?std.Io.File = null;

    if (args_it.next()) |arg| {
        file = try std.Io.Dir.cwd().openFile(init.io, arg, .{ .mode = .read_only });
    }

    var input_buffer: [1024]u8 = undefined;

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
