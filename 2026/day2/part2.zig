const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast part2.zig < input.txt

fn go(input: *std.Io.Reader, io: std.Io) !void {
    const wp_name = [_]u8{ 'r', 'o', 'y', 'g', 'b', 'v' };

    const mask = 0b00011100;
    const wp_dest: [wp_name.len]u8 = (@as(@Vector(wp_name.len, u8), wp_name) & @as(@Vector(wp_name.len, u8), @splat(mask))) << @as(@Vector(wp_name.len, u8), @splat(1));

    const distances_precomputed: @Vector(64, u8) = comptime blk: {
        var precompute: [64]u8 = @splat(0);

        for (wp_name, 0..) |e1, i_e1| {
            const v_e1 = (e1 & mask) >> 2;

            for (wp_name, 0..) |e2, i_e2| {
                const v_e2 = (e2 & mask) << 1;
                const index = v_e1 | v_e2;

                const present = precompute[index];
                if (present > 0) return error.Collision;

                if (i_e1 == i_e2) {
                    continue;
                }

                if (i_e1 < i_e2) {
                    precompute[index] = @as(u8, @truncate(i_e2 - i_e1));
                    continue;
                }
                precompute[index] = @as(u8, @truncate(wp_name.len - (i_e1 - i_e2)));
            }
        }
        break :blk precompute;
    };

    var counts: [16]u16 = @splat(0);

    while (input.peekByte()) |wp| {
        const wp_pos = (wp & mask) >> 2;

        counts[wp_pos] += 1;

        input.toss(1);
    } else |err| {
        if (err != error.EndOfStream) {
            return err;
        }
    }

    var distance: usize = 0;
    var previous: u8 = ('r' & mask) >> 2;

    counts[previous] += 1;

    while (true) {
        const pos = previous;

        distance += counts[pos] * wp_name.len - wp_name.len;

        counts[pos] = 0;

        var next: u8 = undefined;
        var next_distance: u8 = 0;
        for (wp_dest) |next_candidate| {
            const distance_candidate = distances_precomputed[pos | next_candidate];
            const next_pos = next_candidate >> 3;
            if (counts[next_pos] > 0 and distance_candidate > next_distance) {
                next = next_pos;
                next_distance = distance_candidate;
            }
        }
        if (next_distance == 0) {
            break;
        }
        distance += next_distance;
        previous = next;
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
