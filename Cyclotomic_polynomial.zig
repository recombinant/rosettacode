//! https://rosettacode.org/wiki/Cyclotomic_polynomial
//! {{works with|Zig|0.17.1}}
//! {{trans|Crow}}
//!
//! The nth cyclotomic polynomial is the product of (x^d - 1)^mu(n/d) over the divisors
//! d of n. For n > 1 that is the product of (1 - x^d)^mu(n/d), worked out as a power
//! series: times (1 - x^d) is c[i] - c[i - d] from the top down, and over (1 - x^d)
//! is c[i] + c[i - d] from the bottom up, so no polynomial division is needed.
//! The search: Φ2n(x) = Φn(-x) for odd n, and Φn(x) = Φr(x^(n/r)) for r the product of
//! n's distinct primes, so Φn has the coefficient sizes of Φm, m the odd part of r, and
//! the first n with a coefficient of some size is odd and squarefree. Φp and Φpq have
//! only 0 and ±1 (Migotti, 1883), and Φ1 = x - 1 has 1, so the search for the larger
//! sizes computes only the n with three distinct odd primes or more, and of each only
//! the lower half of its coefficients (Φn for n > 1 reads the same both ways).
const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const AutoHashMap = std.AutoHashMap;
const Io = std.Io;
const Writer = Io.Writer;

pub fn main(init: std.process.Init) !void {
    const allocator: Allocator = init.gpa;
    const io: Io = init.io;
    // --------------------------------------------------- stdout
    var stdout_buffer: [4096]u8 = undefined;
    var stdout_file = Io.File.stdout().writer(io, &stdout_buffer);
    const stdout = &stdout_file.interface;
    // ----------------------------------------------------------

    try stdout.writeAll("The first 30 cyclotomic polynomials:\n");
    for (1..31) |n| {
        try stdout.print("CP[{d:2}] = ", .{n});

        const cs = try getCyclotomic(allocator, n);
        defer allocator.free(cs);
        try writePolynomial(cs, stdout);

        try stdout.writeByte('\n');
    }
    try stdout.writeByte('\n');
    // -------------------------
    // first(size): the smallest n whose polynomial has size or -size as a coefficient
    var first: AutoHashMap(usize, usize) = .init(allocator);
    defer first.deinit();
    try first.put(1, 1);

    const count_limit = 10;
    var n: usize = 3;
    while (first.count() < count_limit) : (n += 1) {
        const factors = try findPrimeFactors(allocator, n);
        defer allocator.free(factors);
        const distinct = try filterDistinct(allocator, factors);
        defer allocator.free(distinct);
        if (factors.len >= 3 and distinct.len == factors.len) {
            const series = try calcSeries(allocator, n, try calcTotient(allocator, n) / 2 + 1);
            defer allocator.free(series);
            for (series) |c| {
                const size = @abs(c);
                if (size > 1 and size <= 10 and !first.contains(size))
                    try first.put(size, n);
            }
        }
    }
    try stdout.writeAll("The smallest cyclotomic polynomial with n or -n as a coefficient:\n");
    for (1..count_limit + 1) |size|
        try stdout.print("{d:2}: CP[{?}]\n", .{ size, first.get(size) });

    // ----------------------------------------------------------
    try stdout.flush();
}

/// The primes dividing n, each as often as it divides.
/// Caller owns returned slice memory.
fn findPrimeFactors(allocator: Allocator, n_: usize) ![]usize {
    var n = n_;
    var found: ArrayList(usize) = .empty;
    var p: usize = 2;
    while (p * p <= n) {
        while (n % p == 0) {
            try found.append(allocator, p);
            n /= p;
        }
        p += 1;
    }
    if (n > 1)
        try found.append(allocator, n);
    return found.toOwnedSlice(allocator);
}

/// Caller owns returned slice memory.
fn filterDistinct(allocator: Allocator, primes: []const usize) ![]usize {
    var kept: ArrayList(usize) = .empty;
    defer kept.deinit(allocator);

    for (primes) |p|
        if (std.mem.findScalar(usize, kept.items, p) == null)
            try kept.append(allocator, p);
    return kept.toOwnedSlice(allocator);
}

/// The degree of the nth cyclotomic polynomial
fn calcTotient(allocator: Allocator, n: usize) !usize {
    const primes = try findPrimeFactors(allocator, n);
    defer allocator.free(primes);
    const distinct = try filterDistinct(allocator, primes);
    defer allocator.free(distinct);

    var phi = n;
    for (distinct) |p|
        phi = phi - phi / p;
    return phi;
}

