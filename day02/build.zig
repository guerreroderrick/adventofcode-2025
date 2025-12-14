const std = @import("std");

pub fn main() !void {
    var gpa = std.heap.DebugAllocator(.{}){};
    const allocator = gpa.allocator();

    const invalidIdSum = try runPart1(allocator);
    std.debug.print("part1: {d}\n", .{invalidIdSum});

    const example = getExample();
    const result = try getInvalidIdSumTest(Part2Valid, allocator, example, false);
    std.debug.print("part2 example: {d}\n", .{result});

    const invalidIdPart2 = try runPart2(allocator);
    std.debug.print("part2: {d}\n", .{invalidIdPart2});
}

fn runPart2(allocator: std.mem.Allocator) !u64 {
    const input = getInput();
    const invalidIdSum = try getInvalidIdSumTest(Part2Valid, allocator, input, false);
    return invalidIdSum;
}
fn runPart1(allocator: std.mem.Allocator) !u64 {
    const input = getInput();
    const invalidIdSum = try getInvalidIdSum(allocator, input, false);
    return invalidIdSum;
}
fn getInput() []const u8 {
    return 
    \\3737332285-3737422568,5858547751-5858626020,166911-236630,15329757-15423690,753995-801224,1-20,2180484-2259220,24-47,73630108-73867501,4052222-4199117,9226851880-9226945212,7337-24735,555454-591466,7777695646-7777817695,1070-2489,81504542-81618752,2584-6199,8857860-8922218,979959461-980003045,49-128,109907-161935,53514821-53703445,362278-509285,151-286,625491-681593,7715704912-7715863357,29210-60779,3287787-3395869,501-921,979760-1021259
    ;
}

fn getInvalidIds(allocator: std.mem.Allocator, input: []const u8, debug: bool) ![]u64 {
    return getInvalidIdsTest(Part1Valid, allocator, input, debug);
}
fn getInvalidIdsTest(comptime testId: anytype, allocator: std.mem.Allocator, input: []const u8, debug: bool) ![]u64 {
    var parts = std.mem.splitAny(u8, input, "\r\n-");
    var next = parts.next();
    var range: [2]u64 = undefined;
    var index: usize = 0;
    while (next) |part| : ({
        next = parts.next();
    }) {
        if (part.len == 0) continue;

        try std.testing.expect(index < 2);
        // if (debug) std.debug.print("Parsing part: {s}\n", .{part});
        range[index] = try std.fmt.parseInt(u64, part, 10);
        index += 1;
    }
    try std.testing.expect(range[0] < range[1]);
    const min = range[0];
    const max = range[1];
    const numDigits: u32 = std.math.log10_int(min) + 1;
    const rightScale = try std.math.powi(u32, 10, numDigits - 1);
    const rightMin = @mod(min, rightScale);
    const leftMin = @divTrunc(min, rightScale);
    const incBegin = @max(leftMin, rightMin);
    if (debug) {
        std.debug.print("Checking range {d}-{d} numDigits={d}, rightScale={d}, [{d} {d}] => {d}\n", .{
            min,
            max,
            numDigits,
            rightScale,
            leftMin,
            rightMin,
            incBegin,
        });
    }

    var invalidIds = try std.ArrayList(u64).initCapacity(allocator, 2);
    errdefer invalidIds.deinit(allocator);

    var inc = min;
    while (inc <= max) : (inc += 1) {
        const match = !try testId.isValid(inc, debug);
        if (match) {
            try invalidIds.append(allocator, inc);
        }
    }

    return invalidIds.toOwnedSlice(allocator);
}

