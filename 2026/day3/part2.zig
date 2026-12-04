const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast part2.zig < input.txt

fn go(input: *std.Io.Reader, io: std.Io) !void {
    comptime var vec_size = 0;

    if (std.simd.suggestVectorLength(u8)) |new_size| {
        if (new_size > vec_size) {
            vec_size = new_size;
        }
    }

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

    var squares: usize = 0;

    var trees: [256][256]u8 = undefined;
    var trees_in_lines: [256]u16 = @splat(0);

    for (1..map_size) |line_index| {
        const line = (try input.take(map_size + 1))[0..map_size];

        const trees_line = &trees[line_index];
        var trees_in_line: u16 = 0;

        var vec_cursor: usize = 0;
        if (vec_size > 0) {
            while (line.len - vec_cursor >= vec_size) {
                var line_tree: @Int(.unsigned, vec_size) = @bitCast(@as(@Vector(vec_size, u8), line[vec_cursor..][0..vec_size].*) == @as(@Vector(vec_size, u8), @splat('#')));

                const next_stop = vec_cursor + vec_size;

                while (vec_cursor < next_stop) {
                    const shift = @ctz(line_tree);

                    if (shift == vec_size) {
                        vec_cursor = next_stop;
                        break;
                    }

                    line_tree = line_tree >> @as(std.math.Log2Int(@TypeOf(line_tree)), @truncate(shift));
                    vec_cursor += shift;

                    while ((line_tree & 1) > 0) {
                        trees_line[trees_in_line] = @as(u8, @truncate(vec_cursor));
                        squares += checkSquares(&trees, &trees_in_lines, trees_line, trees_in_line, line_index, vec_cursor, &map);

                        trees_in_line += 1;
                        vec_cursor += 1;
                        line_tree = line_tree >> 1;
                    }
                }
            }
        }

        for (line[vec_cursor..], vec_cursor..) |cell, cell_index| {
            if (cell != '#') {
                continue;
            }

            trees_line[trees_in_line] = @as(u8, @truncate(cell_index));
            squares += checkSquares(&trees, &trees_in_lines, trees_line, trees_in_line, line_index, cell_index, &map);

            trees_in_line += 1;
        }

        trees_in_lines[line_index] = trees_in_line;

        @memcpy(map[line_index][0..line.len], line);
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "squares : {d}\n", .{squares}));
}

fn checkSquares(trees: *const [256][256]u8, trees_in_lines: *const [256]u16, trees_line: *const [256]u8, trees_in_line: usize, line_index: usize, cell_index: usize, map: *const [256][256]u8) usize {
    var squares: usize = 0;

    // aligned squares
    var cell_cursor = trees_in_line;
    while (cell_cursor != 0) {
        cell_cursor -= 1;

        const friend_tree = trees_line[cell_cursor];
        const dist = cell_index - friend_tree;

        if (dist > line_index) {
            break;
        }

        const line_to_check = &map[line_index - dist];

        if (line_to_check[friend_tree] == '#' and line_to_check[cell_index] == '#') {
            squares += 1;
        }
    }

    // rotated squares
    var line_cursor = line_index;
    while (line_cursor != 0) {
        line_cursor -= 1;

        cell_cursor = trees_in_lines[line_cursor];
        const other_trees_line = &trees[line_cursor];

        while (cell_cursor != 0) {
            cell_cursor -= 1;

            const friend_tree = other_trees_line[cell_cursor];

            if (friend_tree <= cell_index) {
                break;
            }

            const distY = line_index - line_cursor;
            const distX = friend_tree - cell_index;

            if (distX > line_cursor or distX > line_index or distY > cell_index or distY > friend_tree) {
                continue;
            }

            if (map[line_index - distX][cell_index - distY] == '#' and map[line_cursor - distX][friend_tree - distY] == '#') {
                squares += 1;
            }
        }
    }
    return squares;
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
