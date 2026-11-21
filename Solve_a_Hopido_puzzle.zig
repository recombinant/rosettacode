// https://rosettacode.org/wiki/Solve_a_Hopido_puzzle
// {{works with|Zig|0.17.1}}
// {{trans|Crow}}
const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const BitSet = std.DynamicBitSet;
const Io = std.Io;
const Writer = Io.Writer;

// This code is designed to run on well formed data.
// Any errors will cascade up the stack to main() but allocated resources
// may not all be freed in the event of an error.

pub fn main(init: std.process.Init) !void {
    const allocator: Allocator = init.gpa;
    const io: Io = init.io;
    // --------------------------------------------------- stdout
    var stdout_buffer: [4096]u8 = undefined;
    var stdout_file = Io.File.stdout().writer(io, &stdout_buffer);
    const stdout = &stdout_file.interface;
    // ----------------------------------------------------------

    try solve(allocator, "The task's board",
        \\. 0 0 . 0 0 .
        \\0 0 0 0 0 0 0
        \\0 0 0 0 0 0 0
        \\. 0 0 0 0 0 .
        \\. . 0 0 0 . .
        \\. . . 0 . . .
    , stdout);

    try solve(allocator, "The 10 x 10 square",
        \\0 0 0 0 0 0 0 0 0 0
        \\0 0 0 0 0 0 0 0 0 0
        \\0 0 0 0 0 0 0 0 0 0
        \\0 0 0 0 0 0 0 0 0 0
        \\0 0 0 0 0 0 0 0 0 0
        \\0 0 0 0 0 0 0 0 0 0
        \\0 0 0 0 0 0 0 0 0 0
        \\0 0 0 0 0 0 0 0 0 0
        \\0 0 0 0 0 0 0 0 0 0
        \\0 0 0 0 0 0 0 0 0 0
    , stdout);

    // ----------------------------------------------------------
    try stdout.flush();
}

/// Solve the task assuming well formed `board_text`.
fn solve(
    allocator: Allocator,
    name: []const u8,
    board_text: []const u8,
    w: *Writer,
) error{ OutOfMemory, WriteFailed }!void {
    // The may be (or not) a trailing '\n'. Account for any lack thereof.
    const n = std.mem.countScalar(u8, board_text, '\n') + @intFromBool(!std.mem.endsWith(u8, board_text, "\n"));

    const board_lines = try allocator.alloc([]const u8, n);
    defer allocator.free(board_lines);
    var it = std.mem.splitScalar(u8, board_text, '\n');
    for (board_lines) |*line|
        line.* = it.next().?;

    var b: Board = try .init(allocator, board_lines);
    defer b.deinit();
    try w.print("{s} ({}) tiles:\n", .{ name, b.total });

    for (board_lines) |line|
        try w.print("  {s}\n", .{line});
    const path = try b.solved();
    defer allocator.free(path);

    if (path.len == 0)
        try w.writeAll("No solution.\n")
    else {
        const text = try b.shown(path);
        defer b.allocator.free(text);
        try w.writeAll(text);
        try w.print("\nEvery tile once, each step a hop: {}\n", .{try b.isPath(path)});
    }
    try w.writeByte('\n');
}

fn hops() [8][2]isize {
    const hops_data: [8][2]isize = .{
        .{ -3, 0 },  .{ 3, 0 },  .{ 0, -3 }, .{ 0, 3 },
        .{ -2, -2 }, .{ -2, 2 }, .{ 2, -2 }, .{ 2, 2 },
    };
    return hops_data;
}

