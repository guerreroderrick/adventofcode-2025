const std = @import("std");

pub fn main() !void {
    const numZeros = try runPart1();
    std.debug.print("part1: Found {d} zeros.\n", .{numZeros});

    // 6836 too high
    // 6634 too low
    const numZeroPasses = try runPart2();
    std.debug.print("part2: Found {d} zero passes.\n", .{numZeroPasses});
}

fn runPart2() !usize {
    var gpa = std.heap.DebugAllocator(.{}){};
    var allocator = gpa.allocator();

    var file = try std.fs.cwd().openFile("src/input.txt", .{});
    defer file.close();

    const content = try file.readToEndAlloc(allocator, std.math.maxInt(usize));
    defer allocator.free(content);

    const example = try readSequence(allocator, content);
    defer allocator.free(example);

    const numZeros = countZeroPasses(example, false);
    return numZeros;
}

fn runPart1() !usize {
    var gpa = std.heap.DebugAllocator(.{}){};
    var allocator = gpa.allocator();

    var file = try std.fs.cwd().openFile("src/input.txt", .{});
    defer file.close();

    const content = try file.readToEndAlloc(allocator, std.math.maxInt(usize));
    defer allocator.free(content);

    const example = try readSequence(allocator, content);
    defer allocator.free(example);

    const numZeros = countZeros(example, false);
    return numZeros;
}

fn countZeroPasses(rotations: []Rotation, debug: bool) usize {
    var dial: i32 = 50;
    var zeros: usize = 0;
    for (rotations) |r| {
        const before = dial;
        const increment = rotate(dial, r);
        dial = increment.result;
        const passes = increment.passes;

        const dir: u8 = if (r.left != 0) 'L' else 'R';
        const num = @max(r.left, r.right);
        zeros += @abs(passes);
        if (debug) {
            std.debug.print("{d} -> {c}{d} -> {d}, {d} passes\n", .{ before, dir, num, dial, passes });
        }
        if (dial == 0) {
            zeros += 1;
        }
    }
    return zeros;
}

fn countZeros(rotations: []Rotation, debug: bool) usize {
    var dial: i32 = 50;
    var zeros: usize = 0;
    for (rotations) |r| {
        const before = dial;
        dial = rotate(dial, r).result;
        const dir: u8 = if (r.left != 0) 'L' else 'R';
        const num = @max(r.left, r.right);
        if (debug) {
            std.debug.print("{d} -> {c}{d} -> {d}\n", .{ before, dir, num, dial });
        }
        if (dial == 0) {
            zeros += 1;
        }
    }
    return zeros;
}

fn readSequence(allocator: std.mem.Allocator, input: []const u8) ![]Rotation {
    const sequence = try allocator.alloc(Rotation, 10000);
    defer allocator.free(sequence);

    var index: usize = 0;
    var dir: u8 = 0;
    var num: i32 = 0;
    for (input) |c| {
        switch (c) {
            'L', 'R' => dir = c,
            '0'...'9' => {
                num *= 10;
                num += c - '0';
            },
            '\n' => switch (dir) {
                'L' => {
                    sequence[index] = .{ .left = num };
                    index += 1;
                    dir = 0;
                    num = 0;
                },
                'R' => {
                    sequence[index] = .{ .right = num };
                    index += 1;
                    dir = 0;
                    num = 0;
                },
                else => {},
            },
            else => {},
        }
    }
    const result = try allocator.alloc(Rotation, index);
    var i: usize = 0;
    while (i < index) : (i += 1) {
        result[i] = sequence[i];
    }
    return result;
}

test "example sequence count zero passes should be 6" {
    const allocator = std.testing.allocator;
    var file = try std.fs.cwd().openFile("src/example.txt", .{});
    defer file.close();

    const content = try file.readToEndAlloc(allocator, std.math.maxInt(usize));
    defer allocator.free(content);

    const example = try readSequence(allocator, content);
    defer allocator.free(example);

    const numZeros = countZeroPasses(example, true);
    try std.testing.expectEqual(6, numZeros);
}

test "part2 should be 6634 > x < 6836 = 6738" {
    const part2 = try runPart2();
    std.debug.print("part2 test: {d}\n", .{part2});
    try std.testing.expect(part2 < 6836);
    try std.testing.expect(part2 > 6634);
    try std.testing.expectEqual(6738, part2);
}
test "part1 should be 1150" {
    const part1 = try runPart1();
    try std.testing.expectEqual(1150, part1);
}
test "example sequence count zeros should be 3" {
    const allocator = std.testing.allocator;
    var file = try std.fs.cwd().openFile("src/example.txt", .{});
    defer file.close();

    const content = try file.readToEndAlloc(allocator, std.math.maxInt(usize));
    defer allocator.free(content);

    const example = try readSequence(allocator, content);
    defer allocator.free(example);

    const numZeros = countZeros(example, false);
    try std.testing.expectEqual(3, numZeros);
}

