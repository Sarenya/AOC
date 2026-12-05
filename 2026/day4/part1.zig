const std = @import("std");

// zig 0.17.1
//
// zig run -O ReleaseFast part1.zig < input.txt

fn go(input: *std.Io.Reader, io: std.Io) !void {
    var required_instructions: usize = 0;

    const zeroes: @Vector(8, u8) = @splat(0);
    const ones: @Vector(8, u8) = @splat(0xFF);

    while (try input.takeDelimiter('\n')) |corrupted| {
        var barcode: [8]u8 = @splat('?');

        @memcpy(barcode[0..corrupted.len], corrupted);

        const barcode_vec = @as(@Vector(8, u8), barcode);

        const presents = barcode_vec != @as(@Vector(8, u8), @splat('?'));

        var best: u8 = 8;

        var candidate: [8]u8 = @splat(0);

        const mask: u64 = @bitCast(@select(u8, presents, ones, zeroes));

        // brute force :'(
        check(@as(u64, @bitCast(barcode)) & mask, mask, barcode, &candidate, &best, 0);

        required_instructions += best;
    }

    var print_buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(io, try std.mem.print(&print_buffer, "required instructions = {d}\n", .{required_instructions}));
}

inline fn check(barcode: u64, mask: u64, corrupted: [8]u8, candidate: *[8]u8, best: *u8, comptime index: u8) void {
    if (index == 8) {
        if (barcode == (@as(u64, @bitCast(candidate.*)) & mask)) {
            const candidate_length = getPatternLength(candidate.*);
            if (candidate_length < best.*) {
                best.* = candidate_length;
            }
        }
        return;
    }

    if (corrupted[index] != '?') {
        candidate[index] = corrupted[index];
        check(barcode, mask, corrupted, candidate, best, index + 1);
        return;
    }

    const colors = [_]u8{ 'r', 'o', 'y', 'g', 'b', 'v' };

    for (0..colors.len) |i| {
        candidate[index] = colors[i];
        check(barcode, mask, corrupted, candidate, best, index + 1);
    }
}

fn getPatternLength(candidate: [8]u8) u8 {
    loop: for (1..8) |size| {
        const part = candidate[0..size];

        for (size..candidate.len) |i| {
            if (candidate[i] != part[i % size]) {
                continue :loop;
            }
        }
        return @as(u8, @truncate(size));
    }
    return 8;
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

    std.debug.print("time : {d}ms\n", .{before.durationTo(std.Io.Clock.real.now(init.io)).toMilliseconds()});

    if (file) |f| {
        f.close(init.io);
    }
}