const Board = struct {
    allocator: Allocator,
    n_rows: usize,
    n_cols: usize,
    open: BitSet,
    near: []const Found,
    total: usize,

    const Found = []const usize; // found free in `open` and one hop away

    fn init(allocator: Allocator, lines: []const []const u8) error{OutOfMemory}!Board {
        // Assume that `lines` length is not zero.
        // Assume all `lines` are the same length i.e. not ragged.
        // Verify this in the Debug builds. Note that in other builds
        // ragged lines can sneak through.
        if (@import("builtin").mode == .debug) {
            std.debug.assert(lines.len != 0);
            const lengths = try allocator.alloc(usize, lines.len);
            defer allocator.free(lengths);
            for (lines, lengths) |line, *length| length.* = line.len;
            std.debug.assert(std.mem.min(usize, lengths) == std.mem.max(usize, lengths));
        }

        const n_rows = lines.len;
        const n_cols = std.mem.countScalar(u8, lines[0], ' ') + 1;

        var open: BitSet = try .initFull(allocator, n_rows * n_cols);
        errdefer open.deinit();
        var idx: usize = 0;
        for (lines) |line| {
            var it = std.mem.splitScalar(u8, line, ' ');
            while (it.next()) |ch| {
                if (ch[0] == '.')
                    open.unset(idx);
                idx += 1;
            }
        }
        var near: ArrayList(Found) = .empty;
        for (0..n_rows * n_cols) |s| {
            const r = s / n_cols;
            const c = s % n_cols;
            var found: ArrayList(usize) = .empty;
            for (hops()) |m| {
                // Convert a negative offset to its unsigned representation and wrap with +%
                const rr = r +% @as(usize, @bitCast(m[0]));
                // Large results from +% are rejected by the bounds check.
                if (rr >= n_rows)
                    continue;
                const cc = c +% @as(usize, @bitCast(m[1]));
                if (cc >= n_cols)
                    continue;
                const pos = rr * n_cols + cc;
                if (open.isSet(pos))
                    try found.append(allocator, pos);
            }
            try near.append(allocator, try found.toOwnedSlice(allocator));
        }
        return .{
            .allocator = allocator,
            .n_rows = n_rows,
            .n_cols = n_cols,
            .open = open, // transferring memory ownership
            .near = try near.toOwnedSlice(allocator),
            .total = open.count(),
        };
    }
    fn deinit(self: *Board) void {
        self.open.deinit();
        for (self.near) |found|
            self.allocator.free(found);
        self.allocator.free(self.near);
    }
    /// The board with each tile's place in the path.
    /// Caller owns returned slice memory.
    fn shown(b: *const Board, path: []const usize) error{ OutOfMemory, WriteFailed }![]const u8 {
        var place: []usize = try b.allocator.alloc(usize, b.n_rows * b.n_cols);
        defer b.allocator.free(place);
        @memset(place, 0);
        for (0..path.len) |i|
            place[path[i]] = i + 1;

        const width = std.math.log10_int(b.total) + 2;

        var lines: ArrayList([]const u8) = .empty;
        defer {
            for (lines.items) |line| b.allocator.free(line);
            lines.deinit(b.allocator);
        }
        var aw: Writer.Allocating = .init(b.allocator);
        defer aw.deinit();

        for (0..b.n_rows) |r| {
            var parts: ArrayList([]const u8) = .empty;
            defer {
                for (parts.items) |part| b.allocator.free(part);
                parts.deinit(b.allocator);
            }
            for (0..b.n_cols) |c| {
                aw.clearRetainingCapacity();
                const s = r * b.n_cols + c;
                if (b.open.isSet(s))
                    try aw.writer.printInt(place[s], 10, .lower, .{ .width = width })
                else
                    _ = try aw.writer.splatByte(' ', width);

                try parts.append(b.allocator, try b.allocator.dupe(u8, aw.written()));
            }
            const line = try std.mem.join(b.allocator, "", parts.items);
            defer b.allocator.free(line);
            try lines.append(b.allocator, try b.allocator.dupe(u8, std.mem.trimEnd(u8, line, " ")));
        }
        return try std.mem.join(b.allocator, "\n", lines.items);
    }
    /// How many free tiles a hop from s.
    fn onward(b: *const Board, seen: BitSet, s: usize) usize {
        var count: usize = 0;
        for (b.near[s]) |t|
            if (!seen.isSet(t)) {
                count += 1;
            };
        return count;
    }
    /// The free tiles a hop from here, in Warnsdorff's order.
    /// Caller owns returned slice memory.
    fn ranked(b: *const Board, seen: BitSet, here: usize) error{OutOfMemory}![]const usize {
        var weighed: ArrayList(usize) = .empty;
        for (b.near[here]) |s|
            if (!seen.isSet(s))
                try weighed.append(b.allocator, b.onward(seen, s) * b.open.capacity() + s);
        std.mem.sort(usize, weighed.items, {}, std.sort.asc(usize));
        for (weighed.items) |*ptr|
            ptr.* %= b.open.capacity();
        return try weighed.toOwnedSlice(b.allocator);
    }
    /// whether the tiles left can no longer all be reached from here: one with
    /// no way in, or two that could each only be the path's last
    fn stranded(b: *const Board, seen: BitSet, here: usize) bool {
        var lasts: usize = 0;
        var it = seen.iterator(.{ .kind = .unset });
        while (it.next()) |t| {
            if (b.open.isSet(t)) {
                var ways = b.onward(seen, t);
                if (std.mem.findScalar(usize, b.near[t], here) != null)
                    ways += 1;
                if (ways == 0)
                    return true;
                if (ways == 1)
                    lasts += 1;
            }
        }
        return (lasts > 1);
    }
    /// The path over every tile that goes on from path, or [] where none does.
    /// Caller owns returned slice memory.
    fn extended(b: *Board, seen: BitSet, path: []const usize) error{OutOfMemory}![]const usize {
        if (path.len == b.total)
            return try b.allocator.dupe(usize, path);
        const choices = try b.ranked(seen, path[path.len - 1]);
        defer b.allocator.free(choices);
        var i: usize = 0;
        while (i < choices.len) {
            const s = choices[i];
            var next = try seen.clone(b.allocator);
            defer next.deinit();
            next.set(s);

            if (!b.stranded(next, s)) {
                var path_ = try b.allocator.alloc(usize, path.len + 1);
                defer b.allocator.free(path_);
                @memcpy(path_[0..path.len], path);
                path_[path.len] = s;

                const found = try b.extended(next, path_);
                if (found.len > 0)
                    return found;
                b.allocator.free(found);
            }
            i += 1;
        }
        return b.allocator.alloc(usize, 0);
    }
    /// The first path found, the tiles tried as its start in order.
    /// Caller owns returned slice memory.
    fn solved(b: *Board) error{OutOfMemory}![]const usize {
        var it = b.open.iterator(.{});
        while (it.next()) |start| {
            var seen: BitSet = try .initEmpty(b.allocator, b.open.capacity());
            defer seen.deinit();
            seen.set(start);
            const path: []const usize = try b.extended(seen, &.{start});
            if (path.len > 0)
                return path;
            b.allocator.free(path);
        }
        return b.allocator.alloc(usize, 0);
    }
    /// every tile once, each step a hop
    fn isPath(b: *const Board, path: []const usize) error{OutOfMemory}!bool {
        if (path.len != b.total)
            return false;
        var seen: BitSet = try .initEmpty(b.allocator, b.open.capacity());
        defer seen.deinit();
        for (path) |s| {
            if (!b.open.isSet(s) or seen.isSet(s))
                return false;
            seen.set(s);
        }
        for (1..path.len) |i|
            if (std.mem.findScalar(usize, b.near[path[i - 1]], path[i]) == null) {
                return false;
            };
        return true;
    }
};
