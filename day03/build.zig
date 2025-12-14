const std = @import("std");

pub fn main() !void {
    const part1 = try runPart1();
    std.debug.print("part1: {d}\n", .{part1});

    const part2 = try runPart2();
    std.debug.print("part2: {d}\n", .{part2});
}

fn runPart2() !u64 {
    var gpa = std.heap.DebugAllocator(.{}){};
    const allocator = gpa.allocator();

    const input = try getInput(allocator);
    defer allocator.free(input);
    var iter = std.mem.splitAny(u8, input, "\r\n");
    var next = iter.next();
    var sum: u64 = 0;
    while (next) |part| : (next = iter.next()) {
        if (part.len == 0) continue;

        const largestNum = try findLargestNum(allocator, part, 12, false);
        sum += largestNum;
    }
    return sum;
}
fn runPart1() !u64 {
    var gpa = std.heap.DebugAllocator(.{}){};
    const allocator = gpa.allocator();

    const input = try getInput(allocator);
    defer allocator.free(input);
    var iter = std.mem.splitAny(u8, input, "\r\n");
    var next = iter.next();
    var sum: u64 = 0;
    while (next) |part| : (next = iter.next()) {
        if (part.len == 0) continue;

        const largestNum = try findLargestNum(allocator, part, 2, false);
        sum += largestNum;
    }
    return sum;
}
fn getInput(alloc: std.mem.Allocator) ![]const u8 {
    var file = try std.fs.cwd().openFile("input.txt", .{});
    defer file.close();

    const content = try file.readToEndAlloc(alloc, std.math.maxInt(usize));
    return content;
}

fn findLargestNum_DebugAlloc(sequence: []const u8, comptime numDigits: u8, debug: bool) !u64 {
    var gpa = std.heap.DebugAllocator(.{}){};
    const allocator = gpa.allocator();
    return findLargestNum(allocator, sequence, numDigits, debug);
}
fn findLargestNum(_: std.mem.Allocator, sequence: []const u8, comptime numDigits: u8, debug: bool) !u64 {
    // var maxDigit = sequence[0];
    var maxIndexes: [numDigits]usize = undefined;
    var maxDigits: [numDigits]u8 = undefined;
    maxDigits[0] = sequence[0];
    // var maxBeginIndex: usize = 0;
    maxIndexes[0] = 0;

    var digitIndex: usize = 0;
    while (digitIndex < numDigits) : (digitIndex += 1) {
        if (digitIndex > 0) {
            maxIndexes[digitIndex] = maxIndexes[digitIndex - 1] + 1;
            maxDigits[digitIndex] = sequence[maxIndexes[digitIndex]];
        }
        var index: usize = maxIndexes[digitIndex] + 1;
        while (index < sequence.len - (numDigits - digitIndex - 1)) : (index += 1) {
            const digit = sequence[index];
            if (digit > maxDigits[digitIndex]) {
                if (debug) std.debug.print("d{d}: {d} {d} {d}\n", .{ digitIndex, digit, maxDigits[digitIndex], index });
                maxIndexes[digitIndex] = index;
                maxDigits[digitIndex] = digit;
            }
        }
    }

    // var beginIndex: usize = 1;
    // while (beginIndex < sequence.len - 1) : (beginIndex += 1) {
    //     const digit = sequence[beginIndex];
    //     if (digit > maxDigit) {
    //         if (debug) std.debug.print("begin: {d} {d} {d}\n", .{ digit, maxDigit, beginIndex });
    //         maxBeginIndex = beginIndex;
    //         maxDigit = digit;
    //     }
    // }
    // var endIndex = maxBeginIndex + 1;
    // var maxEndIndex = endIndex;
    // maxDigit = sequence[endIndex];
    // while (endIndex < sequence.len) : (endIndex += 1) {
    //     const digit = sequence[endIndex];
    //     if (digit > maxDigit) {
    //         if (debug) std.debug.print("end: {d} {d} {d}\n", .{ digit - '0', maxDigit - '0', endIndex });
    //         maxEndIndex = endIndex;
    //         maxDigit = digit;
    //     }
    // }
    var num2: u64 = 0;
    digitIndex = 0;
    while (digitIndex < numDigits) : (digitIndex += 1) {
        num2 *= 10;
        num2 += maxDigits[digitIndex] - '0';
        if (debug) std.debug.print("{d} {d} {d}\n", .{ num2, digitIndex, maxDigits[digitIndex] - '0' });
    }
    // const num: u64 = (sequence[maxBeginIndex] - '0') * 10 + (sequence[maxEndIndex] - '0');
    if (debug) std.debug.print("{any} {s} {d}\n", .{
        maxIndexes,
        maxDigits,
        num2,
    });
    // if (debug) std.debug.print("{s} => maxBeginIndex={d} maxEndIndex={d} => {d} -> {d} = {d} => {d}\n", .{
    //     sequence,
    //     maxBeginIndex,
    //     maxEndIndex,
    //     sequence[maxBeginIndex] - '0',
    //     (sequence[maxBeginIndex] - '0') * 10,
    //     sequence[maxEndIndex] - '0',
    //     num,
    // });
    return num2;
}

fn getExample() []const u8 {
    return 
    \\987654321111111
    \\811111111111119
    \\234234234234278
    \\818181911112111
    ;
}

test "part2 example cases" {
    const example = getExample();
    const expectedLargest = [_]u64{ 987654321111, 811111111119, 434234234278, 888911112111 };

    var exampleIter = std.mem.splitAny(u8, example, "\r\n");
    var caseIndex: usize = 0;
    var next = exampleIter.next();
    while (next) |part| : (next = exampleIter.next()) {
        if (part.len == 0) continue;

        const case = expectedLargest[caseIndex];
        const largest = findLargestNum_DebugAlloc(part, 12, false);
        std.testing.expectEqual(case, largest) catch |err| {
            _ = findLargestNum_DebugAlloc(part, 12, true) catch {};
            return err;
        };
        caseIndex += 1;
    }
}
test "part1 should be 17443" {
    const part1 = runPart1();

    try std.testing.expectEqual(17443, part1);
}
test "example cases" {
    const example = getExample();
    const expectedLargest = [_]u64{ 98, 89, 78, 92 };

    var exampleIter = std.mem.splitAny(u8, example, "\r\n");
    var caseIndex: usize = 0;
    var next = exampleIter.next();
    while (next) |part| : (next = exampleIter.next()) {
        if (part.len == 0) continue;

        const case = expectedLargest[caseIndex];
        const largest = findLargestNum_DebugAlloc(part, 2, false);
        std.testing.expectEqual(case, largest) catch |err| {
            _ = findLargestNum_DebugAlloc(part, 2, true) catch {};
            return err;
        };
        caseIndex += 1;
    }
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
