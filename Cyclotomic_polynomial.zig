//! https://rosettacode.org/wiki/Cyclotomic_polynomial
//! {{works with|Zig|0.17.1}}
//! {{trans|Java}}
const std = @import("std");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const Io = std.Io;
const Writer = Io.Writer;

pub fn main(init: std.process.Init) !void {
    const allocator: Allocator = init.gpa;
    const io: Io = init.io;
    // --------------------------------------------------- stdout
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file = Io.File.stdout().writer(io, &stdout_buffer);
    const stdout = &stdout_file.interface;
    // ----------------------------------------------------------
    try stdout.writeAll("Task 1: Cyclotomic polynomials for n <= 30:\n");
    for (1..31) |cp_index| {
        const cp = try cyclotomicPolynomial(allocator, cp_index);
        defer allocator.free(cp);
        try stdout.print("CP[{d:2}] = ", .{cp_index});
        try writeString(cp, stdout);
        try stdout.writeByte('\n');
    }
    try stdout.writeByte('\n');
    try stdout.flush();
    // ----------------------------------------------------------
    try stdout.writeAll("Task 2: Smallest cyclotomic polynomial with n or -n as a coefficient:\n");
    try stdout.writeAll("CP[1] has a coefficient with magnitude 1\n");
    var cp_index: usize = 2;
    for (2..11) |coefficient| {
        while (isPrime(cp_index) or !try hasHeight(allocator, cp_index, coefficient))
            cp_index += 1;

        try stdout.print("CP[{}] has a coefficient with magnitude {}\n", .{ cp_index, coefficient });
        try stdout.flush();
    }
}

// Return the Cyclotomic Polynomial of order 'cp_index' as an array of coefficients,
// where, for example, the polynomial 3x^2 - 1 is represented by the array [3, 0, -1].
fn cyclotomicPolynomial(allocator: Allocator, cp_index: u64) ![]i32 {
    const first_two: []const i32 = &.{ 1, -1 };
    if (cp_index == 1)
        return try allocator.dupe(i32, first_two);

    if (isPrime(cp_index)) {
        const result = try allocator.alloc(i32, cp_index);
        @memset(result, 1);
        return result;
    }
    const primes = try distinctPrimeFactors(allocator, cp_index);
    defer allocator.free(primes);

    var product: u64 = 1;
    var polynomial = try allocator.dupe(i32, first_two);

    for (primes) |prime| {
        const numerator: []const i32 = try substituteExponent(allocator, polynomial, prime);
        defer allocator.free(numerator);

        var tmp = try exactDivision(allocator, numerator, polynomial);
        std.mem.swap([]i32, &polynomial, &tmp);
        allocator.free(tmp); // free previous incarnation of polynomial

        product *= prime;
    }
    defer allocator.free(polynomial);
    return try substituteExponent(allocator, polynomial, cp_index / product);
}

// Return the Cyclotomic Polynomial obtained from 'polynomial' by replacing x
// with x^'exponent'.
fn substituteExponent(allocator: Allocator, polynomial: []i32, exponent: usize) ![]i32 {
    var result = try allocator.alloc(i32, exponent * (polynomial.len - 1) + 1);
    @memset(result, 0);

    var i = polynomial.len;
    while (i != 0) {
        i -= 1;
        result[i * exponent] = polynomial[i];
    }
    return result;
}

// Return the Cyclotomic Polynomial equal to 'dividend' / 'divisor'.
// The division is always exact.
fn exactDivision(allocator: Allocator, dividend: []const i32, divisor: []const i32) ![]i32 {
    std.debug.assert(dividend.len >= divisor.len);
    var result = try allocator.dupe(i32, dividend);
    defer allocator.free(result);

    for (0..dividend.len - divisor.len + 1) |i|
        if (result[i] != 0)
            for (1..divisor.len) |j| {
                result[i + j] -= divisor[j] * result[i];
            };
    return allocator.dupe(i32, result[0 .. result.len - divisor.len + 1]);
}

// Return whether Cyclotomic Polynomial of order 'cp_index'
// has a coefficient of equal magnitude to 'coefficient'.
fn hasHeight(allocator: Allocator, cp_index: usize, coefficient: usize) !bool {
    const polynomial = try cyclotomicPolynomial(allocator, cp_index);
    defer allocator.free(polynomial);

    var i: usize = 0;
    while (i <= (polynomial.len + 1) / 2) : (i += 1)
        if (@abs(polynomial[i]) == coefficient)
            return true;
    return false;
}

// Write a string representation of 'polynomial'.
fn writeString(polynomial: []const i32, w: *Writer) !void {
    for (polynomial, 0..) |p, i| {
        if (p == 0)
            continue;

        try w.writeAll(if (p < 0)
            (if (i == 0) "-" else " - ")
        else
            (if (i == 0) "" else " + "));

        const exponent = polynomial.len - 1 - i;
        if (exponent > 0 and @abs(p) > 1)
            try w.printInt(@abs(p), 10, .lower, .{});

        switch (std.math.order(exponent, 1)) {
            .gt => try w.print("x^{}", .{exponent}),
            .eq => try w.writeByte('x'),
            .lt => try w.print("{}", .{@abs(p)}),
        }
    }
}

// Return a list of the distinct prime factors of 'number'.
fn distinctPrimeFactors(allocator: Allocator, number_: u64) ![]u64 {
    var number = number_;
    var prime_factors: ArrayList(u64) = .empty;

    var divisor: u64 = 2;
    while (divisor * divisor <= number) : (divisor += 1) {
        if (number % divisor == 0)
            try prime_factors.append(allocator, divisor);
        while (number % divisor == 0)
            number /= divisor;
    }
    if (number > 1)
        try prime_factors.append(allocator, number);

    return prime_factors.toOwnedSlice(allocator);
}

fn isPrime(n: usize) bool {
    if (n < 2) return false;

    inline for ([3]usize{ 2, 3, 5 }) |p| if (n % p == 0) return n == p;

    const wheel = comptime [_]usize{ 4, 2, 4, 2, 4, 6, 2, 6 };

    var p: usize = 7;
    while (true)
        for (wheel) |w| {
            if (p * p > n) return true;
            if (n % p == 0) return false;
            p += w;
        };
}
