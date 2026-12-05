// https://rosettacode.org/wiki/Cut_a_rectangle
// {{works with|Zig|0.17.1}}
// {{trans|Rust}}
const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;

pub fn main(init: std.process.Init) !void {
    const io: Io = init.io;
    const allocator: Allocator = init.gpa;

    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout_writer = &stdout_file_writer.interface;

    var t0: Io.Timestamp = .now(io, .real);

    try stdout_writer.writeAll("The number of cuts of an m x n rectangle:\n");
    for (1..11) |y|
        for (1..y + 1) |x|
            if (x & 1 == 0 or y & 1 == 0) {
                try stdout_writer.print("{} x {}: {}\n", .{ y, x, try countOnly(allocator, x, y) });
                try stdout_writer.flush();
            };

    std.log.info("processed in {f}", .{t0.untilNow(io, .real)});
}

fn cwalk(vis: [][]bool, w: usize, h: usize, y: usize, x: usize, d: usize) isize {
    if (x == 0 or y == 0 or x == w or y == h)
        return 1;

    vis[y][x] = true;
    vis[h - y][w - x] = true;

    var count: isize = 0;
    if (x != 0 and !vis[y][x - 1])
        count += cwalk(vis, w, h, y, x - 1, d | 1);

    if (d & 1 != 0 and x < w and !vis[y][x + 1])
        count += cwalk(vis, w, h, y, x + 1, d | 1);

    if (y != 0 and !vis[y - 1][x])
        count += cwalk(vis, w, h, y - 1, x, d | 2);

    if (d & 2 != 0 and y < h and !vis[y + 1][x])
        count += cwalk(vis, w, h, y + 1, x, d | 2);

    vis[y][x] = false;
    vis[h - y][w - x] = false;

    return count;
}

fn countOnly(allocator: Allocator, x: usize, y: usize) !isize {
    var w = x;
    var h = y;

    if ((h * w) & 1 != 0)
        return 0;
    if (h & 1 != 0)
        std.mem.swap(usize, &w, &h);

    // create a 2D array for variable `vis`
    var vis_ = try Matrix(bool).initFill(allocator, h + 1, w + 1, false);
    defer vis_.deinit(allocator);

    var vis = vis_.matrix;
    vis[h / 2][w / 2] = true;

    if (w & 1 != 0)
        vis[h / 2][w / 2 + 1] = true;

    var res: isize = undefined;
    if (w > 1) {
        var count = cwalk(vis, w, h, h / 2, w / 2 - 1, 1);
        res = 2 * count - 1;
        count = 0;
        if (w != h)
            count += cwalk(vis, w, h, h / 2 + 1, w / 2, if (w & 1 != 0) 3 else 2);
        res += 2 * count - @as(isize, if (w & 1 == 0) 1 else 0);
    } else {
        res = 1;
    }

    if (w == h)
        res = 2 * res + 2;

    return res;
}
/// Create a matrix (2D array) using only one allocation.
fn Matrix(T: type) type {
    return struct {
        matrix: [][]T, // the 2D array
        pool: []u8,
        const Self = @This();

        fn init(allocator: Allocator, m: usize, n: usize) !Self {
            var pool = try allocator.alloc(u8, m * @sizeOf([]T) + m * n * @sizeOf(T));

            var offset: usize = m * @sizeOf([]T);
            const matrix: [][]T = @alignCast(std.mem.bytesAsSlice([]T, pool[0..offset]));

            for (matrix) |*v| {
                v.* = @alignCast(std.mem.bytesAsSlice(T, pool[offset .. offset + n * @sizeOf(T)]));
                offset += n * @sizeOf(T);
            }
            return .{
                .matrix = matrix,
                .pool = pool,
            };
        }
        fn initFill(allocator: Allocator, m: usize, n: usize, fill: T) !Self {
            var result: Self = try init(allocator, m, n);

            const v: []T = @alignCast(std.mem.bytesAsSlice(T, result.pool[m * @sizeOf([]T) ..]));
            @memset(v, fill);

            return result;
        }
        fn deinit(self: Self, allocator: Allocator) void {
            allocator.free(self.pool);
        }
    };
}
