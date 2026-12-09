const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast part2.zig < input.txt

const BUFFER_SIZE = 1024 * 8;
const NODE_MAX = 1024 * 4;

const Node = struct {
    links: [4]u16,
    nb: u16,
    x: i32,
    y: i32,

    const empty: Node = .{ .links = undefined, .nb = 0, .x = 0, .y = 0 };

    fn addLink(self: *Node, node_id: u16) void {
        self.links[self.nb] = node_id;
        self.nb += 1;
    }

    fn getCommonNode(self: Node, other: Node, not: u16) u16 {
        for (0..self.nb) |i| {
            const n0 = self.links[i];
            if (n0 == not) {
                continue;
            }
            for (0..other.nb) |j| {
                const n1 = other.links[j];
                if (n0 == n1) {
                    return n0;
                }
            }
        }
        unreachable;
    }
};

fn go(input: *std.Io.Reader, io: std.Io) !void {
    var nodes: [NODE_MAX]Node = @splat(.empty);

    while (try input.takeDelimiter('\n')) |links| {
        if (std.mem.findScalar(u8, links, '-')) |end_index| {
            const node_id = try std.fmt.parseInt(u16, links[0..end_index], 10);
            var linked_it = std.mem.splitScalar(u8, links[end_index + 1 ..], ',');

            const n: *Node = &nodes[node_id];

            while (linked_it.next()) |linked_node_txt| {
                const linked_node_id = try std.fmt.parseInt(u16, linked_node_txt, 10);

                n.addLink(linked_node_id);
                nodes[linked_node_id].addLink(node_id);
            }
        }
    }

    const start_id, const nb_nodes = blk: {
        var nb: usize = 0;
        var corner: u16 = 0xFFFF;
        for (1..nodes.len) |i| {
            if (nodes[i].nb == 0) {
                continue;
            }
            nb += 1;
            if (nodes[i].nb == 2) {
                corner = @as(u16, @truncate(i));
            }
        }
        if (corner == 0xFFFF) {
            return error.NoCorner;
        }
        break :blk .{ corner, nb };
    };

    const target = std.math.sqrt(nb_nodes);

    var line_buffer: [std.math.sqrt(NODE_MAX)]u16 = undefined;
    var line: []u16 = line_buffer[0..2];
    line[0] = start_id;
    line[1] = nodes[start_id].links[0];

    nodes[line[1]].x = 1;
    while (line.len < target) {
        const n_id_previous = line[line.len - 2];
        const n = nodes[line[line.len - 1]];
        for (0..n.nb) |i| {
            const l = n.links[i];
            if (l == n_id_previous) {
                continue;
            }
            if (nodes[l].nb < 4) {
                nodes[n.links[i]].x = @as(u16, @truncate(line.len));
                const pos = line.len;
                line.len += 1;
                line[pos] = l;
                break;
            }
        }
    }

    var next_line_buffer: [std.math.sqrt(NODE_MAX)]u16 = undefined;
    var next_line = next_line_buffer[0..line.len];
    next_line[0] = nodes[start_id].links[1];
    nodes[next_line[0]].y = 1;
    var row: u16 = 0;
    while (row < target - 1) {
        row += 1;
        for (1..line.len) |i| {
            const n0 = nodes[next_line[i - 1]];
            const n1 = nodes[line[i]];
            const next = n0.getCommonNode(n1, line[i - 1]);
            next_line[i] = next;
            nodes[next].y = row;
            nodes[next].x = @as(u16, @truncate(i));
        }

        const n = nodes[next_line[0]];
        const first_below = line[0];
        @memcpy(line, next_line);
        for (0..n.nb) |i| {
            const l = n.links[i];
            if (l == next_line[1] or l == first_below) {
                continue;
            }
            nodes[n.links[i]].y = row + 1;
            next_line[0] = l;
            break;
        }
    }

    const Point = struct {
        x: f32,
        y: f32,
    };

    const n1 = nodes[1];
    const n2 = nodes[2];
    const n3 = nodes[3];
    const n2026 = nodes[2026];

    const p1 = Point{ .x = @floatFromInt(n1.x), .y = @floatFromInt(n1.y) };
    const p2 = Point{ .x = @floatFromInt(n2.x), .y = @floatFromInt(n2.y) };
    const p3 = Point{ .x = @floatFromInt(n3.x), .y = @floatFromInt(n3.y) };
    const p2026 = Point{ .x = @floatFromInt(n2026.x), .y = @floatFromInt(n2026.y) };

    const p1_real = Point{ .x = 47, .y = 30 };
    const p2_real = Point{ .x = 29, .y = 59 };
    const p3_real = Point{ .x = 56, .y = 35 };

    const src = @Vector(4, f32){ p2.x, p3.x, p2.y, p3.y } - @Vector(4, f32){ p1.x, p1.x, p1.y, p1.y };

    const dest = @Vector(4, f32){ p2_real.x, p3_real.x, p2_real.y, p3_real.y } - @Vector(4, f32){ p1_real.x, p1_real.x, p1_real.y, p1_real.y };

    const determinant = (src[0] * src[3]) - (src[1] * src[2]);

    const inverse = src / @Vector(4, f32){ determinant, -determinant, -determinant, determinant };

    const affine = @Vector(4, f32){ dest[0], dest[0], dest[2], dest[2] } * @Vector(4, f32){ inverse[3], inverse[1], inverse[3], inverse[1] }
                 + @Vector(4, f32){ dest[1], dest[1], dest[3], dest[3] } * @Vector(4, f32){ inverse[2], inverse[0], inverse[2], inverse[0] };

    const translation = affine * @Vector(4, f32){ p1.x, p1.y, p1.x, p1.y };
    const tx = p1_real.x - translation[0] - translation[1];
    const ty = p1_real.y - translation[2] - translation[3];

    const position2026 = affine * @Vector(4, f32){ p2026.x, p2026.y, p2026.x, p2026.y };
    const x2026 = position2026[0] + position2026[1] + tx;
    const y2026 = position2026[2] + position2026[3] + ty;

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "2026 :\nx = {d}\ny = {d}\n", .{ x2026, y2026 }));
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
