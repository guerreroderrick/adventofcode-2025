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
    const lines = try readLines(alloc, input);
    defer alloc.free(lines);
    const points = try alloc.alloc(XY, lines.len);
    defer alloc.free(points);

    var i: usize = 0;
    for (lines) |line| {
        points[i] = try XY.parse(line);
        i += 1;
    }

    const edges = try XY.closePath(alloc, points);
    defer alloc.free(edges);

    if (debug) {
        i = 0;
        var minX: i64 = std.math.maxInt(i64);
        var minY = minX;
        var maxX: i64 = std.math.minInt(i64);
        var maxY = maxX;
        while (i < points.len - 1) : (i += 1) {
            const p1 = points[i];
            minX = @min(p1.x, minX);
            maxX = @max(p1.x, maxX);
            minY = @min(p1.y, minY);
            maxY = @max(p1.y, maxY);
        }

        std.debug.print("bounds:[{d},{d}] - [{d},{d}]\n", .{ minX, minY, maxX, maxY });
    }

    i = 0;
    var max: u64 = 0;
    while (i < points.len - 1) : (i += 1) {
        var j: usize = i + 1;
        nextPoint: while (j < points.len) : (j += 1) {
            const p1 = points[i];
            const p2 = points[j];
            const dx = @abs(p1.x - p2.x) + 1;
            const dy = @abs(p1.y - p2.y) + 1;
            const size = dx * dy;
            if (debug) std.debug.print("i:{d} j:{d} size:{d} from {any},{any}\n", .{ i, j, size, p1, p2 });
            if (size > max) {
                const minX = @min(p1.x, p2.x);
                const maxX = @max(p1.x, p2.x);
                const minY = @min(p1.y, p2.y);
                const maxY = @max(p1.y, p2.y);
                const tl = XY{ .x = minX, .y = minY };
                const tr = XY{ .x = maxX, .y = minY };
                const br = XY{ .x = maxX, .y = maxY };
                const bl = XY{ .x = minX, .y = maxY };
                const tlInside = tl.isInside(edges);
                if (!tlInside) {
                    if (debug) std.debug.print("discard:{d} TL:{any} not inside\n", .{ size, tl });
                    continue;
                }
                const trInside = tr.isInside(edges);
                if (!trInside) {
                    if (debug) std.debug.print("discard:{d} TR: {any} not inside\n", .{ size, tr });
                    continue;
                }
                const brInside = br.isInside(edges);
                if (!brInside) {
                    if (debug) std.debug.print("discard:{d} BR:{any} not inside\n", .{ size, br });
                    continue;
                }
                const blInside = bl.isInside(edges);
                if (!blInside) {
                    if (debug) std.debug.print("discard:{d} BL:{any} not inside\n", .{ size, bl });
                    continue;
                }

                var foundBad = !(tlInside and trInside and brInside and blInside);
                var badPoint: struct {
                    hasPoint: bool = false,
                    point: XY,
                } = .{ .point = undefined };
                if (!foundBad) for (points) |p| {
                    if (minX < p.x and p.x < maxX and minY < p.y and p.y < maxY) {
                        badPoint.hasPoint = true;
                        badPoint.point = p;
                        foundBad = true;
                        break;
                    }
                };
                if (foundBad) {
                    if (badPoint.hasPoint and debug) {
                        std.debug.print("discard {d} corner {any} found inside\n", .{ size, badPoint.point });
                    } else if (debug) {
                        std.debug.print("discard {d} {any} {any}\n", .{ size, p1, p2 });
                    }
                    continue;
                }

                const insideTopLeft = XY{ .x = @min(minX + 1, maxX), .y = @min(minY + 1, maxY) };
                const insideBottomRight = XY{ .x = @max(minX, maxX - 1), .y = @max(minY, maxY - 1) };
                const insideTopRight = XY{ .x = insideBottomRight.x, .y = insideTopLeft.y };
                const insideBottomLeft = XY{ .x = insideTopLeft.x, .y = insideBottomRight.y };
                const box = try XY.closePath(alloc, &[_]XY{ insideTopLeft, insideTopRight, insideBottomRight, insideBottomLeft });
                defer alloc.free(box);

                for (edges) |edge| {
                    for (box) |b| {
                        if (b.hasConflictIntersection(edge)) {
                            if (debug) std.debug.print("discard {d} other edge {any} crosses inside {any}\n", .{
                                size,
                                edge,
                                box,
                            });
                            continue :nextPoint;
                        }
                    }
                }
                if (debug) std.debug.print("Check for cross inside {any} - {any}\n", .{
                    insideTopLeft,
                    insideBottomRight,
                });

                if (debug) std.debug.print("new max: {d} from {any},{any} [{any},{any},{any},{any}]\n", .{
                    size,
                    p1,
                    p2,
                    tl,
                    tr,
                    br,
                    bl,
                });
                max = size;
            }
        }
    }
    if (debug) std.debug.print("lines.len:{any}\n  edges[0..10]:{any}\n", .{ lines.len, edges[0..@min(edges.len, 10)] });
    return max;
}
fn runPart1For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    const lines = try readLines(alloc, input);
    const points = try alloc.alloc(XY, lines.len);
    defer alloc.free(points);

    var i: usize = 0;
    for (lines) |line| {
        points[i] = try XY.parse(line);
        i += 1;
    }
    i = 0;
    var max: u64 = 0;
    while (i < points.len - 1) : (i += 1) {
        var j: usize = i + 1;
        while (j < points.len) : (j += 1) {
            const p1 = points[i];
            const p2 = points[j];
            const dx = @abs(p1.x - p2.x) + 1;
            const dy = @abs(p1.y - p2.y) + 1;
            const size = dx * dy;
            if (size > max) {
                if (debug) std.debug.print("new max: {d} from {any},{any}\n", .{ size, p1, p2 });
                max = size;
            }
        }
    }
    if (debug) std.debug.print("{any} {any}\n", .{ lines, input.len });
    return max;
}

