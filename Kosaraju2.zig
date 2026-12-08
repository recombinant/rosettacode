// https://rosettacode.org/wiki/Kosaraju
// {{works with|Zig|0.17.1}}
// {{trans|Crow}}
const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const Io = std.Io;
const Writer = Io.Writer;

pub fn main(init: std.process.Init) !void {
    const gpa: Allocator = init.gpa;
    const io: Io = init.io;

    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout_writer = &stdout_file_writer.interface;
    {
        // the task's graph: an edge from sources[i] to targets[i]
        const sources: []const u16 = &.{ 0, 1, 2, 3, 3, 3, 4, 4, 5, 5, 6, 7, 7, 7 };
        const targets: []const u16 = &.{ 1, 2, 0, 1, 2, 4, 3, 5, 2, 6, 5, 4, 6, 7 };
        const g = try getAdjacency(gpa, 8, sources, targets);
        const component: []const u16 = try solveKosaraju(gpa, g);

        try stdout_writer.print("The component of each node 0 to 7: {any}\n", .{component});

        const numbers = try gpa.alloc([]const u8, 8);
        for (numbers, 0..) |*number, u| {
            var w: Writer.Allocating = .init(gpa);
            try w.writer.printInt(u, 10, .lower, .{});
            number.* = try w.toOwnedSlice();
        }

        const grouped = try getGrouped(gpa, component, numbers);
        try stdout_writer.print("The components: {s}\n", .{grouped});

        // cleanup
        gpa.free(grouped);
        for (numbers) |number| gpa.free(number);
        gpa.free(numbers);
        gpa.free(component);
        for (g) |out| gpa.free(out);
        gpa.free(g);
    }
    try stdout_writer.writeByte('\n');
    {
        // the graph of Wikipedia's "Strongly connected component" picture, nodes a to h
        const letters: []const []const u8 = &.{ "a", "b", "c", "d", "e", "f", "g", "h" };
        const sources: []const u16 = &.{ 0, 1, 1, 1, 2, 2, 3, 3, 4, 4, 5, 6, 7, 7 };
        const targets: []const u16 = &.{ 1, 2, 4, 5, 3, 6, 2, 7, 0, 5, 6, 5, 3, 6 };
        const g = try getAdjacency(gpa, 8, sources, targets);
        const pictured: []const u16 = try solveKosaraju(gpa, g);

        try stdout_writer.writeAll("Wikipedia\'s picture of strongly connected components, nodes a to h:\n");
        const grouped = try getGrouped(gpa, pictured, letters);
        try stdout_writer.print("The components: {s}\n", .{grouped});

        // cleanup
        gpa.free(grouped);
        gpa.free(pictured);
        for (g) |out| gpa.free(out);
        gpa.free(g);
    }
    try stdout_writer.flush();
}

// Two depth-first searches, each with a stack of its own: the first lists the
// nodes in the order their searches finish, the second walks the transposed
// graph from each node in the reverse of that order, and everything it reaches
// that no earlier walk did is that node's component (named by the node, as the
// Python entry names them).

/// each node's successors, from an edge list given as two lists
fn getAdjacency(allocator: Allocator, n: usize, sources: []const u16, targets: []const u16) ![]const []const u16 {
    std.debug.assert(sources.len == targets.len);

    const g: [][]u16 = try allocator.alloc([]u16, n);

    for (g, 0..) |*g_, u| {
        var outs: ArrayList(u16) = .empty;
        for (sources, targets) |source, target|
            if (source == u)
                try outs.append(allocator, target);

        g_.* = try outs.toOwnedSlice(allocator);
    }
    return g;
}
fn getTransposed(allocator: Allocator, g: []const []const u16) ![]const []const u16 {
    const t = try allocator.alloc([]u16, g.len);
    for (t, 0..) |*t_, v| {
        var ins: ArrayList(u16) = .empty;
        for (g, 0..) |slice, u|
            if (std.mem.findScalar(u16, slice, @truncate(v)) != null)
                try ins.append(allocator, @truncate(u));
        t_.* = try ins.toOwnedSlice(allocator);
    }
    return t;
}
/// the nodes in the order their depth-first searches finish
fn getFinishingOrder(allocator: Allocator, g: []const []const u16) ![]u16 {
    const visited = try allocator.alloc(bool, g.len);
    defer allocator.free(visited);
    @memset(visited, false);

    const next_edge = try allocator.alloc(u16, g.len);
    defer allocator.free(next_edge);
    @memset(next_edge, 0);

    var order: ArrayList(u16) = .empty;
    var stack: ArrayList(u16) = .empty;
    defer stack.deinit(allocator);

    for (0..g.len) |root| {
        if (!visited[root]) {
            visited[root] = true;
            stack.clearRetainingCapacity();
            try stack.append(allocator, @truncate(root));
            while (stack.pop()) |u| {
                if (next_edge[u] < g[u].len) {
                    try stack.append(allocator, u);
                    const v = g[u][next_edge[u]];
                    next_edge[u] += 1;
                    if (!visited[v]) {
                        visited[v] = true;
                        try stack.append(allocator, v);
                    }
                } else {
                    try order.append(allocator, u);
                }
            }
        }
    }
    return order.toOwnedSlice(allocator);
}
/// each node's strongly connected component, named by its first node in the
/// reversed finishing order
fn solveKosaraju(allocator: Allocator, g: []const []const u16) ![]u16 {
    const t = try getTransposed(allocator, g);
    defer {
        for (t) |ins| allocator.free(ins);
        allocator.free(t);
    }

    const component_ = try allocator.alloc(?u16, g.len);
    defer allocator.free(component_);
    @memset(component_, null);

    var stack: ArrayList(u16) = .empty;
    defer stack.deinit(allocator);

    const finishing_order = try getFinishingOrder(allocator, g);
    defer allocator.free(finishing_order);
    std.mem.reverse(u16, finishing_order);

    for (finishing_order) |root| {
        if (component_[root] == null) {
            component_[root] = root;
            stack.clearRetainingCapacity();
            try stack.append(allocator, root);
            while (stack.pop()) |u|
                for (t[u]) |v| {
                    if (component_[v] == null) {
                        component_[v] = root;
                        try stack.append(allocator, v);
                    }
                };
        }
    }
    // convert []?u16 to []u16 for return
    const component = try allocator.alloc(u16, component_.len);
    for (component, component_) |*dest, source|
        dest.* = source.?;

    return component;
}
/// the components, each as its nodes' names, in the order of their names
fn getGrouped(allocator: Allocator, components: []const u16, names: []const []const u8) ![]const u8 {
    std.debug.assert(components.len == names.len);

    var groups: ArrayList([]const u8) = .empty;
    defer {
        for (groups.items) |group| allocator.free(group);
        groups.deinit(allocator);
    }
    for (components, 0..) |component1, root| {
        if (component1 == root) {
            var members: ArrayList([]const u8) = .empty;
            defer members.deinit(allocator);

            for (components, names) |component2, name|
                if (component2 == root)
                    try members.append(allocator, name);
            const listed = try std.mem.join(allocator, ", ", members.items);
            defer allocator.free(listed);

            var group: Writer.Allocating = try .initCapacity(allocator, listed.len + 2);
            try group.writer.print("{{{s}}}", .{listed});
            try groups.append(allocator, try group.toOwnedSlice());
        }
    }
    return try std.mem.join(allocator, ", ", groups.items);
}
