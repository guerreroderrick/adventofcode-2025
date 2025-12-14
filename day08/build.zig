const std = @import("std");

const exampleEdges: usize = 10;
const inputEdges: usize = 1000;

pub fn main() !void {
    var gpa = std.heap.DebugAllocator(.{}){};
    const alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part1 = try runPart1For(alloc, input, inputEdges, false);
    std.debug.print("part1: {d}\n", .{part1});

    const part2 = try runPart2For(alloc, input, false);
    std.debug.print("part2: {d}\n", .{part2});
}

const XYZ = struct {
    x: i64,
    y: i64,
    z: i64,
    const Self = @This();
    fn findInGroup(self: XYZ, group: []XYZ) ?usize {
        for (group) |other| if (self.x == other.x and self.y == other.y and self.z == other.z) return 0;
        return null;
    }
    fn findInGroups(self: XYZ, groups: []std.ArrayList(XYZ)) ?usize {
        var groupIndex: usize = 0;
        for (groups) |group| {
            if (self.findInGroup(group.items)) |_| return groupIndex;
            groupIndex += 1;
        }
        return null;
    }
    fn distanceTo(self: XYZ, other: XYZ) f64 {
        const xDiff = std.math.pow(f64, @floatFromInt(other.x - self.x), 2);
        const yDiff = std.math.pow(f64, @floatFromInt(other.y - self.y), 2);
        const zDiff = std.math.pow(f64, @floatFromInt(other.z - self.z), 2);
        return std.math.sqrt(xDiff + yDiff + zDiff);
    }
    fn readFromLines(alloc: std.mem.Allocator, lines: [][]const u8) ![]XYZ {
        const points = try alloc.alloc(XYZ, lines.len);
        errdefer alloc.free(points);

        var i: usize = 0;
        for (lines) |line| {
            var iter = std.mem.splitScalar(u8, line, ',');
            var next = iter.next();
            const x = if (next) |val| try std.fmt.parseInt(i64, val, 10) else return error.InvalidInput;
            next = iter.next();
            const y = if (next) |val| try std.fmt.parseInt(i64, val, 10) else return error.InvalidInput;
            next = iter.next();
            const z = if (next) |val| try std.fmt.parseInt(i64, val, 10) else return error.InvalidInput;
            points[i] = .{
                .x = x,
                .y = y,
                .z = z,
            };
            i += 1;
        }
        return points;
    }
};
const XYZEdge = struct {
    p1: XYZ,
    p2: XYZ,
    distance: f64,

    const Self = @This();
    fn getFullEdges(alloc: std.mem.Allocator, points: []XYZ, _: bool) ![]XYZEdge {
        const numEdges = (points.len * (points.len - 1)) / 2;
        const edges = try alloc.alloc(XYZEdge, numEdges);
        errdefer alloc.free(edges);

        var c: usize = 0;
        var i: usize = 0;
        while (i < points.len - 1) : (i += 1) {
            var j: usize = i + 1;
            while (j < points.len) : (j += 1) {
                edges[c].p1 = points[i];
                edges[c].p2 = points[j];
                edges[c].distance = points[i].distanceTo(points[j]);
                c += 1;
            }
        }
        return edges;
    }
    fn closest(_: void, e1: XYZEdge, e2: XYZEdge) bool {
        return e1.distance < e2.distance;
    }
};

