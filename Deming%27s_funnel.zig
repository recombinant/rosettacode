// https://rosettacode.org/wiki/Deming%27s_funnel
// {{works with|Zig|0.17.1}}
// {{trans|Crow}}
const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const Io = std.Io;
const Writer = Io.Writer;

pub fn main(init: std.process.Init) !void {
    const io: Io = init.io;
    // arena to be reset repeatedly during program lifetime to clear allocations
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    const allocator: Allocator = arena.allocator();

    // -------------------------------------------- random number
    var prng: std.Random.DefaultPrng = .init(blk: {
        var seed: u64 = undefined;
        Io.random(io, std.mem.asBytes(&seed));
        break :blk seed;
    });
    const random = prng.random();

    // --------------------------------------------------- stdout
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout_writer = &stdout_file_writer.interface;

    // ----------------------------------------------------------
    const dxs: []const f64 = &.{ -0.533, 0.27, 0.859, -0.043, -0.205, -0.127, -0.071, 0.275, 1.251, -0.231, -0.401, 0.269, 0.491, 0.951, 1.15, 0.001, -0.382, 0.161, 0.915, 2.08, -2.337, 0.034, -0.126, 0.014, 0.709, 0.129, -1.093, -0.483, -1.193, 0.02, -0.051, 0.047, -0.095, 0.695, 0.34, -0.182, 0.287, 0.213, -0.423, -0.021, -0.134, 1.798, 0.021, -1.099, -0.361, 1.636, -1.134, 1.315, 0.201, 0.034, 0.097, -0.17, 0.054, -0.553, -0.024, -0.181, -0.7, -0.361, -0.789, 0.279, -0.174, -0.009, -0.323, -0.658, 0.348, -0.528, 0.881, 0.021, -0.853, 0.157, 0.648, 1.774, -1.043, 0.051, 0.021, 0.247, -0.31, 0.171, 0.0, 0.106, 0.024, -0.386, 0.962, 0.765, -0.125, -0.289, 0.521, 0.017, 0.281, -0.749, -0.149, -2.436, -0.909, 0.394, -0.113, -0.598, 0.443, -0.521, -0.799, 0.087 };
    const dys: []const f64 = &.{ 0.136, 0.717, 0.459, -0.225, 1.392, 0.385, 0.121, -0.395, 0.49, -0.682, -0.065, 0.242, -0.288, 0.658, 0.459, 0.0, 0.426, 0.205, -0.765, -2.188, -0.742, -0.01, 0.089, 0.208, 0.585, 0.633, -0.444, -0.351, -1.087, 0.199, 0.701, 0.096, -0.025, -0.868, 1.051, 0.157, 0.216, 0.162, 0.249, -0.007, 0.009, 0.508, -0.79, 0.723, 0.881, -0.508, 0.393, -0.226, 0.71, 0.038, -0.217, 0.831, 0.48, 0.407, 0.447, -0.295, 1.126, 0.38, 0.549, -0.445, -0.046, 0.428, -0.074, 0.217, -0.822, 0.491, 1.347, -0.141, 1.23, -0.044, 0.079, 0.219, 0.698, 0.275, 0.056, 0.031, 0.421, 0.064, 0.721, 0.104, -0.729, 0.65, -1.103, 0.154, -1.72, 0.051, -0.385, 0.477, 1.537, -0.901, 0.939, -0.411, 0.341, -0.411, 0.106, 0.224, -0.947, -1.424, -0.542, -1.032 };
    try experiments(allocator, dxs, dys, stdout_writer);

    _ = arena.reset(.retain_capacity);

    // ----------------------------------------------------------
    // stretch 1: fresh displacements, a normal radius and a uniform angle
    const N = 100;

    const radii: []f64 = try allocator.alloc(f64, N);
    for (radii) |*r| r.* = @abs(random.floatNorm(f64));

    const angles: []f64 = try allocator.alloc(f64, N);
    for (angles) |*a| a.* = random.float(f64) * 2 * std.math.pi - std.math.pi;

    const dx2s: []f64 = try allocator.alloc(f64, N);
    const dy2s: []f64 = try allocator.alloc(f64, N);

    for (radii, angles, dx2s, dy2s) |r, a, *x, *y| {
        x.* = r * @cos(a);
        y.* = r * @sin(a);
    }
    try stdout_writer.writeAll("Fresh data (seeded): radius from N(0, 1), angle uniform\n\n");
    try experiments(allocator, dx2s, dy2s, stdout_writer);

    _ = arena.reset(.retain_capacity);

    // ----------------------------------------------------------
    // stretch 2: the four scatter plots of the given data
    try stdout_writer.writeAll("Four scatter plots of the given data\n\n");
    try plotScatterPlots(allocator, dxs, dys, stdout_writer);

    _ = arena.reset(.retain_capacity);

    // ----------------------------------------------------------
    try stdout_writer.flush();
}

