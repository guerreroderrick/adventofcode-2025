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
    _ = alloc;
    _ = input;
    _ = debug;
    return 0;
}
fn runPart1For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    const lines = try readLines(alloc, input);
    defer alloc.free(lines);

    const vertices = try SegmentList.initSlice(alloc, lines.len);
    defer SegmentList.deinitSlice(alloc, vertices);

    var i: usize = 0;
    while (i < lines.len) : (i += 1) {
        vertices[i] = try SegmentList.readLine(alloc, lines[i]);
        if (debug) std.debug.print("{f}\n", .{vertices[i]});
    }

    var list = try std.ArrayList(SegmentList).initCapacity(alloc, 1000);
    defer list.deinit(alloc);

    var map = std.StringHashMap(usize).init(alloc);
    defer map.deinit();

    const initial = try SegmentList.findInSlice(vertices, "you");
    if (debug) std.debug.print("Found initial - {f}\n", .{initial});
    try list.append(alloc, initial);
    try map.put(initial.label, 1);

    while (list.items.len > 0) {
        const top = list.swapRemove(list.items.len - 1);
        if (debug) std.debug.print("top: {f}\n", .{top});

        const source = map.get(top.label);
        std.debug.assert(source != null);
        for (top.edges) |out| {
            if (map.contains(out)) {
                const previous = map.get(out);
                std.debug.assert(previous != null);
                const next = 1 + previous.?;
                if (debug) std.debug.print("update {s} with (-{d}-)/1 from {d} to {d}\n", .{ out, source.?, previous.?, next });
                try map.put(out, next);

                if (std.mem.eql(u8, out, "out")) continue;

                const nextEdge = try SegmentList.findInSlice(vertices, out);
                if (debug) std.debug.print("append {f}\n", .{nextEdge});
                try list.append(alloc, nextEdge);
            } else {
                if (debug) std.debug.print("init {s} with {d}\n", .{ out, source.? });
                try map.put(out, source.?);

                if (std.mem.eql(u8, out, "out")) continue;

                const nextEdge = try SegmentList.findInSlice(vertices, out);
                if (debug) std.debug.print("append {f}\n", .{nextEdge});
                try list.append(alloc, nextEdge);
            }
        }
    }

    return map.get("out").?;
}

const SegmentTracker = struct {
    map: std.StringHashMap(SegmentTuple),

    _allocator: std.mem.Allocator,

    fn deinit(self: *SegmentTracker) void {
        var iter = self.map.valueIterator();
        var next = iter.next();
        while (next) |val| : (next = iter.next()) val.deinit(self._allocator);
        self.map.deinit();
    }
    fn init(alloc: std.mem.Allocator) !SegmentTracker {
        const map = std.StringHashMap(SegmentTuple).init(alloc);
        return .{
            .map = map,
            ._allocator = alloc,
        };
    }

    const SegmentTuple = struct {
        segment: SegmentList,
        sources: std.ArrayList([]const u8),

        fn deinit(self: *SegmentTuple, alloc: std.mem.Allocator) void {
            self.sources.deinit(alloc);
        }
        fn init(alloc: std.mem.Allocator, segment: SegmentList) SegmentTuple {
            const sources = try @TypeOf(SegmentTuple.sources).initCapacity(alloc, 10);
            return .{
                .segment = segment,
                .sources = sources,
            };
        }
    };
};

const SegmentList = struct {
    label: Label,
    edges: []Label,
    _buffer: []u8,

    const Label = []const u8;
    const Empty = SegmentList{
        .label = "*EMPTY*",
        .edges = &[0]Label{},
        ._buffer = &[0]u8{},
    };

    fn deinit(self: SegmentList, alloc: std.mem.Allocator) void {
        alloc.free(self.edges);
        alloc.free(self._buffer);
    }
    fn deinitSlice(alloc: std.mem.Allocator, slice: []SegmentList) void {
        for (slice) |e| e.deinit(alloc);
    }
    fn initSlice(alloc: std.mem.Allocator, num: usize) ![]SegmentList {
        const vertices = try alloc.alloc(SegmentList, num);
        errdefer alloc.free(vertices);
        @memset(vertices, SegmentList.Empty);
        return vertices;
    }
    fn findInSlice(slice: []SegmentList, label: Label) !SegmentList {
        for (slice) |edge| {
            if (std.mem.eql(u8, edge.label, label)) {
                return edge;
            }
        }
        return error.NotFound;
    }

    fn readLine(alloc: std.mem.Allocator, line: []const u8) !SegmentList {
        std.debug.assert(@mod(line.len, 4) == 0);

        const numElements = @divExact(line.len, 4);
        std.debug.assert(numElements >= 2);
        const buffer = try alloc.alloc(u8, numElements * 3);
        errdefer alloc.free(buffer);

        const edges = try alloc.alloc(Label, numElements - 1);
        errdefer alloc.free(edges);

        @memcpy(buffer[0..4], line[0..4]);
        var i: usize = 1;
        while (i < numElements) : (i += 1) {
            @memcpy(buffer[i * 3 .. (i + 1) * 3], line[i * 4 + 1 .. (i + 1) * 4]);
            edges[i - 1] = buffer[i * 3 .. (i + 1) * 3];
        }

        return .{
            .label = buffer[0..3],
            .edges = edges,
            ._buffer = buffer,
        };
    }
    pub fn format(self: SegmentList, writer: anytype) !void {
        try writer.print("{s}:", .{self.label});
        for (self.edges) |edge| try writer.print(" {s}", .{edge});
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

test "part 2 example should be ?" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part2 = try runPart2For(alloc, example, false);
    std.testing.expectEqual(0, part2) catch |err| {
        _ = runPart2For(alloc, example, true) catch {};
        return err;
    };
}

test "part 1 should be ?" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part1 = try runPart1For(alloc, input, false);
    try std.testing.expectEqual(0, part1);
}
test "part 1 example should be 5" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = try runPart1For(alloc, example, false);
    std.testing.expectEqual(5, part1) catch |err| {
        _ = try runPart1For(alloc, example, true);
        return err;
    };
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