const Rotation = struct {
    left: i32 = 0,
    right: i32 = 0,
};
fn rotate(dial: i32, rotation: Rotation) struct { result: i32, raw: i32, passes: i32 } {
    const r = rotateD(dial, rotation, false);
    return .{ .result = r.result, .raw = r.raw, .passes = r.passes };
}
fn rotateD(dial: i32, rotation: Rotation, debug: bool) struct { result: i32, raw: i32, passes: i32 } {
    var result = dial;
    result += rotation.right;
    result -= rotation.left;
    const raw = result;

    var passes: i32 = 0;
    if (result < 0) {
        while (result < 0) {
            result += 100;
            passes += 1;
        }
        if (dial == 0) {
            passes -= 1;
        }
    }
    if (result >= 100) {
        while (result >= 100) {
            result -= 100;
            passes += 1;
        }
        if (result == 0) {
            passes -= 1;
        }
    }
    if (debug) {
        std.debug.print("dial {d} L{d} R{d} result {d} raw {d} passes {d}\n", .{ dial, rotation.left, rotation.right, result, raw, passes });
    }
    return .{ .result = result, .raw = raw, .passes = passes };
}

const Pass0TestCase = struct {
    start: i32,
    left: i32 = 0,
    right: i32 = 0,
    expectedPasses: i32,
    fn init(c: Pass0TestCase) Pass0TestCase {
        return c;
    }
};
test "dial left passing 0 times" {
    const cases = [_]Pass0TestCase{
        .{ .start = 0, .left = 1, .expectedPasses = 0 },
        .{ .start = 0, .left = 1, .expectedPasses = 0 },
        .{ .start = 0, .left = 100, .expectedPasses = 0 },
        .{ .start = 1, .left = 1, .expectedPasses = 0 },
        .{ .start = 99, .left = 99, .expectedPasses = 0 },
    };
    for (cases) |c| {
        const result = rotateD(c.start, .{ .left = c.left }, false);
        std.testing.expectEqual(0, result.passes) catch |err| {
            std.debug.print("Failed for start {d} left {d}: got {d} passes, expected {d}\n>>> ", .{ c.start, c.left, result.passes, c.expectedPasses });
            _ = rotateD(c.start, .{ .left = c.left }, true);
            return err;
        };
    }
}
test "dial at 0 R100 passes 0 times" {
    const result = rotate(0, .{ .right = 100 });
    try std.testing.expectEqual(0, result.passes);
}
test "dial at 0 R200 passes 1 times" {
    const result = rotateD(0, .{ .right = 200 }, true);
    try std.testing.expectEqual(1, result.passes);
}
test "dial at 1 L102 passes twice" {
    const result = rotate(1, .{ .left = 102 });
    try std.testing.expectEqual(2, result.passes);
}
test "dial at 1 L101 passes once" {
    const result = rotateD(1, .{ .left = 101 }, true);
    try std.testing.expectEqual(1, result.passes);
}
test "dial at 1 L100 passes once" {
    const result = rotate(1, .{ .left = 100 });
    try std.testing.expectEqual(1, result.passes);
}
test "dial at 99 R102 passes twice" {
    const result = rotate(99, .{ .right = 102 });
    try std.testing.expectEqual(2, result.passes);
}
test "dial at 99 R101 passes once" {
    const result = rotateD(99, .{ .right = 101 }, true);
    try std.testing.expectEqual(1, result.passes);
}
test "dial at 99 R100 passes once" {
    const result = rotateD(99, .{ .right = 100 }, true);
    try std.testing.expectEqual(1, result.passes);
}
test "dial at 1 L2 passes once" {
    const result = rotate(1, .{ .left = 2 });
    try std.testing.expectEqual(1, result.passes);
}
test "dial at 99 R2 passes once" {
    const result = rotateD(99, .{ .right = 2 }, true);
    try std.testing.expectEqual(1, result.passes);
}

test "dial at 11 R8 points to 19" {
    const result = rotate(11, .{ .right = 8 });
    try std.testing.expectEqual(19, result.result);
}
test "dial at 19 L19 points to 0" {
    const result = rotate(19, .{ .left = 19 });
    try std.testing.expectEqual(0, result.result);
}
test "dial at 0 L1 points to 99" {
    const result = rotate(0, .{ .left = 1 });
    try std.testing.expectEqual(99, result.result);
}
test "dial at 99 R1 points to 0" {
    const result = rotate(99, .{ .right = 1 });
    try std.testing.expectEqual(0, result.result);
}
test "dial at 5 L10 points to 95" {
    const result = rotate(5, .{ .left = 10 });
    try std.testing.expectEqual(95, result.result);
}
test "dial at 95 R5 points to 0" {
    const result = rotate(95, .{ .right = 5 });
    try std.testing.expectEqual(0, result.result);
}
