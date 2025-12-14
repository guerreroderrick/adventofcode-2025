const std = @import("std");

pub fn main() !void {
    const part1 = try runPart1();
    std.debug.print("part1: {d}\n", .{part1});

    var gpa = std.heap.DebugAllocator(.{}){};
    const alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part2Example = try runPart2For(example, false);
    std.debug.print("part2 example: {d}\n", .{part2Example});

    const part2 = try runPart2(alloc);
    std.debug.print("part2: {d}\n", .{part2});
}

fn runPart2(alloc: std.mem.Allocator) !u64 {
    const input = try getInput(alloc);
    defer alloc.free(input);

    return runPart2For(input, false);
}
fn runPart2For(map: []u8, debug: bool) !u64 {
    var gpa = std.heap.DebugAllocator(.{}){};
    const alloc = gpa.allocator();

    var rows = try getRows(alloc, map);
    defer {
        for (rows.items) |row| alloc.free(row);
        rows.deinit(alloc);
    }

    var accessibleRolls = try getAccessibleRollsFromRows(alloc, rows, debug);
    errdefer accessibleRolls.deinit(alloc);
    var count = accessibleRolls.items.len;
    var sum: u64 = count;
    if (debug) std.debug.print("count: {d} sum: {d}\n", .{ count, sum });
    while (count > 0) {
        for (accessibleRolls.items) |roll| {
            rows.items[roll.y][roll.x] = '.';
        }
        accessibleRolls.deinit(alloc);
        accessibleRolls = try getAccessibleRollsFromRows(alloc, rows, false);
        errdefer accessibleRolls.deinit(alloc);

        count = accessibleRolls.items.len;
        sum += count;
        if (debug) std.debug.print("count: {d} sum: {d}\n", .{ count, sum });
    }
    return sum;
}
fn runPart1() !u64 {
    var gpa = std.heap.DebugAllocator(.{}){};
    const alloc = gpa.allocator();
    const input = try getInput(alloc);
    defer alloc.free(input);

    const count = countAccessibleRolls(alloc, input, false);
    return count;
}

fn countAccessibleRolls(alloc: std.mem.Allocator, map: []u8, debug: bool) !u64 {
    var accessible = try getAccessibleRolls(alloc, map, debug);
    defer accessible.deinit(alloc);

    return accessible.items.len;
}
const XY = struct {
    x: usize,
    y: usize,
};
fn getRows(alloc: std.mem.Allocator, map: []u8) !std.ArrayList([]u8) {
    var rows = try std.ArrayList([]u8).initCapacity(alloc, 100);
    errdefer rows.deinit(alloc);

    var mapIter = std.mem.splitAny(u8, map, "\r\n");
    var next = mapIter.next();
    while (next) |part| : (next = mapIter.next()) {
        if (part.len == 0) continue;

        const copy = try alloc.alloc(u8, part.len);
        @memcpy(copy, part);
        try rows.append(alloc, copy);
    }
    return rows;
}
fn getAccessibleRolls(alloc: std.mem.Allocator, map: []u8, debug: bool) !std.ArrayList(XY) {
    var rows = try getRows(alloc, map);
    defer {
        // for (rows.items) |row| alloc.free(row.*);
        rows.deinit(alloc);
    }

    return getAccessibleRollsFromRows(alloc, rows, debug);
}
fn getAccessibleRollsFromRows(alloc: std.mem.Allocator, rows: std.ArrayList([]u8), debug: bool) !std.ArrayList(XY) {
    var y: usize = 0;
    var list = try std.ArrayList(XY).initCapacity(alloc, 100);
    errdefer list.deinit(alloc);

    while (y < rows.items.len) : (y += 1) {
        var x: usize = 0;
        while (x < rows.items[0].len) : (x += 1) {
            const c = rows.items[y][x];
            if (debug) std.debug.print("early: {d}x{d} {c}\n", .{ x, y, c });
            if (c != '@') {
                continue;
            }

            var count: usize = 0;
            var testY: i32 = @as(i32, @intCast(y)) - 1;
            while (testY <= y + 1) : (testY += 1) {
                if (count >= 4) break;
                if (testY < 0) continue;
                if (testY >= rows.items.len) continue;

                var testX: i32 = @as(i32, @intCast(x)) - 1;
                while (testX <= x + 1) : (testX += 1) {
                    if (testY == y and testX == x) continue;
                    if (count >= 4) break;
                    if (testX < 0) continue;
                    if (testX >= rows.items[0].len) continue;
                    const testC = rows.items[@intCast(testY)][@intCast(testX)];
                    if (testC == '@') {
                        count += 1;
                        if (debug) std.debug.print("test: {d}x{d} = {c}\n", .{ testX, testY, testC });
                    }
                }
            }

            if (debug) std.debug.print("c:{d}x{d} {d}\n", .{ x, y, count });
            if (count < 4) {
                try list.append(alloc, .{ .x = x, .y = y });
            }
        }
    }
    if (debug) std.debug.print("rows {d} x {d} => {d}\n", .{
        rows.items.len,
        rows.items[0].len,
        list.items.len,
    });
    return list;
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

test "part2 for example should be 43" {
    var gpa = std.heap.DebugAllocator(.{}){};
    const alloc = gpa.allocator();
    const example = try getExample(alloc);
    defer alloc.free(example);

    const part2 = runPart2For(example, false);
    try std.testing.expectEqual(43, part2);
}
test "part1 should be 1384" {
    const part1 = try runPart1();
    try std.testing.expectEqual(1384, part1);
}
test "example should be 13" {
    var gpa = std.heap.DebugAllocator(.{}){};
    const alloc = gpa.allocator();
    const example = try getExample(alloc);
    defer alloc.free(example);

    const count = countAccessibleRolls(alloc, example, false);
    try std.testing.expectEqual(13, count);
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
