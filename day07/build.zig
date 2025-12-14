const std = @import("std");

pub fn main() !void {
    var gpa = std.heap.DebugAllocator(.{}){};
    const alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part1 = try runPart1For(alloc, input, false);
    std.debug.print("part1: {d}\n", .{part1});

    const part2 = try runPart2For(alloc, input, false);
    std.debug.print("part2: {d}\n", .{part2});
}

fn runPart2For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    const Beam = struct {
        pos: u64,
        num: u64 = 1,
        fn move(self: @This(), dir: i32) @This() {
            const position: u64 = @intCast(@as(i32, @intCast(self.pos)) + dir);
            return .{ .pos = position, .num = self.num };
        }
        fn indexOfPosition(beams: []@This(), position: u64) ?usize {
            var i: usize = 0;
            while (i < beams.len) : (i += 1) if (beams[i].pos == position) return i;
            return null;
        }
    };
    const Beams = struct {
        container: std.ArrayList(Beam),
        fn deinit(self: *@This(), allocator: std.mem.Allocator) void {
            self.container.deinit(allocator);
        }
        fn initCapacity(allocator: std.mem.Allocator, size: usize) !@This() {
            return .{ .container = try std.ArrayList(Beam).initCapacity(allocator, size) };
        }
    };
    var beams = try Beams.initCapacity(alloc, 100);
    defer beams.deinit(alloc);

    var rowIter = std.mem.splitAny(u8, input, "\r\n");
    var rowNext = rowIter.next();
    while (rowNext) |row| : (rowNext = rowIter.next()) {
        if (row.len == 0) continue;

        if (debug) std.debug.print("{s} {any}\n", .{ row, beams });
        if (beams.container.items.len == 0) {
            const startIndex = std.mem.indexOf(u8, row, "S");
            const start = startIndex orelse return error.InvalidInput;
            try beams.container.append(alloc, .{ .pos = start });
            continue;
        }

        var removeBeams = try std.ArrayList(u64).initCapacity(alloc, 10);
        defer removeBeams.deinit(alloc);
        var newBeams = try std.ArrayList(Beam).initCapacity(alloc, 10);
        defer newBeams.deinit(alloc);

        for (beams.container.items) |beam| {
            if (row[beam.pos] == '^') {
                try removeBeams.append(alloc, beam.pos);

                try newBeams.append(alloc, beam.move(-1));
                try newBeams.append(alloc, beam.move(1));
            }
        }
        for (removeBeams.items) |beam| {
            const existingIndex = Beam.indexOfPosition(beams.container.items, beam);
            const existing = existingIndex orelse continue;
            _ = beams.container.swapRemove(existing);
        }
        for (newBeams.items) |beam| {
            const existingIndex = Beam.indexOfPosition(beams.container.items, beam.pos);
            if (existingIndex) |existing| {
                beams.container.items[existing].num += beam.num;
            } else {
                try beams.container.append(alloc, beam);
            }
        }
        var totalNum: u64 = 0;
        for (beams.container.items) |beam| totalNum += beam.num;
        if (debug) std.debug.print("\tadd:{any} remove:{any} totalNum:{d}\n", .{ newBeams, removeBeams, totalNum });
    }
    var totalNum: u64 = 0;
    for (beams.container.items) |beam| totalNum += beam.num;
    return totalNum;
}
fn runPart1For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    if (debug) std.debug.print("{any} {any}\n", .{ alloc.ptr, input.len });

    var beams = try std.ArrayList(u64).initCapacity(alloc, 100);
    defer beams.deinit(alloc);

    var rowIter = std.mem.splitAny(u8, input, "\r\n");
    var rowNext = rowIter.next();
    var numSplits: u64 = 0;
    while (rowNext) |row| : (rowNext = rowIter.next()) {
        if (row.len == 0) continue;

        if (debug) std.debug.print("{s} {any}\n", .{ row, beams });
        if (beams.items.len == 0) {
            const startIndex = std.mem.indexOf(u8, row, "S");
            const start = startIndex orelse return error.InvalidInput;
            try beams.append(alloc, start);
            continue;
        }

        var removeBeams = try std.ArrayList(u64).initCapacity(alloc, 10);
        defer removeBeams.deinit(alloc);
        var newBeams = try std.ArrayList(u64).initCapacity(alloc, 10);
        defer newBeams.deinit(alloc);

        for (beams.items) |beam| {
            if (row[beam] == '^') {
                try removeBeams.append(alloc, beam);
                try newBeams.append(alloc, beam - 1);
                try newBeams.append(alloc, beam + 1);
                numSplits += 1;
            }
        }
        for (removeBeams.items) |beam| {
            const existingIndex = std.mem.indexOfScalar(u64, beams.items, beam);
            const existing = existingIndex orelse continue;
            _ = beams.swapRemove(existing);
        }
        for (newBeams.items) |beam| {
            const existingIndex = std.mem.indexOfScalar(u64, beams.items, beam);
            if (existingIndex) |_| continue;
            try beams.append(alloc, beam);
        }
        if (debug) std.debug.print("\tadd:{any} remove:{any} numSplits:{d}\n", .{ newBeams, removeBeams, numSplits });
    }
    return numSplits;
}

fn getInputFrom(alloc: std.mem.Allocator, filename: []const u8) ![]u8 {
    var file = try std.fs.cwd().openFile(filename, .{});
    defer file.close();

    const content = try file.readToEndAlloc(alloc, std.math.maxInt(usize));
    return content;
}
fn getExample(alloc: std.mem.Allocator) ![]u8 {
    return getInputFrom(alloc, "example.txt");
}
fn getInput(alloc: std.mem.Allocator) ![]u8 {
    return getInputFrom(alloc, "input.txt");
}

test "part 2 example should be 40" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = try runPart2For(alloc, example, false);
    try std.testing.expectEqual(40, part1);
}
test "part 1 should be 1605" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part1 = try runPart1For(alloc, input, false);
    try std.testing.expectEqual(1605, part1);
}
test "part 1 example should be 21" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = try runPart1For(alloc, example, false);
    try std.testing.expectEqual(21, part1);
}

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const exe = b.addExecutable(.{
        .name = "main",
        .root_module = b.createModule(.{
            .root_source_file = b.path("build.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{},
        }),
    });

    b.installArtifact(exe);
    const run_step = b.step("run", "Run the app");
    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);

    run_cmd.step.dependOn(b.getInstallStep());

    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const exe_tests = b.addTest(.{
        .root_module = exe.root_module,
    });

    const run_exe_tests = b.addRunArtifact(exe_tests);

    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_exe_tests.step);
}
