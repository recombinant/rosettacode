// https://rosettacode.org/wiki/Break_OO_privacy
// {{works with|Zig|0.17.1}}
// Copied from rosettacode
const std = @import("std");
const print = std.debug.print;
const Allocator = std.mem.Allocator;

const Factory = struct {
    count: u32,
    allocator: Allocator,
    ref_count: u32,

    const Self = @This();

    pub fn create(allocator: Allocator) !*Self {
        const factory = try allocator.create(Self);
        factory.* = .{
            .count = 0,
            .allocator = allocator,
            .ref_count = 1,
        };
        return factory;
    }
    pub fn retain(self: *Self) *Self {
        self.ref_count += 1;
        return self;
    }
    pub fn release(self: *Self) void {
        self.ref_count -= 1;
        if (self.ref_count == 0)
            self.allocator.destroy(self);
    }
    pub fn getWidget(self: *Self) !Widget {
        return .create(self);
    }
    const State = enum { spawning, dying };
    fn incrementCount(self: *Self) void {
        self.count += 1;
        self.displayCount(.spawning);
    }
    fn decrementCount(self: *Self) void {
        self.count -= 1;
        self.displayCount(.dying);
    }
    fn displayCount(self: *const Self, state: State) void {
        print("Widget {t}. There {s} now {} Widget{s} instantiated.\n", .{
            state,
            if (self.count == 1) "is" else "are",
            self.count,
            if (self.count == 1) "" else "s",
        });
    }
};

const Widget = struct {
    parent: ?*Factory,

    const Self = @This();

    pub fn create(parent: *Factory) Self {
        _ = parent.retain(); // Increment parent's reference count
        parent.incrementCount();

        return .{ .parent = parent };
    }
    pub fn deinit(self: *Self) void {
        if (self.parent) |parent| {
            parent.decrementCount();
            parent.release();
            self.parent = null;
        }
    }
};

pub fn main(init: std.process.Init) !void {
    const allocator: Allocator = init.gpa;

    const factory = try Factory.create(allocator);
    defer factory.release();

    var widget1 = try factory.getWidget();
    var widget2 = try factory.getWidget();

    widget1.deinit();

    var widget3 = try factory.getWidget();
    widget3.deinit();
    widget2.deinit();
}
