const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast part1.zig < input.txt

const BUFFER_SIZE = 1024 * 8;
const NODE_MAX = 1024 * 4;

const Node = struct {
    links: [4]u16,
    nb: u16,

    const empty: Node = .{ .links = undefined, .nb = 0 };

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

    const target = std.math.sqrt(nb_nodes) / 2;

    var line_buffer: [std.math.sqrt(NODE_MAX)]u16 = undefined;
    var line: []u16 = line_buffer[0..2];
    line[0] = start_id;
    line[1] = nodes[start_id].links[0];
    while (line.len < target + 1) {
        const n_id_previous = line[line.len - 2];
        const n = nodes[line[line.len - 1]];
        for (0..n.nb) |i| {
            const l = n.links[i];
            if (l == n_id_previous) {
                continue;
            }
            if (nodes[l].nb < 4) {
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

    var row: usize = 0;
    while (row < target) {
        for (1..line.len) |i| {
            const n0 = nodes[next_line[i - 1]];
            const n1 = nodes[line[i]];
            next_line[i] = n0.getCommonNode(n1, line[i - 1]);
        }

        const n = nodes[next_line[0]];
        const first_below = line[0];
        @memcpy(line, next_line);
        for (0..n.nb) |i| {
            const l = n.links[i];
            if (l == next_line[1] or l == first_below) {
                continue;
            }
            next_line[0] = l;
            break;
        }

        row += 1;
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "middle = {d}\n", .{line[line.len - 1]}));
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
