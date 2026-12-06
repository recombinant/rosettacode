// https://rosettacode.org/wiki/Erdős-Nicolas_numbers
// {{works with|Zig|0.17.1}}
// {{trans|Crow}}
const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const AutoHashMap = std.AutoHashMap;
const Io = std.Io;

const Map = AutoHashMap(u64, u64);

pub fn main(init: std.process.Init) !void {
    const io: Io = init.io;
    const gpa: Allocator = init.gpa;

    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout_writer = &stdout_file_writer.interface;

    var found: Map = try calcErdosNicolas(gpa, 2_000_000);
    defer found.deinit();

    // Sort the keys for a more readable output.
    var keys: ArrayList(u64) = try .initCapacity(gpa, found.count());
    defer keys.deinit(gpa);
    var it = found.keyIterator();
    while (it.next()) |key| keys.appendAssumeCapacity(key.*);
    std.mem.sortUnstable(u64, keys.items, {}, std.sort.asc(u64));

    for (keys.items) |n| {
        const count = found.get(n) orelse unreachable;
        try stdout_writer.print(
            "{d:9} equals the sum of its first {} divisors\n",
            .{ n, count },
        );
    }
    try stdout_writer.flush();
}

// A divisor sieve: each d from 2 up is added to the running sum of every
// multiple of it, so a number's sum grows through its divisors in ascending
// order. A number whose sum equals it before its next proper divisor is added
// is an Erdős–Nicolas number (a perfect number reaches its own sum only with
// its last proper divisor). The search runs to two million, past the eighth;
// the ninth, 61,900,800, would need a sieve thirty times as long.
//
// each Erdős–Nicolas number up to `limit`, keyed to how many of its first
// divisors sum to it
fn calcErdosNicolas(allocator: Allocator, limit: u64) !Map {
    var total = try allocator.alloc(u64, limit + 1);
    defer allocator.free(total);
    @memset(total, 1);

    var count = try allocator.dupe(u64, total);
    defer allocator.free(count);

    var found: Map = .init(allocator);
    var d: u64 = 2;
    while (d + d <= limit) : (d += 1) {
        var n = d + d;
        while (n <= limit) : (n += d) {
            if (total[n] == n)
                try found.put(n, count[n]);
            total[n] += d;
            count[n] += 1;
        }
    }
    return found;
}