// Each rule is a function from the funnel's position and the drop's displacement
// to the funnel's next position; a run keeps where every marble lands. The
// 100 displacements of the Racket solution give the required table; stretch 1
// repeats it on fresh seeded draws (radius from a normal distribution, angle
// uniform), and stretch 2 draws the four scatter plots in characters.

/// rule 1: the funnel stays over the target
fn rule1(z: f64, d: f64) f64 {
    _ = z;
    _ = d;
    return 0.0;
}

/// rule 2: move the funnel by the miss, from where it is
fn rule2(z: f64, d: f64) f64 {
    return z - (z + d);
}

/// rule 3: back over the target, then move by the miss
fn rule3(z: f64, d: f64) f64 {
    return 0.0 - (z + d);
}

/// rule 4: the funnel goes where the marble landed
fn rule4(z: f64, d: f64) f64 {
    return z + d;
}

/// where the marbles land, one axis at a time
fn funnel(allocator: Allocator, ds: []const f64, rule: fn (f64, f64) f64) ![]const f64 {
    var z: f64 = 0.0;
    var landed: ArrayList(f64) = .empty;
    for (ds) |d| {
        try landed.append(allocator, z + d);
        z = rule(z, d);
    }
    return landed.toOwnedSlice(allocator);
}

fn experiment(allocator: Allocator, label: []const u8, dxs: []const f64, dys: []const f64, rule: fn (f64, f64) f64, w: *Writer) !void {
    const xs = try funnel(allocator, dxs, rule);
    const ys = try funnel(allocator, dys, rule);

    try w.writeAll(label);
    try w.print("Mean x, y    : {d:.4}, {d:.4}\n", .{ calcMean(xs), calcMean(ys) });
    try w.print("Std dev x, y : {d:.4}, {d:.4}\n", .{ calcStandardDeviation(xs), calcStandardDeviation(ys) });
    try w.writeByte('\n');
}
fn experiments(allocator: Allocator, dxs: []const f64, dys: []const f64, w: *Writer) !void {
    try experiment(allocator, "Rule 1:\n", dxs, dys, rule1, w);
    try experiment(allocator, "Rule 2:\n", dxs, dys, rule2, w);
    try experiment(allocator, "Rule 3:\n", dxs, dys, rule3, w);
    try experiment(allocator, "Rule 4:\n", dxs, dys, rule4, w);
}