/// The first `terms` coefficients of the nth cyclotomic polynomial, n > 1, the
/// constant first; mu(n/d) is 0 unless d is n over a product of distinct primes
/// Caller owns returned slice memory.
fn calcSeries(allocator: Allocator, n: usize, terms: usize) ![]i64 {
    var ds: ArrayList(usize) = .empty;
    defer ds.deinit(allocator);
    try ds.append(allocator, n);

    const Sign = enum { positive, negative };
    var signs: ArrayList(Sign) = .empty;
    defer signs.deinit(allocator);
    try signs.append(allocator, .positive);

    const factors = try findPrimeFactors(allocator, n);
    defer allocator.free(factors);
    const distinct = try filterDistinct(allocator, factors);
    defer allocator.free(distinct);
    for (distinct) |p| {
        const fewer = try allocator.alloc(usize, ds.items.len);
        defer allocator.free(fewer);
        for (fewer, ds.items) |*f, d|
            f.* = d / p;

        const flipped = try allocator.alloc(Sign, signs.items.len);
        defer allocator.free(flipped);
        for (flipped, signs.items) |*f, s|
            f.* = switch (s) {
                .positive => .negative,
                .negative => .positive,
            };

        try ds.appendSlice(allocator, fewer);
        try signs.appendSlice(allocator, flipped);
    }
    var c = try allocator.alloc(i64, terms);
    @memset(c, 0);
    c[0] = 1;
    for (ds.items, signs.items) |d, s| {
        switch (s) {
            .positive => {
                // times (1 - x^d)
                var i = terms - 1;
                while (i >= d) {
                    c[i] = c[i] - c[i - d];
                    i -= 1;
                }
            },
            .negative => {
                // (1 - x^d), that is times 1 + x^d + x^2d + ...
                if (terms > d)
                    for (d..terms) |i| {
                        c[i] += c[i - d];
                    };
            },
        }
    }
    return c;
}

/// Every coefficient of the nth cyclotomic polynomial, the constant first.
/// Caller owns returned slice memory.
fn getCyclotomic(allocator: Allocator, n: usize) ![]const i64 {
    if (n == 1) return allocator.dupe(i64, &.{ -1, 1 });
    return calcSeries(allocator, n, try calcTotient(allocator, n) + 1);
}

/// One term of a polynomial, with the sign before it.
/// Caller owns returned slice memory.
fn writeTerm(c: i64, k: usize, first: bool, w: *Writer) !void {
    // sign
    const sign: []const u8 = switch (std.math.order(c, 0)) {
        .lt => if (first) "-" else " - ",
        .eq, .gt => if (first) "" else " + ",
    };
    try w.writeAll(sign);

    // size
    if (@abs(c) != 1 or k == 0) try w.printInt(@abs(c), 10, .lower, .{});

    // power
    if (k == 1)
        try w.writeByte('x')
    else if (k > 1)
        try w.print("x^{}", .{k});
}

/// A polynomial, the highest power first.
fn writePolynomial(cs: []const i64, w: *Writer) !void {
    var first: bool = true;
    var k = cs.len;
    while (k != 0) {
        k -= 1;
        if (cs[k] != 0) {
            try writeTerm(cs[k], k, first, w);
            first = false;
        }
    }
}

const testing = std.testing;

test findPrimeFactors {
    const factors1 = try findPrimeFactors(testing.allocator, 1);
    defer testing.allocator.free(factors1);
    const expected1 = &[_]usize{};
    try testing.expectEqualSlices(usize, expected1, factors1);

    const factors2 = try findPrimeFactors(testing.allocator, 2);
    defer testing.allocator.free(factors2);
    const expected2 = &[_]usize{2};
    try testing.expectEqualSlices(usize, expected2, factors2);

    const factors30 = try findPrimeFactors(testing.allocator, 30);
    defer testing.allocator.free(factors30);
    const expected30 = &[_]usize{ 2, 3, 5 };
    try testing.expectEqualSlices(usize, expected30, factors30);

    const factors54 = try findPrimeFactors(testing.allocator, 54);
    defer testing.allocator.free(factors54);
    const expected54 = &[_]usize{ 2, 3, 3, 3 };
    try testing.expectEqualSlices(usize, expected54, factors54);

    const factorsN = try findPrimeFactors(testing.allocator, 2 * 2 * 3 * 5 * 5 * 7 * 11 * 13 * 17 * 29);
    defer testing.allocator.free(factorsN);
    const expectedN = &[_]usize{ 2, 2, 3, 5, 5, 7, 11, 13, 17, 29 };
    try testing.expectEqualSlices(usize, expectedN, factorsN);
}

test filterDistinct {
    const distinct1 = try filterDistinct(testing.allocator, &[_]usize{});
    defer testing.allocator.free(distinct1);
    const expected1 = &[_]usize{};
    try testing.expectEqualSlices(usize, expected1, distinct1);

    const distinct2 = try filterDistinct(testing.allocator, &[_]usize{2});
    defer testing.allocator.free(distinct2);
    const expected2 = &[_]usize{2};
    try testing.expectEqualSlices(usize, expected2, distinct2);

    const distinct30 = try filterDistinct(testing.allocator, &[_]usize{ 2, 3, 5 });
    defer testing.allocator.free(distinct30);
    const expected30 = &[_]usize{ 2, 3, 5 };
    try testing.expectEqualSlices(usize, expected30, distinct30);

    const distinct54 = try filterDistinct(testing.allocator, &[_]usize{ 2, 3, 3, 3 });
    defer testing.allocator.free(distinct54);
    const expected54 = &[_]usize{ 2, 3 };
    try testing.expectEqualSlices(usize, expected54, distinct54);

    const distinctN = try filterDistinct(testing.allocator, &[_]usize{ 2, 2, 3, 5, 5, 7, 11, 13, 17, 29 });
    defer testing.allocator.free(distinctN);
    const expectedN = &[_]usize{ 2, 3, 5, 7, 11, 13, 17, 29 };
    try testing.expectEqualSlices(usize, expectedN, distinctN);
}

test calcTotient {
    try testing.expectEqual(1, calcTotient(testing.allocator, 1));
    try testing.expectEqual(4, calcTotient(testing.allocator, 12));
    try testing.expectEqual(40, calcTotient(testing.allocator, 100));
}
