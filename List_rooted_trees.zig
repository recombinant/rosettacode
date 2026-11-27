// https://rosettacode.org/wiki/List_rooted_trees
// {{works with|Zig|0.17.1}}
// {{trans|Java}}
const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const Io = std.Io;
const Writer = Io.Writer;

pub fn main(init: std.process.Init) !void {
    const allocator: Allocator = init.gpa;
    const io: Io = init.io;
    // -------------------------------- n (checking command line)
    const arena: std.mem.Allocator = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const n = blk: {
        const default = 5;
        if (args.len > 1) {
            const n = std.fmt.parseInt(usize, args[1], 10) catch break :blk default;
            if (n > 0 and n < 13)
                break :blk n;
        }
        break :blk default;
    };
    // --------------------------------------------------- stdout
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout = &stdout_file_writer.interface;
    // ----------------------------------------------------------
    var trees: ListRootedTrees = .init(allocator);
    defer trees.deinit();

    try trees.displayTrees(n, stdout);
    // ----------------------------------------------------------
    try stdout.flush();
}

const ListRootedTrees = struct {
    const Self = @This();

    allocator: Allocator,
    tree_list: ArrayList(u32) = .empty,
    offset: [32]usize = [1]usize{0} ++ [1]usize{1} ++ @as([30]usize, @splat(0)),

    fn init(allocator: Allocator) Self {
        return .{
            .allocator = allocator,
        };
    }
    fn deinit(self: *Self) void {
        self.tree_list.deinit(self.allocator);
    }
    fn append(self: *Self, t: u32) !void {
        try self.tree_list.append(self.allocator, @as(u32, 1) | (t << 1));
    }
    fn showItem(t_: u32, l: usize, w: *Writer) !void {
        var t = t_;
        for (0..l) |_| {
            try w.writeByte(if (t % 2 == 1) '(' else ')');
            t >>= 1;
        }
    }
    fn listTrees(self: *Self, n: usize, w: *Writer) !void {
        for (self.offset[n]..self.offset[n + 1]) |i| {
            try showItem(self.tree_list.items[i], n * 2, w);
            try w.writeByte('\n');
        }
    }
    fn assemble(self: *Self, n: usize, t: u32, sl: usize, pos: usize, rem: usize) !void {
        if (rem == 0) {
            try self.append(t);
            return;
        }
        var pp = pos;
        var ss = sl;

        if (sl > rem) {
            ss = rem;
            pp = self.offset[ss];
        } else if (pp >= self.offset[ss + 1]) {
            ss -= 1;
            if (ss == 0)
                return;

            pp = self.offset[ss];
        }
        try self.assemble(n, t << @intCast(2 * ss) | self.tree_list.items[pp], ss, pp, rem - ss);
        try self.assemble(n, t, ss, pp + 1, rem);
    }
    fn makeTrees(self: *Self, n: usize) !void {
        if (self.offset[n + 1] != 0)
            return;

        if (n > 0)
            try self.makeTrees(n - 1);

        try self.assemble(n, 0, n - 1, self.offset[n - 1], n - 1);
        self.offset[n + 1] = self.tree_list.items.len;
    }
    fn displayTrees(self: *Self, n: usize, w: *Writer) !void {
        if (n < 1 or n > 12)
            return error.OutOfRange;

        try self.append(0);

        try self.makeTrees(n);
        try w.print("Number of {}-trees: {}\n", .{ n, self.offset[n + 1] - self.offset[n] });
        try self.listTrees(n, w);
    }
};

const testing = std.testing;

test ListRootedTrees {
    var a: Writer.Allocating = .init(testing.allocator);
    defer a.deinit();

    var trees: ListRootedTrees = .init(testing.allocator);
    defer trees.deinit();

    try trees.displayTrees(5, &a.writer);

    try testing.expectEqualSlices(u8,
        \\Number of 5-trees: 9
        \\((((()))))
        \\(((()())))
        \\((()(())))
        \\((()()()))
        \\(()((())))
        \\(()(()()))
        \\((())(()))
        \\(()()(()))
        \\(()()()())
        \\
    , a.written());
}
