const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast part1.zig < input.txt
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

    var map: [256][256]u8 = undefined;

    var map_size: usize = 0;

    var squares: usize = 0;

    if (try input.takeDelimiter('\n')) |line| {
        if (line.len > 256) {
            return error.MapTooBig;
        }
        @memcpy(map[0][0..line.len], line);
        map_size = line.len;
    } else {
        return error.BadInput;
    }

    for (1..map_size) |line_index| {
        const line = (try input.take(map_size + 1))[0..map_size];

        var trees: [256]u8 = undefined;
        var trees_in_line: u16 = 0;

        for (line, 0..) |cell, cell_index| {
            if (cell != '#') {
                continue;
            }

            trees[trees_in_line] = @as(u8, @truncate(cell_index));

            var cursor = trees_in_line;
            while (cursor != 0) {
                cursor -= 1;

                const friend_tree = trees[cursor];
                const dist = cell_index - friend_tree;

                if (dist > line_index) {
                    break;
                }

                const line_to_check = &map[line_index - dist];

                if (line_to_check[friend_tree] == '#' and line_to_check[cell_index] == '#') {
                    squares += 1;
                }
            }

            trees_in_line += 1;
        }

        @memcpy(map[line_index][0..line.len], line);
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(init.io, try std.mem.print(&print_buffer, "squares : {d}\n", .{squares}));

    if (file) |f| {
        f.close(init.io);
    }
}