/// a scatter plot in characters, -13 to 13 on each axis: a column a unit,
/// a row two units; + is the target, o a marble
fn plot(allocator: Allocator, label: []const u8, xs: []const f64, ys: []const f64) ![]const []const u8 {
    var grid: Grid(u8) = try .initFill(allocator, 14, 27, ' ');
    grid.rows[7][13] = '+';
    for (xs, ys) |x, y| {
        const col: isize = @trunc(@round(x) + 13);
        const row: isize = @trunc(@round((13 - y) / 2));
        if (col >= 0 and col < grid.n and row >= 0 and row < grid.m)
            grid.rows[@bitCast(row)][@bitCast(col)] = 'o';
    }
    const edge = "+" ++ @as([27]u8, @splat('-')) ++ "+";
    var lines: ArrayList([]const u8) = try .initCapacity(allocator, grid.m + 3);
    var label_line = try allocator.alloc(u8, grid.n + 2);
    @memset(label_line, ' ');
    @memcpy(label_line[0..label.len], label);
    lines.appendAssumeCapacity(label_line);
    lines.appendAssumeCapacity(try allocator.dupe(u8, edge));
    for (grid.rows) |row| {
        var a: Writer.Allocating = try .initCapacity(allocator, grid.n + 2);
        try a.writer.writeByte('|');
        try a.writer.writeAll(row);
        try a.writer.writeByte('|');
        lines.appendAssumeCapacity(try a.toOwnedSlice());
    }
    lines.appendAssumeCapacity(try allocator.dupe(u8, edge));
    return lines.toOwnedSlice(allocator);
}
fn createPanel(allocator: Allocator, label: []const u8, dxs: []const f64, dys: []const f64, rule: fn (f64, f64) f64) ![]const []const u8 {
    return try plot(allocator, label, try funnel(allocator, dxs, rule), try funnel(allocator, dys, rule));
}
fn plotSideBySide(allocator: Allocator, left: []const []const u8, right: []const []const u8, w: *Writer) !void {
    var a: Writer.Allocating = .init(allocator);
    for (left, right) |lhs, rhs| {
        a.clearRetainingCapacity();
        try a.writer.print("{s}    {s}\n", .{ lhs, rhs });
        try w.writeAll(std.mem.trimEnd(u8, a.written(), " "));
    }
}
fn plotScatterPlots(allocator: Allocator, dxs: []const f64, dys: []const f64, w: *Writer) !void {
    try plotSideBySide(
        allocator,
        try createPanel(allocator, "Rule 1", dxs, dys, rule1),
        try createPanel(allocator, "Rule 2", dxs, dys, rule2),
        w,
    );
    try w.writeByte('\n');
    try plotSideBySide(
        allocator,
        try createPanel(allocator, "Rule 3", dxs, dys, rule3),
        try createPanel(allocator, "Rule 4", dxs, dys, rule4),
        w,
    );
}

fn calcMean(series: []const f64) f64 {
    var sum: f64 = 0;
    for (series) |scalar| sum += scalar;
    return sum / @as(f64, @floatFromInt(series.len));
}
fn calcVariance(series: []const f64) f64 {
    const mean = calcMean(series);
    var sum: f64 = 0;
    for (series) |scalar| sum += (scalar - mean) * (scalar - mean);
    return sum / @as(f64, @floatFromInt(series.len));
}
fn calcStandardDeviation(series: []const f64) f64 {
    return @sqrt(calcVariance(series));
}

fn Grid(T: type) type {
    return struct {
        m: usize,
        n: usize,
        rows: [][]T,
        pool: []u8,
        const Self = @This();

        pub fn init(allocator: Allocator, m: usize, n: usize) !Self {
            var pool = try allocator.alloc(u8, m * @sizeOf([]T) + m * n * @sizeOf(T));

            var offset: usize = m * @sizeOf([]T);
            const rows: [][]T = @alignCast(std.mem.bytesAsSlice([]T, pool[0..offset]));

            for (rows) |*line| {
                line.* = @alignCast(std.mem.bytesAsSlice(T, pool[offset .. offset + n * @sizeOf(T)]));
                offset += n * @sizeOf(T);
            }
            return .{
                .m = m,
                .n = n,
                .rows = rows,
                .pool = pool,
            };
        }
        pub fn initFill(allocator: Allocator, m: usize, n: usize, fill: T) !Self {
            var result: Self = try init(allocator, m, n);

            const v: []T = @alignCast(std.mem.bytesAsSlice(T, result.pool[m * @sizeOf([]T) ..]));
            @memset(v, fill);

            return result;
        }
        // deinit() is not necessary because of arena allocator usage.
        pub fn deinit(self: Self, allocator: Allocator) void {
            allocator.free(self.pool);
        }
    };
}