const XY = struct {
    x: i64,
    y: i64,
    const Self = @This();
    const Edge = struct {
        p1: XY,
        p2: XY,
        fn isVertical(self: Edge) bool {
            return self.p1.x == self.p2.x;
        }
        fn containsY(self: Edge, y: i64) bool {
            const min = @min(self.p1.y, self.p2.y);
            const max = @max(self.p1.y, self.p2.y);
            return min <= y and y <= max;
        }
        fn containsX(self: Edge, x: i64) bool {
            const min = @min(self.p1.x, self.p2.x);
            const max = @max(self.p1.x, self.p2.x);
            return min <= x and x <= max;
        }
        fn ascendOrder(self: Edge) Edge {
            return .{
                .p1 = .{
                    .x = @min(self.p1.x, self.p2.x),
                    .y = @min(self.p1.y, self.p2.y),
                },
                .p2 = .{
                    .x = @max(self.p1.x, self.p2.x),
                    .y = @max(self.p1.y, self.p2.y),
                },
            };
        }
        fn hasConflictIntersection(self: Edge, other: Edge) bool {
            const selfVertical = self.isVertical();
            const otherVertical = other.isVertical();
            if (selfVertical and otherVertical and self.p1.x != other.p1.x) return false;
            if (!selfVertical and !otherVertical and self.p1.y != other.p1.y) return false;

            const normalSelf = self.ascendOrder();
            const normalOther = other.ascendOrder();

            if (selfVertical and otherVertical) {
                // return normalSelf.p1.y <= normalOther.p2.y and normalSelf.p2.y >= normalOther.p1.y;
                return false;
            } else if (!selfVertical and !otherVertical) {
                // return normalSelf.p1.x <= normalOther.p2.x and normalSelf.p2.x >= normalOther.p1.x;
                return false;
            } else if (selfVertical) {
                const selfX = normalSelf.p1.x;
                const otherY = normalOther.p1.y;
                return normalSelf.p1.y <= otherY and otherY <= normalSelf.p2.y and normalOther.p1.x <= selfX and selfX <= normalOther.p2.x;
            } else if (otherVertical) {
                const selfY = normalSelf.p1.y;
                const otherX = normalOther.p1.x;
                return normalSelf.p1.x <= otherX and otherX <= normalSelf.p2.x and normalOther.p1.y <= selfY and selfY <= normalOther.p2.y;
            }
            return false;
        }
    };
    fn isInside(self: XY, edges: []const Edge) bool {
        return self.isInsideD(edges, false);
    }
    fn isInsideD(self: XY, edges: []const Edge, debug: bool) bool {
        const insideLeftOrRight = isInsideLeftOrRight(self, edges, debug);
        const insideUpOrDown = isInsideUpOrDown(self, edges, debug);
        return insideLeftOrRight or insideUpOrDown;
    }
    fn isInsideLeftOrRight(self: XY, edges: []const Edge, debug: bool) bool {
        var insideLeft = false;
        var insideRight = false;
        for (edges) |edge| {
            if (!edge.isVertical()) {
                if (debug) std.debug.print("skip !vertical {any}\n", .{edge});
                continue;
            }
            if (!edge.containsY(self.y)) {
                if (debug) std.debug.print("skip {any} not containsY of {any}\n", .{ edge, self });
                continue;
            }
            if (edge.p1.x == self.x) {
                if (debug) std.debug.print("early true: {any} on line {any}\n", .{ edge, self });
                return true;
            }
            if (edge.p1.x < self.x) {
                if (debug) std.debug.print("toggle {any} left of {any} from {any}\n", .{ edge, self, insideLeft });
                insideLeft = !insideLeft;
            }
            if (edge.p1.x > self.x) {
                if (debug) std.debug.print("toggle {any} right of {any} from {any}\n", .{ edge, self, insideRight });
                insideRight = !insideRight;
            }
        }
        if (debug) std.debug.print("insideLeft:{any} insideRight:{any}\n", .{ insideLeft, insideRight });
        return insideLeft or insideRight;
    }
    fn isInsideUpOrDown(self: XY, edges: []const Edge, debug: bool) bool {
        var insideUp = false;
        var insideDown = false;
        for (edges) |edge| {
            if (edge.isVertical()) {
                if (debug) std.debug.print("skip vertical {any}\n", .{edge});
                continue;
            }
            if (!edge.containsX(self.x)) {
                if (debug) std.debug.print("skip {any} not containsY of {any}\n", .{ edge, self });
                continue;
            }
            if (edge.p1.y == self.y) {
                if (debug) std.debug.print("early true: {any} on line {any}\n", .{ edge, self });
                return true;
            }
            if (edge.p1.y < self.y) {
                if (debug) std.debug.print("toggle {any} above {any} from {any}\n", .{ edge, self, insideUp });
                insideUp = !insideUp;
            }
            if (edge.p1.y > self.y) {
                if (debug) std.debug.print("toggle {any} below {any} from {any}\n", .{ edge, self, insideDown });
                insideDown = !insideDown;
            }
        }
        if (debug) std.debug.print("insideUp:{any} insideDown:{any}\n", .{ insideUp, insideDown });
        return insideUp or insideDown;
    }
    fn parse(input: []const u8) !Self {
        var iter = std.mem.splitScalar(u8, input, ',');
        var next = iter.next();
        var vals: [2]i64 = undefined;
        var i: usize = 0;
        while (next) |num| : ({
            next = iter.next();
            i += 1;
        }) {
            vals[i] = try std.fmt.parseInt(i64, num, 10);
        }
        return .{ .x = vals[0], .y = vals[1] };
    }
    fn closePath(alloc: std.mem.Allocator, points: []const XY) ![]Edge {
        const edges = try alloc.alloc(XY.Edge, points.len);
        errdefer alloc.free(edges);

        var i: usize = 0;
        while (i < points.len) : (i += 1) {
            edges[i].p1 = points[i];
            edges[i].p2 = points[@mod(i + 1, points.len)];
        }
        return edges;
    }
};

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

