// https://rosettacode.org/wiki/Cheryl%27s_birthday
// {{works with|Zig|0.17.1}}
const std = @import("std");
const Io = std.Io;
const Writer = Io.Writer;

pub fn main(init: std.process.Init) !void {
    const io: Io = init.io;

    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout: *Writer = &stdout_file_writer.interface;

    var dates = [10]Date{
        .{ .month = .May, .day = 15 },
        .{ .month = .May, .day = 16 },
        .{ .month = .May, .day = 19 },
        .{ .month = .Jun, .day = 17 },
        .{ .month = .Jun, .day = 18 },
        .{ .month = .Jul, .day = 14 },
        .{ .month = .Jul, .day = 16 },
        .{ .month = .Aug, .day = 14 },
        .{ .month = .Aug, .day = 15 },
        .{ .month = .Aug, .day = 17 },
    };

    try printRemaining(&dates, stdout);
    // the month cannot have a unique day
    firstPass(&dates);

    try printRemaining(&dates, stdout);
    // the day must now be unique
    uniquePass("day", &dates);

    try printRemaining(&dates, stdout);
    // the month must now be unique
    uniquePass("month", &dates);

    try printAnswer(&dates, stdout);

    try stdout.flush();
}

const Month = enum { Jan, Feb, Mar, Apr, May, Jun, Jul, Aug, Sep, Oct, Nov, Dec };
const Date = struct {
    month: Month,
    day: u8,
    active: bool = true,
};

fn printRemaining(dates: []const Date, w: *Writer) !void {
    var c: usize = 0;
    for (dates) |date|
        if (date.active) {
            c += 1;
        };
    try w.print("{} remaining.\n", .{c});
}
fn printAnswer(dates: []const Date, w: *Writer) !void {
    for (dates) |date|
        if (date.active)
            try w.print("{t}, {}\n", .{ date.month, date.day });
}
/// The month cannot have a unique day
fn firstPass(dates: []Date) void {
    for (dates) |date1| {
        var c: usize = 0;
        for (dates) |date2|
            if (date1.day == date2.day) {
                c += 1;
            };
        if (c == 1)
            for (dates) |*date2| {
                if (!date2.active)
                    continue;
                if (date2.month == date1.month) {
                    date2.active = false;
                }
            };
    }
}
/// A field in the date structure must be unique.
/// `field_name` can be either "day" or "month".
fn uniquePass(comptime field_name: []const u8, dates: []Date) void {
    for (dates) |date1| {
        if (!date1.active)
            continue;
        var c: usize = 0;
        for (dates) |date2| {
            if (!date2.active)
                continue;
            if (@field(date2, field_name) == @field(date1, field_name)) {
                c += 1;
            }
        }
        if (c > 1)
            for (dates) |*date2| {
                if (!date2.active)
                    continue;
                if (@field(date2, field_name) == @field(date1, field_name)) {
                    date2.active = false;
                }
            };
    }
}