fn runPart2For(alloc: std.mem.Allocator, input: []u8, debug: bool) !i64 {
    const lines = try readLines(alloc, input);
    defer alloc.free(lines);
    const points = try XYZ.readFromLines(alloc, lines);
    defer alloc.free(points);

    const edges = try XYZEdge.getFullEdges(alloc, points, debug);
    defer alloc.free(edges);

    std.mem.sort(XYZEdge, edges, {}, XYZEdge.closest);

    var groups = try std.ArrayList(std.ArrayList(XYZ)).initCapacity(alloc, 10);
    defer {
        if (debug) std.debug.print("Cleanup groups. Len={d}\n", .{groups.items.len});
        for (groups.items) |*group| group.deinit(alloc);
        groups.deinit(alloc);
    }

    var lastEdge: ?XYZEdge = null;
    var numEdges: usize = 0;
    for (edges) |edge| {
        numEdges += 1;
        if (numEdges == edges.len) std.debug.print("Last loop edge: {any}\n", .{edge});
        const p1 = edge.p1;
        const p2 = edge.p2;
        const group1 = p1.findInGroups(groups.items);
        const group2 = p2.findInGroups(groups.items);
        const found = group1 != null or group2 != null;

        if (found) {
            if (group1 == null) {
                const index = group2 orelse return error.InvalidOperation;
                try groups.items[index].append(alloc, p1);
            } else if (group2 == null) {
                const index = group1 orelse return error.InvalidOperation;
                try groups.items[index].append(alloc, p2);
            } else if (group1 != group2) {
                const index1 = group1 orelse return error.InvalidOperation;
                const index2 = group2 orelse return error.InvalidOperation;
                const minIndex = @min(index1, index2);
                const maxIndex = @max(index1, index2);
                var removed = groups.swapRemove(maxIndex);
                defer removed.deinit(alloc);

                try groups.items[minIndex].appendSlice(alloc, removed.items);
            } else if (debug) {
                const index = group1 orelse return error.InvalidOperation;
                std.debug.print("Found {any},{any} in same group: {any}\n", .{
                    p1,
                    p2,
                    groups.items[index],
                });
            }
            if (groups.items.len == 1 and groups.items[0].items.len == points.len) {
                std.debug.print("Found last! {any}\n", .{edge});
                lastEdge = edge;
                break;
            }
        } else {
            try groups.append(alloc, try std.ArrayList(XYZ).initCapacity(alloc, 10));
            try groups.items[groups.items.len - 1].append(alloc, p1);
            try groups.items[groups.items.len - 1].append(alloc, p2);
        }

        if (debug) {
            std.debug.print("took: {any}\n", .{edge});
            var i: usize = 0;
            for (groups.items) |group| {
                std.debug.print("groups {d}: [{d}]{any}\n", .{ i, group.items.len, group });
                i += 1;
            }
        }
    }

    const edge = lastEdge orelse return error.InvalidInput;
    if (debug) std.debug.print("Using last edge: {any}\n", .{edge});
    return edge.p1.x * edge.p2.x;
}
fn runPart1For(alloc: std.mem.Allocator, input: []u8, takeEdges: u32, debug: bool) !u64 {
    const lines = try readLines(alloc, input);
    defer alloc.free(lines);
    const points = try XYZ.readFromLines(alloc, lines);
    defer alloc.free(points);

    const edges = try XYZEdge.getFullEdges(alloc, points, debug);
    defer alloc.free(edges);

    std.mem.sort(XYZEdge, edges, {}, XYZEdge.closest);
    const taken = edges[0..takeEdges];

    var groups = try std.ArrayList(std.ArrayList(XYZ)).initCapacity(alloc, 10);
    defer {
        if (debug) std.debug.print("Cleanup groups. Len={d}\n", .{groups.items.len});
        for (groups.items) |*group| group.deinit(alloc);
        groups.deinit(alloc);
    }

    for (taken) |edge| {
        const p1 = edge.p1;
        const p2 = edge.p2;
        const group1 = p1.findInGroups(groups.items);
        const group2 = p2.findInGroups(groups.items);
        const found = group1 != null or group2 != null;

        if (found) {
            if (group1 == null) {
                const index = group2 orelse return error.InvalidOperation;
                try groups.items[index].append(alloc, p1);
            } else if (group2 == null) {
                const index = group1 orelse return error.InvalidOperation;
                try groups.items[index].append(alloc, p2);
            } else if (group1 != group2) {
                const index1 = group1 orelse return error.InvalidOperation;
                const index2 = group2 orelse return error.InvalidOperation;
                const minIndex = @min(index1, index2);
                const maxIndex = @max(index1, index2);
                var removed = groups.swapRemove(maxIndex);
                defer removed.deinit(alloc);

                try groups.items[minIndex].appendSlice(alloc, removed.items);
            } else if (debug) {
                const index = group1 orelse return error.InvalidOperation;
                std.debug.print("Found {any},{any} in same group: {any}\n", .{
                    p1,
                    p2,
                    groups.items[index],
                });
            }
        } else {
            try groups.append(alloc, try std.ArrayList(XYZ).initCapacity(alloc, 10));
            try groups.items[groups.items.len - 1].append(alloc, p1);
            try groups.items[groups.items.len - 1].append(alloc, p2);
        }

        if (debug) {
            std.debug.print("took: {any}\n", .{edge});
            var i: usize = 0;
            for (groups.items) |group| {
                std.debug.print("groups {d}: [{d}]{any}\n", .{ i, group.items.len, group });
                i += 1;
            }
        }
    }

    const sizes = try alloc.alloc(usize, groups.items.len);
    defer alloc.free(sizes);

    var i: usize = 0;
    for (groups.items) |group| {
        sizes[i] = group.items.len;
        i += 1;
    }
    if (sizes.len < 3) {
        std.debug.print("Sizes < 3: {d} {d} {any}\n", .{ sizes.len, groups.items.len, sizes });
        return error.InvalidOperation;
    }
    std.mem.sort(usize, sizes, {}, std.sort.desc(usize));

    var largestCircuits: usize = 0;
    var result: u64 = 1;
    while (largestCircuits < 3) : (largestCircuits += 1) {
        result *= sizes[largestCircuits];
    }
    return result;
}

fn readLines(alloc: std.mem.Allocator, input: []u8) ![][]const u8 {
    var lines = try std.ArrayList([]const u8).initCapacity(alloc, 100);
    var iter = std.mem.splitScalar(u8, input, '\n');
    var next = iter.next();
    while (next) |line| : (next = iter.next()) {
        const trimR = std.mem.trimEnd(u8, line, "\r");
        try lines.append(alloc, trimR);
    }
    return lines.toOwnedSlice(alloc);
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

test "part 2 example should be ?" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part2 = try runPart2For(alloc, example, false);
    std.debug.print("part 2 example: {}\n", .{part2});
}
test "part 1 should be 181584" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part1 = try runPart1For(alloc, input, inputEdges, false);
    try std.testing.expectEqual(181584, part1);
}
test "part 1 example should be 40" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = try runPart1For(alloc, example, exampleEdges, false);
    try std.testing.expectEqual(40, part1);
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
