// https://rosettacode.org/wiki/Farey_sequence
// {{works with|Zig|0.17.1}}
// {{trans|C++}}
const std = @import("std");
const Io = std.Io;
const Writer = Io.Writer;

pub fn main(init: std.process.Init) !void {
    const io: Io = init.io;

    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout_writer = &stdout_file_writer.interface;

    try stdout_writer.writeAll("The Farey sequences of orders 1 to 11:\n");
    for (1..12) |n| {
        var seq: FareySequence = .init(@truncate(n));
        try stdout_writer.print("F{}: {f}", .{ n, seq.next().? });
        while (seq.next()) |value|
            try stdout_writer.print(" {f}", .{value});
        try stdout_writer.writeByte('\n');
    }

    try stdout_writer.writeAll("The number of fractions in the Farey sequences of orders 100 to 1,000:\n");
    var n: u32 = 100;
    while (n <= 1000) : (n += 100) {
        var count: u32 = 0;
        var seq: FareySequence = .init(n);
        while (seq.next()) |_|
            count += 1;
        try stdout_writer.print("F{}: {} items\n", .{ n, count });
    }

    try stdout_writer.flush();
}

const Fraction = struct {
    numerator: u32,
    denominator: u32,

    pub fn format(self: Fraction, w: *Writer) !void {
        try w.print("{}/{}", .{ self.numerator, self.denominator });
    }
};
const FareySequence = struct {
    n_: u32,
    a_: u32,
    b_: u32,
    c_: u32,
    d_: u32,
    fn init(n: u32) FareySequence {
        return .{
            .n_ = n,
            .a_ = 0,
            .b_ = 1,
            .c_ = 1,
            .d_ = n,
        };
    }
    fn next(self: *FareySequence) ?Fraction {
        if (self.a_ > self.n_)
            return null;

        // See https://en.wikipedia.org/wiki/Farey_sequence#Next_term
        const result: Fraction = .{ .numerator = self.a_, .denominator = self.b_ };
        const k = (self.n_ + self.b_) / self.d_;
        const next_c = k * self.c_ - self.a_;
        const next_d = k * self.d_ - self.b_;
        self.a_ = self.c_;
        self.b_ = self.d_;
        self.c_ = next_c;
        self.d_ = next_d;
        return result;
    }
};