const Part2Valid = struct {
    fn duplicate(value: u64, times: u64, debug: bool) !u64 {
        if (value == 0) return 0;

        const digits = std.math.log10_int(value) + 1;
        const base = try std.math.powi(u64, 10, digits);
        var result = value;
        var i: usize = 1;

        while (i < times) : (i += 1) {
            result = result * base + value;
        }
        if (debug) std.debug.print("Duplicating {d} times={d} base={d} => {d}\n", .{
            value,
            times,
            base,
            result,
        });
        return result;
    }
    fn isValid(id: u64, debug: bool) !bool {
        const iDigits = std.math.log10_int(id) + 1;

        var i = iDigits / 2;
        while (i > 0) : (i -= 1) {
            const testBase = try std.math.powi(u64, 10, i);
            const right = @mod(id, testBase);
            var j: usize = 2;
            var testValue = try duplicate(right, j, debug);
            while (testValue <= id and j <= iDigits) : ({
                j += 1;
                testValue = try duplicate(right, j, debug);
            }) {
                if (testValue == id) {
                    if (debug) {
                        std.debug.print("DupMatch={d}={d}: [{d} x {d}] for digit test {d}\n", .{
                            testValue,
                            id,
                            right,
                            j,
                            i,
                        });
                    }
                    return false;
                }
            }
        }
        if (debug) {
            std.debug.print("No duplicate match for id={d} with digits={d}\n", .{
                id,
                iDigits,
            });
        }
        return true;
    }
};
const Part1Valid = struct {
    fn isValid(id: u64, debug: bool) !bool {
        const iDigits = std.math.log10_int(id) + 1;
        if (@mod(iDigits, 2) != 0) return true;

        const halfDigits = iDigits / 2;
        const halfPower = try std.math.powi(u64, 10, halfDigits);
        const left = @divTrunc(id, halfPower);
        const right = @mod(id, halfPower);
        const match = left == right;
        if (match and debug) {
            std.debug.print("Match={any}: [{d} {d}] from {d} with digits={d}\n", .{
                match,
                left,
                right,
                id,
                iDigits,
            });
        }
        return !match;
    }
};

fn getInvalidIdSum(allocator: std.mem.Allocator, input: []const u8, debug: bool) !u64 {
    return getInvalidIdSumTest(Part1Valid, allocator, input, debug);
}
fn getInvalidIdSumTest(comptime testId: anytype, allocator: std.mem.Allocator, input: []const u8, debug: bool) !u64 {
    var parts = std.mem.splitSequence(u8, input, ",");
    var next = parts.next();
    var sum: u64 = 0;
    while (next) |part| : (next = parts.next()) {
        const invalidIds = try getInvalidIdsTest(testId, allocator, part, debug);
        defer allocator.free(invalidIds);

        for (invalidIds) |id| {
            sum += id;
            if (debug) {
                std.debug.print("Adding invalid ID: {d} => {d}\n", .{ id, sum });
            }
        }
    }
    return sum;
}

test "example part2 is 4174379265" {
    var gpa = std.heap.DebugAllocator(.{}){};
    const allocator = gpa.allocator();

    const example = getExample();
    const result = getInvalidIdSumTest(Part2Valid, allocator, example, false);
    try std.testing.expectEqual(4174379265, result);
}
test "part2 validIds" {
    const cases = [_]u64{12};
    for (cases) |id| {
        const isValid = try Part2Valid.isValid(id, false);
        std.testing.expect(isValid) catch |err| {
            _ = Part2Valid.isValid(id, true) catch {};
            std.debug.print("ID {d} expected valid but got invalid\n", .{id});
            return err;
        };
    }
}
test "part2 invalidIds" {
    const cases = [_]u64{ 12341234, 123123123, 1212121212, 1111111 };
    for (cases) |id| {
        const isValid = try Part2Valid.isValid(id, false);
        std.testing.expect(!isValid) catch |err| {
            _ = Part2Valid.isValid(id, true) catch {};
            std.debug.print("ID {d} expected invalid but got valid\n", .{id});
            return err;
        };
    }
}
test "part1 is 38437576669" {
    var gpa = std.heap.DebugAllocator(.{}){};
    const allocator = gpa.allocator();

    const invalidIdSum = try runPart1(allocator);
    try std.testing.expectEqual(38437576669, invalidIdSum);
}
test "11-22 are both invalid" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var allocator = gpa.allocator();

    const invalidIds = try getInvalidIds(allocator, "11-22", false);
    defer allocator.free(invalidIds);

    try std.testing.expect(std.mem.eql(u64, &[_]u64{ 11, 22 }, invalidIds));
}
test "95-115 has invalid 99" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var allocator = gpa.allocator();

    const invalidIds = try getInvalidIds(allocator, "95-115", false);
    defer allocator.free(invalidIds);

    std.testing.expect(std.mem.eql(u64, &[_]u64{99}, invalidIds)) catch |err| {
        _ = getInvalidIds(allocator, "95-115", true) catch {};
        std.debug.print("Got invalid IDs: {any}\n", .{invalidIds});
        return err;
    };
}
fn getExample() []const u8 {
    return 
    \\11-22,95-115,998-1012,1188511880-1188511890,222220-222224,
    \\1698522-1698528,446443-446449,38593856-38593862,565653-565659,
    \\824824821-824824827,2121212118-2121212124
    ;
}
test "example invalidId sum" {
    var gpa = std.heap.DebugAllocator(.{}){};
    const allocator = gpa.allocator();

    const example = getExample();
    const result = getInvalidIdSum(allocator, example, false);
    try std.testing.expectEqual(1227775554, result);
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
