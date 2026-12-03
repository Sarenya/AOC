const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast part2.zig < input.txt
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

    if (try input.takeDelimiter('\n')) |line| {
        if (line.len > 256) {
            return error.MapTooBig;
        }
        @memcpy(map[0][0..line.len], line);
        map_size = line.len;
    } else {
        return error.BadInput;
    }

    for (1..map_size) |i| {
        const line = try input.take(map_size + 1);
        @memcpy(map[i][0 .. line.len - 1], line[0 .. line.len - 1]);
    }

    var squares: usize = 0;

    var trees: [256][256]u8 = undefined;
    var trees_in_lines: [256]u16 = @splat(0);

    for (0..map_size) |line_index| {
        if (line_index == map_size) {
            break;
        }

        const line = map[line_index][0..map_size];

        var trees_line = &trees[line_index];
        var trees_in_line: u16 = 0;

        for (line, 0..) |cell, cell_index| {
            if (cell != '#') {
                continue;
            }

            trees_line[trees_in_line] = @as(u8, @truncate(cell_index));

            var cell_cursor = trees_in_line;
            while (cell_cursor != 0) {
                cell_cursor -= 1;

                const friend_tree = trees_line[cell_cursor];
                const dist = cell_index - friend_tree;

                const line_to_check_pos = line_index + dist;

                if (line_to_check_pos >= map_size) {
                    break;
                }

                const line_to_check = &map[line_to_check_pos];

                if (line_to_check[friend_tree] == '#' and line_to_check[cell_index] == '#') {
                    squares += 1;
                }
            }

            var line_cursor = line_index;
            while (line_cursor != 0) {
                line_cursor -= 1;

                cell_cursor = trees_in_lines[line_cursor];
                const other_trees_line = &trees[line_cursor];

                while (cell_cursor != 0) {
                    cell_cursor -= 1;

                    const friend_tree = other_trees_line[cell_cursor];

                    if (friend_tree >= cell_index) {
                        continue;
                    }

                    const distY = line_index - line_cursor;
                    const distX = cell_index - friend_tree;

                    if ((distX + line_index >= map_size) or distY > friend_tree) {
                        break;
                    }

                    if (map[distX + line_index][cell_index - distY] == '#' and map[line_cursor + distX][friend_tree - distY] == '#') {
                        squares += 1;
                    }
                }
            }

            trees_in_line += 1;
        }

        trees_in_lines[line_index] = trees_in_line;
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(init.io, try std.mem.print(&print_buffer, "squares : {d}\n", .{squares}));

    if (file) |f| {
        f.close(init.io);
    }
}
