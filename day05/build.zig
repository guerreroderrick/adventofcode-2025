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

const DB = struct {
    ranges: []Range,
    ids: []i64,

    const Self = @This();
    const Range = struct {
        min: i64,
        max: i64,
    };
    fn deinit(self: *Self, alloc: std.mem.Allocator) void {
        alloc.free(self.ranges);
        alloc.free(self.ids);
    }
    fn parseDb(alloc: std.mem.Allocator, input: []const u8) !DB {
        var idList = try std.ArrayList(i64).initCapacity(alloc, 1000);
        defer idList.deinit(alloc);
        var rangeList = try std.ArrayList(Range).initCapacity(alloc, 1000);
        defer rangeList.deinit(alloc);

        var iter = std.mem.splitAny(u8, input, "\n");
        var next = iter.next();
        while (next) |part| : (next = iter.next()) {
            if (part.len == 0 or part[0] == '\r') break;
            var rangeIter = std.mem.splitAny(u8, part, "-\r");
            var rangeNext = rangeIter.next();

            var rangeVal = rangeNext orelse return error.InvalidInput;
            const min = try std.fmt.parseInt(i64, rangeVal, 10);

            rangeNext = rangeIter.next();
            rangeVal = rangeNext orelse return error.invalidInput;
            const max = try std.fmt.parseInt(i64, rangeNext.?, 10);
            try rangeList.append(alloc, .{ .min = min, .max = max });
        }
        while (next) |part| : (next = iter.next()) {
            if (part.len == 0 or part[0] == '\r') continue;
            const slice = if (part[part.len - 1] == '\r') part[0 .. part.len - 1] else part;
            try idList.append(alloc, try std.fmt.parseInt(i64, slice, 10));
        }
        const ranges = try rangeList.toOwnedSlice(alloc);
        errdefer alloc.free(ranges);
        const ids = try idList.toOwnedSlice(alloc);
        errdefer alloc.free(ids);

        return @This(){
            .ranges = ranges,
            .ids = ids,
        };
    }
};

fn getFreshIds(alloc: std.mem.Allocator, db: DB, _: bool) ![]i64 {
    var freshIds = try std.ArrayList(i64).initCapacity(alloc, 1000);
    for (db.ids) |id| {
        var isFresh = false;
        for (db.ranges) |range| {
            if (range.min <= id and id <= range.max) {
                isFresh = true;
                break;
            }
        }
        if (isFresh) try freshIds.append(alloc, id);
    }
    return freshIds.toOwnedSlice(alloc);
}

fn runPart2For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    var db = try DB.parseDb(alloc, input);
    defer db.deinit(alloc);

    const RangeAsc = struct {
        fn rangeAsc(_: void, r1: DB.Range, r2: DB.Range) bool {
            return r1.min < r2.min;
        }
    };
    std.mem.sort(DB.Range, db.ranges, {}, RangeAsc.rangeAsc);

    var mergedRanges = try std.ArrayList(DB.Range).initCapacity(alloc, 50);
    defer mergedRanges.deinit(alloc);

    for (db.ranges) |range| {
        var isMerged = false;
        if (debug) std.debug.print("check: {any}\n", .{range});
        for (mergedRanges.items) |*merged| {
            if (range.min <= merged.max and range.max >= merged.min) {
                merged.* = .{
                    .min = @min(range.min, merged.min),
                    .max = @max(range.max, merged.max),
                };
                if (debug) std.debug.print("merge: {any} => {any}\n", .{ range, mergedRanges });
                isMerged = true;
                break;
            }
        }
        if (!isMerged) {
            try mergedRanges.append(alloc, range);
            if (debug) std.debug.print("append: {any} => {any}\n", .{ range, mergedRanges });
        }
    }
    if (debug) std.debug.print("{any}\n", .{mergedRanges.items});

    var sum: u64 = 0;
    for (mergedRanges.items) |range| {
        const rangeDiff: u64 = @intCast(range.max - range.min);
        sum += rangeDiff + 1;
    }
    return sum;
}
fn runPart1For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    var db = try DB.parseDb(alloc, input);
    defer db.deinit(alloc);

    const freshIds = try getFreshIds(alloc, db, debug);
    defer alloc.free(freshIds);

    return freshIds.len;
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

test "part 2 example should be 14" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = try runPart2For(alloc, example, false);
    try std.testing.expectEqual(14, part1);
}
test "part 1 should be 758" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part1 = try runPart1For(alloc, input, false);
    try std.testing.expectEqual(758, part1);
}
test "part 1 example should be 3" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = try runPart1For(alloc, example, true);
    try std.testing.expectEqual(3, part1);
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