test "part 2 should be < 4652231070" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part2 = try runPart2For(alloc, input, false);
    try std.testing.expect(part2 < 4652231070);
}

test "part 2 example should be 24" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part2 = try runPart2For(alloc, example, false);
    std.testing.expectEqual(24, part2) catch |err| {
        _ = runPart2For(alloc, example, true) catch {};
        return err;
    };
}

test "isInside example" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);
    const lines = try readLines(alloc, example);
    defer alloc.free(lines);
    const points = try alloc.alloc(XY, lines.len);
    defer alloc.free(points);
    var i: usize = 0;
    while (i < lines.len) : (i += 1) {
        points[i] = try XY.parse(lines[i]);
    }
    const edges = try XY.closePath(alloc, points);
    defer alloc.free(edges);

    for (points) |point| {
        std.testing.expect(point.isInside(edges)) catch |err| {
            std.debug.print("Failed for point {any}\n", .{point});
            _ = point.isInsideD(edges, true);
            return err;
        };
    }
}
test "isInside box" {
    const ul = XY{ .x = 2, .y = 2 };
    const ur = XY{ .x = 4, .y = 2 };
    const br = XY{ .x = 4, .y = 4 };
    const bl = XY{ .x = 2, .y = 4 };
    const box: []const XY.Edge = &[_]XY.Edge{
        .{ .p1 = ul, .p2 = ur },
        .{ .p1 = ur, .p2 = br },
        .{ .p1 = br, .p2 = bl },
        .{ .p1 = bl, .p2 = ul },
    };
    const insidePoints = [_]XY{
        .{ .x = 3, .y = 3 },
        ul,
        ur,
    };
    for (insidePoints) |p| {
        std.testing.expect(p.isInsideD(box, false)) catch |err| {
            _ = p.isInsideD(box, true);
            std.debug.print("{any} not inside\n", .{p});
            return err;
        };
    }
}
test "part 1 should be 4771532800" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part1 = try runPart1For(alloc, input, false);
    try std.testing.expectEqual(4771532800, part1);
}
test "part 1 example should be 50" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = try runPart1For(alloc, example, false);
    try std.testing.expectEqual(50, part1);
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
