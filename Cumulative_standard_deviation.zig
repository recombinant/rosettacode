// https://rosettacode.org/wiki/Cumulative_standard_deviation
// {{works with|Zig|0.17.1}}
const std = @import("std");
const Io = std.Io;

pub fn main(init: std.process.Init) !void {
    const io: Io = init.io;

    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout_writer = &stdout_file_writer.interface;

    const data: []const u16 = &.{ 2, 4, 4, 4, 5, 5, 7, 9 };
    var accum: Accumulator = .{};
    for (data) |d|
        try stdout_writer.print("Running stdev:  {d:.4}\n", .{accum.sd(d)});

    try stdout_writer.flush();
}

const Accumulator = struct {
    sum: f32 = 0.0,
    sum_sq: f32 = 0.0,
    n: f32 = 0.0,

    fn sd(self: *Accumulator, x: f32) f32 {
        self.sum += x;
        self.sum_sq += x * x;
        self.n += 1.0;
        const sum, const sum_sq, const n = .{ self.sum, self.sum_sq, self.n };
        return @sqrt(sum_sq / n - sum * sum / (n * n));
    }
};
