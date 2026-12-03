// https://rosettacode.org/wiki/Inventory_sequence
// {{works with|Zig|0.17.1}}
// {{trans|Java}}
const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const AutoHashMap = std.AutoHashMap;
const Io = std.Io;

pub fn main(init: std.process.Init) !void {
    const allocator: Allocator = init.gpa;
    const io: Io = init.io;

    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout = &stdout_file_writer.interface;

    const inventory_sequence = try createInventorySequence(allocator, 10_000);
    defer allocator.free(inventory_sequence);

    var thousands: usize = 1_000;
    try stdout.writeAll("The first 100 numbers of the inventory sequence:\n");
    for (inventory_sequence, 0..) |number, i| {
        if (i < 100)
            try stdout.print("{d:2}{c}", .{ number, @as(u8, if (i % 20 == 19) '\n' else ' ') })
        else if (i == 100)
            try stdout.writeByte('\n')
        else if (number >= thousands) {
            try stdout.print("The first element ≥ {d:5} is {d:5} at index {d:6}\n", .{ thousands, number, i });
            thousands += 1_000;
        }
    }

    try stdout.flush();
}
/// Caller owns returned slice memory
fn createInventorySequence(allocator: Allocator, max_term: usize) ![]usize {
    var term: usize = 0;
    var result: ArrayList(usize) = .empty;
    try result.append(allocator, term);

    var inventory: AutoHashMap(usize, usize) = .init(allocator);
    defer inventory.deinit();
    try inventory.put(0, 1);

    while (result.items.len == 0 or result.items[result.items.len - 1] < max_term) {
        const gop1 = try inventory.getOrPut(term);
        if (!gop1.found_existing)
            gop1.value_ptr.* = 0;
        const count = gop1.value_ptr.*;
        term = if (count == 0) 0 else term + 1;

        const gop2 = try inventory.getOrPut(count);
        if (gop2.found_existing)
            gop2.value_ptr.* += 1
        else
            gop2.value_ptr.* = 1;

        try result.append(allocator, count);
    }
    return result.toOwnedSlice(allocator);
}
