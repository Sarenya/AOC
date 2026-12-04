const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast main.zig < input.txt

fn go(input: *std.Io.Reader, io: std.Io) !void {
    comptime var vec_size = 4;

    if (std.simd.suggestVectorLength(u16)) |new_size| {
        if (new_size > 4) {
            vec_size = new_size & 0xFFC;
        }
    }

    const mul_decimal_unit = @Vector(4, u16){ 100, 10, 1, 0 };
    const mul_decimal = std.simd.repeat(vec_size, mul_decimal_unit);

    const ascii_to_dec_unit = @Vector(4, u16){ 48, 48, 48, 10 };
    const ascii_to_dec = std.simd.repeat(vec_size, ascii_to_dec_unit);

    var counts: [1000]u32 = @splat(0);

    if (vec_size > 4) {
        while (input.peek(vec_size)) |number_in| {
            const number_in_vec = @as(@Vector(vec_size, u16), number_in[0..vec_size].*);

            const lfs_indices = comptime blk: {
                var indices: [vec_size / 4]u16 = undefined;
                for (0..vec_size / 4) |i| {
                    indices[i] = i * 4;
                }
                break :blk indices;
            };

            const lfs = @shuffle(u16, number_in_vec, undefined, lfs_indices);

            if (@reduce(.Or, lfs == @as(@Vector(vec_size / 4, u16), @splat(10)))) {
                std.debug.print("Error : can only process IDs of length of 3 followed by \\n, lines : \n{s}\n", .{number_in});
                return error.InvalidInput;
            }

            const number_dec = (number_in_vec - ascii_to_dec) * mul_decimal;

            const number_dec_deinterlace = std.simd.deinterlace(4, number_dec);

            const numbers = number_dec_deinterlace[0] + number_dec_deinterlace[1] + number_dec_deinterlace[2];

            if (@reduce(.Or, numbers > @as(@Vector(vec_size / 4, u16), @splat(999)))) {
                std.debug.print("Error : something is not right, probably not only ascii digits in input, number \"{s}\"\n", .{number_in});
                return error.InvalidInput;
            }

            inline for (@as([vec_size / 4]u16, numbers)) |number| {
                counts[number] += 1;
            }

            input.toss(vec_size);
        } else |err| {
            if (err != error.EndOfStream) {
                return err;
            }
        }
    }

    while (input.peek(4)) |number_in| {
        if (number_in[3] != 10) {
            std.debug.print("Error : can only process IDs of length of 3 followed by \\n, line : {s}\n", .{number_in});
            return error.InvalidInput;
        }

        const number = @reduce(.Add, (@as(@Vector(4, u16), number_in[0..4].*) - ascii_to_dec_unit) * mul_decimal_unit);

        if (number > 999) {
            std.debug.print("Error : something is not right, probably not only ascii digits in input, number \"{s}\"\n", .{number_in});
            return error.InvalidInput;
        }

        counts[number] += 1;

        input.toss(4);
    } else |err| {
        if (err != error.EndOfStream) {
            return err;
        }
    }

    var counts_max: [3]u32 = @splat(0);
    var ids_max: [3]u16 = @splat(0);

    var counts_min: [3]u32 = @splat(@bitCast(@as(i32, -1)));
    var ids_min: [3]u16 = @splat(0);

    for (counts, 0..) |v, i| {
        if (v == 0) {
            continue;
        }

        if (v > counts_max[0]) {
            counts_max[0] = v;
            ids_max[0] = @as(u16, @truncate(i));

            if (v > counts_max[1]) {
                counts_max[0] = counts_max[1];
                ids_max[0] = ids_max[1];
                counts_max[1] = v;
                ids_max[1] = @as(u16, @truncate(i));

                if (v > counts_max[2]) {
                    counts_max[1] = counts_max[2];
                    ids_max[1] = ids_max[2];
                    counts_max[2] = v;
                    ids_max[2] = @as(u16, @truncate(i));
                }
            }
        }

        if (v < counts_min[0]) {
            counts_min[0] = v;
            ids_min[0] = @as(u16, @truncate(i));

            if (v < counts_min[1]) {
                counts_min[0] = counts_min[1];
                ids_min[0] = ids_min[1];
                counts_min[1] = v;
                ids_min[1] = @as(u16, @truncate(i));

                if (v < counts_min[2]) {
                    counts_min[1] = counts_min[2];
                    ids_min[1] = ids_min[2];
                    counts_min[2] = v;
                    ids_min[2] = @as(u16, @truncate(i));
                }
            }
        }
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "3 most multiply = {d}\n", .{@reduce(.Mul, (@as(@Vector(3, u32), ids_max)))}));

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "3 least multiply = {d}\n", .{@reduce(.Mul, (@as(@Vector(3, u32), ids_min)))}));
}

pub fn main(init: std.process.Init) !void {
    var args_it = init.minimal.args.iterate();
    _ = args_it.skip();

    var file: ?std.Io.File = null;

    if (args_it.next()) |arg| {
        file = try std.Io.Dir.cwd().openFile(init.io, arg, .{ .mode = .read_only });
    }

    var input_buffer: [1024 * 16]u8 = undefined;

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
