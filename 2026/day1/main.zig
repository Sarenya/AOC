const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast main.zig < input.txt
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

    const mul_decimal = @Vector(4, u16){ 100, 10, 1, 0 };
    const ascii_to_dec = @Vector(4, u16){ 48, 48, 48, 10 };

    var counts: [1000]u32 = @splat(0);

    while (input.take(4)) |number_in| {
        if (number_in.len != 4 or number_in[3] != 10) {
            std.debug.print("Error : can only process IDs of length of 3 followed by \\n, line : {s}\n", .{number_in});
            return error.InvalidInput;
        }

        const number = @reduce(.Add, (@as(@Vector(4, u16), number_in[0..4].*) - ascii_to_dec) * mul_decimal);

        if (number > 999) {
            std.debug.print("Error : something is not right, probably not only ascii digits in input, number \"{s}\"\n", .{number_in});
            return error.InvalidInput;
        }

        counts[number] += 1;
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

    try std.Io.File.stdout().writeStreamingAll(init.io, try std.mem.print(&print_buffer, "3 most multiply = {d}\n", .{@reduce(.Mul, (@as(@Vector(3, u32), ids_max)))}));

    try std.Io.File.stdout().writeStreamingAll(init.io, try std.mem.print(&print_buffer, "3 least multiply = {d}\n", .{@reduce(.Mul, (@as(@Vector(3, u32), ids_min)))}));

    if (file) |f| {
        f.close(init.io);
    }
}
