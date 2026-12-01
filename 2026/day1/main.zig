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

    const mul_decimal = @Vector(3, u32){ 100, 10, 1 };
    const ascii_to_dec = @Vector(3, u32){ 48, 48, 48 };

    var counts: [1000]u32 = @splat(0);

    while (try input.takeDelimiter('\n')) |number_in| {
        if (number_in.len != 3) {
            std.debug.print("Error : can only process IDs of length of 3", .{});
            return;
        }
        var number_bytes: [3]u8 = @splat(0);
        for (number_in, 0..) |b, i| {
            number_bytes[i] = b;
        }
        const number = @reduce(.Add, (@as(@Vector(3, u32), number_bytes) - ascii_to_dec) * mul_decimal);
        if (number > 999) {
            std.debug.print("Error : something is not right, probably not only ascii digits in input", .{});
            return;
        }
        counts[number] += 1;
    }

    var counts_max: [3]u32 = @splat(0);
    var ids_max: [3]u32 = @splat(0);

    var counts_min: [3]u32 = @splat(@bitCast(@as(i32, -1)));
    var ids_min: [3]u32 = @splat(0);

    for (counts, 0..) |v, i| {
        if (v == 0) {
            continue;
        }

        if (v > counts_max[0]) {
            counts_max[0] = v;
            ids_max[0] = @as(u32, @truncate(i));

            if (v > counts_max[1]) {
                counts_max[0] = counts_max[1];
                ids_max[0] = ids_max[1];
                counts_max[1] = v;
                ids_max[1] = @as(u32, @truncate(i));

                if (v > counts_max[2]) {
                    counts_max[1] = counts_max[2];
                    ids_max[1] = ids_max[2];
                    counts_max[2] = v;
                    ids_max[2] = @as(u32, @truncate(i));
                }
            }
        }

        if (v < counts_min[0]) {
            counts_min[0] = v;
            ids_min[0] = @as(u32, @truncate(i));

            if (v < counts_min[1]) {
                counts_min[0] = counts_min[1];
                ids_min[0] = ids_min[1];
                counts_min[1] = v;
                ids_min[1] = @as(u32, @truncate(i));

                if (v < counts_min[2]) {
                    counts_min[1] = counts_min[2];
                    ids_min[1] = ids_min[2];
                    counts_min[2] = v;
                    ids_min[2] = @as(u32, @truncate(i));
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
