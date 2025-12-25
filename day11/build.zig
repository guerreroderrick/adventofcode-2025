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
    const maxLoops = 10_000;

    const lines = try readLines(alloc, input);
    defer alloc.free(lines);

    const vertices = try SegmentList.initSlice(alloc, lines.len);
    defer SegmentList.deinitSlice(alloc, vertices);

    var i: usize = 0;
    while (i < lines.len) : (i += 1) {
        vertices[i] = try SegmentList.readLine(alloc, lines[i]);
    }

    var steps = try std.ArrayList(SearchLabel).initCapacity(alloc, 100);
    defer steps.deinit(alloc);
    var map = std.StringHashMap(SearchStep).init(alloc);
    defer map.deinit();
    defer {
        var valueIter = map.valueIterator();
        var valueNext = valueIter.next();
        while (valueNext) |value| : (valueNext = valueIter.next()) value.deinit(alloc);
    }

    const svr = try SegmentList.findInSlice(vertices, "svr");
    if (debug) std.debug.print("initial: {f}\n", .{svr});
    for (svr.edges) |edge| {
        try steps.append(alloc, .{ .label = edge });
        try map.putNoClobber(edge, try SearchStep.init(alloc, .{
            .node = .{ .label = edge },
            .source = "svr",
            .depth = 0,
            .numPaths = 1,
        }));
    }

    var loopTest: usize = 0;
    var count: usize = 0;
    while (steps.items.len > 0) : (loopTest += 1) {
        if (loopTest > maxLoops) return error.LoopsTestExceeded;

        const nextStepIndex = SearchLabel.getMinIndex(steps.items, map);
        const next = steps.swapRemove(nextStepIndex);
        const nextStep = map.get(next.label).?;

        const nextNode = try SegmentList.findInSlice(vertices, next.label);
        if (debug) std.debug.print("steps[{d}/{d}] = {f} {f} {f}\n", .{
            nextStepIndex,
            steps.items.len,
            next,
            nextStep,
            nextNode,
        });

        for (nextNode.edges) |edge| {
            var isFft = false;
            var isDac = false;
            var isOut = false;
            if (std.mem.eql(u8, "fft", edge)) isFft = true;
            if (std.mem.eql(u8, "dac", edge)) isDac = true;
            if (std.mem.eql(u8, "out", edge)) isOut = true;

            const edgeStep = SearchStep.UpdateConfig{
                .hasDac = nextStep.hasDac or isDac,
                .hasFft = nextStep.hasFft or isFft,
                .depth = nextStep.depth + 1,
                .numPaths = nextStep.numPaths,
            };
            if (map.contains(edge)) {
                const prior = map.get(edge).?;
                const pdac = prior.hasDac;
                const cdac = edgeStep.hasDac;
                const pfft = prior.hasFft;
                const cfft = edgeStep.hasFft;

                const badCheck = (pdac ^ cdac) and (pfft ^ cfft) and !(pdac and pfft) and !(cdac and cfft);
                if (badCheck) std.debug.print("join prior {f} to {f} and badCheck!\n", .{ prior, edgeStep });
                std.debug.assert(!badCheck);

                if (prior.depth != edgeStep.depth and debug) std.debug.print("diff depths from {f} to {s}:{f}\n", .{ prior, edge, edgeStep });

                if (pdac and !cdac) {
                    if (debug) std.debug.print("!dac path joining dac path, discard {s}:{f} for {f}\n", .{ edge, edgeStep, prior });
                    continue;
                } else if (pfft and !cfft) {
                    if (debug) std.debug.print("!fft path joining fft path, discard {s}:{f} for {f}\n", .{ edge, edgeStep, prior });
                    continue;
                } else {
                    if (debug) {
                        if (cdac and !pdac) {
                            std.debug.print("dac path overwriting !dac path: {s}:{f} over {f}\n", .{ edge, edgeStep, prior });
                        } else if (cfft and !pfft) {
                            std.debug.print("fft path overwriting !fft path: {s}:{f} over {f}\n", .{ edge, edgeStep, prior });
                        } else {
                            std.debug.print("joining paths: {s}:{f} to {f}\n", .{ edge, edgeStep, prior });
                        }
                    }
                    const result = try map.getPtr(edge).?.updateSource(alloc, nextNode.label, edgeStep);
                    if (result.shouldRetrigger and !isOut) {
                        var found = false;
                        for (steps.items) |step| if (std.mem.eql(u8, edge, step.label)) {
                            found = true;
                            break;
                        };
                        if (!found) try steps.append(alloc, .{ .label = edge });
                        if (debug) std.debug.print("updateSource {s} with {f}, retrigger found={any}\n", .{
                            edge,
                            edgeStep,
                            found,
                        });
                    } else if (debug) std.debug.print("updateSource {s} with {f}, no retrigger\n", .{
                        edge,
                        edgeStep,
                    });
                    if (debug) std.debug.print("after update: {f}\n", .{map.get(edge).?});
                }
            } else {
                try map.putNoClobber(edge, try SearchStep.init(alloc, .{
                    .node = .{ .label = edge },
                    .source = nextNode.label,
                    .depth = edgeStep.depth,
                    .hasDac = edgeStep.hasDac,
                    .hasFft = edgeStep.hasFft,
                    .numPaths = edgeStep.numPaths,
                }));
                if (!isOut) try steps.append(alloc, .{ .label = edge });
            }
            if (isOut) {
                if (nextStep.hasDac and nextStep.hasFft) count += 1;
            }
        }
    }
    const out = map.get("out").?;
    std.debug.print("final: {f} count: {d} numPaths: {d}\n", .{ out, count, out.numPaths });
    if (!(out.hasDac and out.hasFft)) return error.NoSolution;
    return out.numPaths;
}
const SearchLabel = struct {
    label: []const u8,

    const Self = @This();
    pub fn format(self: Self, writer: anytype) !void {
        try writer.print("{s}", .{self.label});
    }
    fn getMinIndex(slice: []SearchLabel, map: std.StringHashMap(SearchStep)) usize {
        std.debug.assert(slice.len > 0);
        var i: usize = 1;
        var minIndex: usize = 0;
        std.debug.assert(map.contains(slice[minIndex].label));
        var minDepth: usize = map.get(slice[minIndex].label).?.depth;
        while (i < slice.len) : (i += 1) {
            std.debug.assert(map.contains(slice[i].label));
            const depth = map.get(slice[i].label).?.depth;
            if (depth < minDepth) {
                minIndex = i;
                minDepth = depth;
            }
        }
        return minIndex;
    }
};
const SearchStep = struct {
    node: SearchLabel,
    hasDac: bool = false,
    hasFft: bool = false,
    numPaths: usize,
    depth: usize,
    sources: std.ArrayList(Source),

    const Config = struct {
        node: SearchLabel,
        source: []const u8,
        hasDac: bool = false,
        hasFft: bool = false,
        depth: usize,
        numPaths: usize,
    };
    const UpdateConfig = struct {
        hasDac: bool = false,
        hasFft: bool = false,
        depth: usize,
        numPaths: usize,
        pub fn format(self: UpdateConfig, writer: anytype) !void {
            try SearchStep.writeDacFft(self.hasDac, self.hasFft, writer);
            try writer.print("d{d},c{d}", .{ self.depth, self.numPaths });
        }
    };
    const Source = struct {
        source: SearchLabel,
        hasDac: bool = false,
        hasFft: bool = false,
        numPaths: usize = 1,
        depth: usize,
        pub fn format(self: Source, writer: anytype) !void {
            try self.source.format(writer);
            try writeDacFft(self.hasDac, self.hasFft, writer);
            try writer.print("d{d},c{d}", .{ self.depth, self.numPaths });
        }
    };
    fn deinit(self: *SearchStep, alloc: std.mem.Allocator) void {
        self.sources.deinit(alloc);
    }
    fn init(alloc: std.mem.Allocator, initial: Config) !SearchStep {
        var sources = try std.ArrayList(Source).initCapacity(alloc, 1);
        errdefer sources.deinit(alloc);
        sources.insertAssumeCapacity(0, .{
            .source = .{ .label = initial.source },
            .depth = initial.depth,
            .hasDac = initial.hasDac,
            .hasFft = initial.hasFft,
            .numPaths = initial.numPaths,
        });
        return .{
            .node = initial.node,
            .sources = sources,
            .depth = initial.depth,
            .hasDac = initial.hasDac,
            .hasFft = initial.hasFft,
            .numPaths = initial.numPaths,
        };
    }
    const UpdateResult = struct {
        shouldRetrigger: bool,
    };
    fn updateSource(self: *_Self, alloc: std.mem.Allocator, source: []const u8, config: UpdateConfig) !UpdateResult {
        for (self.sources.items) |*existingSource| {
            if (std.mem.eql(u8, source, existingSource.*.source.label)) {
                const prior = existingSource.*;
                std.debug.assert(config.hasDac or !prior.hasDac);
                std.debug.assert(config.hasFft or !prior.hasFft);
                existingSource.*.depth = config.depth;
                existingSource.*.hasDac = config.hasDac;
                existingSource.*.hasFft = config.hasFft;
                existingSource.*.numPaths = config.numPaths;
                const numPaths = _getNumPaths(self.sources.items);

                const triggerNewDac = config.hasDac and !self.hasDac;
                const triggerNewFft = config.hasFft and !self.hasFft;
                const triggerNewPaths = config.hasDac == self.hasDac and config.hasFft == self.hasFft and numPaths > self.numPaths;
                const shouldRetrigger = triggerNewDac or triggerNewFft or triggerNewPaths;
                self.depth = _getDepth(self.sources.items);
                self.hasDac = self.hasDac or config.hasDac;
                self.hasFft = self.hasFft or config.hasFft;
                self.numPaths = numPaths;
                return .{ .shouldRetrigger = shouldRetrigger };
            }
        }
        try self.sources.append(alloc, .{
            .source = .{ .label = source },
            .hasDac = config.hasDac,
            .hasFft = config.hasFft,
            .depth = config.depth,
            .numPaths = config.numPaths,
        });
        const numPaths = _getNumPaths(self.sources.items);
        const triggerNewDac = config.hasDac and !self.hasDac;
        const triggerNewFft = config.hasFft and !self.hasFft;
        const triggerNewPaths = config.hasDac == self.hasDac and config.hasFft == self.hasFft and numPaths > self.numPaths;
        const shouldRetrigger = triggerNewDac or triggerNewFft or triggerNewPaths;
        self.depth = _getDepth(self.sources.items);
        self.hasDac = self.hasDac or config.hasDac;
        self.hasFft = self.hasFft or config.hasFft;
        self.numPaths = numPaths;
        return .{ .shouldRetrigger = shouldRetrigger };
    }

    const _Self = @This();
    fn _getDepth(sources: []Source) usize {
        var depth: usize = 0;
        for (sources) |source| depth = @max(depth, source.depth);
        return depth;
    }
    fn _getNumPaths(sources: []Source) usize {
        var anyDac = false;
        var anyFft = false;
        for (sources) |source| {
            if (source.hasDac) anyDac = true;
            if (source.hasFft) anyFft = true;
        }
        var numPaths: usize = 0;
        for (sources) |source| {
            const dacDisallowed = !source.hasDac and anyDac;
            const fftDisallowed = !source.hasFft and anyFft;
            if (!(dacDisallowed or fftDisallowed)) numPaths += source.numPaths;
        }
        return numPaths;
    }
    pub fn writeDacFft(dac: bool, fft: bool, writer: anytype) !void {
        try writer.writeAll("(");
        try writer.writeAll(if (dac) "dac" else "---");
        try writer.writeAll(",");
        try writer.writeAll(if (fft) "fft" else "---");
        try writer.writeAll(")");
    }
    pub fn format(self: _Self, writer: anytype) !void {
        try writer.print("{d},{d}: {s} ", .{ self.depth, self.numPaths, self.node.label });
        try writeDacFft(self.hasDac, self.hasFft, writer);
        try writer.writeAll(" [");
        var firstSource = true;
        for (self.sources.items) |source| {
            if (firstSource) firstSource = false else try writer.writeAll("; ");
            try source.format(writer);
        }
        try writer.writeAll("]");
    }
};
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

    const outNode = "out";
    const outNodes = &[_][]const u8{outNode};
    var paths = try getPathsFrom(alloc, vertices, "you", outNodes, debug);
    defer paths.deinit(alloc);
    defer for (paths.items) |path| alloc.free(path);

    return paths.items.len;
}
fn getPathsFrom(
    alloc: std.mem.Allocator,
    vertices: []SegmentList,
    from: []const u8,
    to: []const []const u8,
    debug: bool,
) !std.ArrayList([]const []const u8) {
    var paths = try std.ArrayList(std.ArrayList([]const u8)).initCapacity(alloc, 1000);
    defer paths.deinit(alloc);
    defer for (paths.items) |*path| path.deinit(alloc);

    const initial = try SegmentList.findInSlice(vertices, from);
    if (debug) std.debug.print("Found initial - {f}\n", .{initial});

    {
        var path = try std.ArrayList([]const u8).initCapacity(alloc, 100);
        errdefer path.deinit(alloc);
        try path.append(alloc, initial.label);
        try paths.append(alloc, path);
    }

    var validPaths = try std.ArrayList([]const []const u8).initCapacity(alloc, 200);
    errdefer validPaths.deinit(alloc);
    errdefer for (validPaths.items) |item| alloc.free(item);

    while (paths.items.len > 0) {
        var top = paths.swapRemove(paths.items.len - 1);
        defer top.deinit(alloc);
        if (debug) {
            std.debug.print("top:", .{});
            for (top.items) |item| std.debug.print(" {s}", .{item});
            std.debug.print("\n", .{});
        }

        const nextEdge = SegmentList.findInSlice(vertices, top.items[top.items.len - 1]) catch {
            continue;
        };
        edgeLoop: for (nextEdge.edges) |out| {
            for (to) |t| {
                if (std.mem.eql(u8, out, t)) {
                    var clone = try top.clone(alloc);
                    defer clone.deinit(alloc);

                    try clone.append(alloc, t);
                    try validPaths.append(alloc, try clone.toOwnedSlice(alloc));
                    continue :edgeLoop;
                }
            }

            if (debug) std.debug.print("append {s}\n", .{out});
            var nextPath = try top.clone(alloc);
            errdefer nextPath.deinit(alloc);
            errdefer for (nextPath.items) |item| alloc.free(item);

            try nextPath.append(alloc, out);
            try paths.append(alloc, nextPath);
        }
    }

    return validPaths;
}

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
fn getExample02(alloc: std.mem.Allocator) ![]u8 {
    return getInputFrom(alloc, "example02.txt");
}
fn getInput(alloc: std.mem.Allocator) ![]u8 {
    return getInputFrom(alloc, "input.txt");
}

test "part 2 should run not be 23" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getInput(alloc);
    defer alloc.free(example);

    const part2 = runPart2For(alloc, example, false) catch |err| {
        _ = runPart2For(alloc, example, true) catch {};
        return err;
    };
    std.testing.expect(23 != part2) catch |err| {
        // _ = runPart2For(alloc, example, true) catch {};
        return err;
    };
}

test "part 2 example should be 2" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample02(alloc);
    defer alloc.free(example);

    const part2 = runPart2For(alloc, example, false) catch |err| {
        _ = runPart2For(alloc, example, true) catch {};
        return err;
    };
    std.testing.expectEqual(2, part2) catch |err| {
        _ = runPart2For(alloc, example, true) catch {};
        return err;
    };
}

test "part 1 should be 636" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part1 = try runPart1For(alloc, input, false);
    try std.testing.expectEqual(636, part1);
}
test "part 1 example should be 5" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = runPart1For(alloc, example, false) catch |err| {
        _ = runPart1For(alloc, example, true) catch {};
        return err;
    };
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
