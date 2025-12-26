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

    _ = maxLoops;
    _ = debug;
    return 0;
}
fn runPart1For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    const lines = try readLines(alloc, input);
    defer alloc.free(lines);

    const config = try Config.parse(alloc, lines);
    defer config.deinit(alloc);

    if (debug) std.debug.print("Parsed {f}\n", .{config});
    return 0;
}

const Block = struct {
    lines: []const []const u8,
    fn deinit(self: Block, alloc: std.mem.Allocator) void {
        alloc.free(self.lines);
    }
    pub fn format(self: Block, writer: anytype) !void {
        for (self.lines) |line| try writer.print("{s}\n", .{line});
    }
    fn takeFrom(alloc: std.mem.Allocator, lines: *std.ArrayList([]const u8)) !Block {
        const block = try lines.toOwnedSlice(alloc);
        errdefer alloc.free(block);
        return .{
            .lines = block,
        };
    }
};
const Grid = struct {
    width: usize,
    length: usize,
    requirements: []const usize,
    fn deinit(self: Grid, alloc: std.mem.Allocator) void {
        alloc.free(self.requirements);
    }
    pub fn format(self: Grid, writer: anytype) !void {
        try writer.print("{d}x{d}:", .{ self.width, self.length });
        for (self.requirements) |requirement| try writer.print(" {d}", .{requirement});
    }
    fn parse(alloc: std.mem.Allocator, line: []const u8) !Grid {
        var begin: usize = 0;
        var end: usize = 0;
        var i: usize = 0;
        var width: usize = 0;
        var length: usize = 0;
        while (i < line.len) : (i += 1) {
            if (line[i] == 'x') {
                end = i;
                width = try std.fmt.parseInt(usize, line[begin..end], 10);
                begin = i + 1;
                break;
            }
        }
        while (i < line.len) : (i += 1) {
            if (line[i] == ':') {
                end = i;
                length = try std.fmt.parseInt(usize, line[begin..end], 10);
                begin = i + 1;
                break;
            }
        }
        std.debug.assert(line[begin] == ' ');
        var numRequirements: usize = 0;
        while (i < line.len) : (i += 1) {
            if (line[i] == ' ') numRequirements += 1;
        }
        begin += 1;
        i = begin;
        var j: usize = 0;
        const requirements = try alloc.alloc(usize, numRequirements);
        errdefer alloc.free(requirements);
        while (i < line.len) : (i += 1) {
            if (line[i] == ' ') {
                end = i;
                requirements[j] = try std.fmt.parseInt(usize, line[begin..end], 10);
                j += 1;
                begin = i + 1;
            }
        }
        end = line.len;
        requirements[j] = try std.fmt.parseInt(usize, line[begin..end], 10);
        return .{
            .width = width,
            .length = length,
            .requirements = requirements,
        };
    }
};
const Config = struct {
    blocks: []const Block,
    grids: []const Grid,
    fn deinit(self: Config, alloc: std.mem.Allocator) void {
        for (self.blocks) |block| block.deinit(alloc);
        alloc.free(self.blocks);
    }
    pub fn format(self: Config, writer: anytype) !void {
        var i: usize = 0;
        while (i < self.blocks.len) : (i += 1) {
            try writer.print("{d}:\n", .{i});
            const block = self.blocks[i];
            try writer.print("{f}\n", .{block});
        }
        for (self.grids) |grid| try writer.print("{f}\n", .{grid});
    }
    fn parse(alloc: std.mem.Allocator, lines: []const []const u8) !Config {
        var blocks = try std.ArrayList(std.ArrayList([]const u8)).initCapacity(alloc, 6);
        defer blocks.deinit(alloc);
        defer for (blocks.items) |*block| block.deinit(alloc);

        var grids = try std.ArrayList(Grid).initCapacity(alloc, 10);
        defer grids.deinit(alloc);

        for (lines) |line| {
            if (line.len > 0 and line[line.len - 1] == ':') {
                try blocks.append(alloc, try std.ArrayList([]const u8).initCapacity(alloc, 4));
            } else if (line.len == 0) {
                continue;
            } else if (line[0] == '.' or line[0] == '#') {
                try blocks.items[blocks.items.len - 1].append(alloc, line);
            } else {
                try grids.append(alloc, try Grid.parse(alloc, line));
            }
        }

        var saveBlocks = try std.ArrayList(Block).initCapacity(alloc, blocks.items.len);
        defer saveBlocks.deinit(alloc);
        errdefer for (saveBlocks.items) |block| block.deinit(alloc);

        for (blocks.items) |*block| try saveBlocks.append(alloc, try Block.takeFrom(alloc, block));
        const resultBlocks = try saveBlocks.toOwnedSlice(alloc);
        errdefer alloc.free(resultBlocks);
        errdefer for (resultBlocks) |resultBlock| resultBlock.deinit(alloc);

        const resultGrids = try grids.toOwnedSlice(alloc);
        errdefer alloc.free(resultGrids);
        errdefer for (resultGrids) |grid| grid.deinit(alloc);

        return .{
            .blocks = resultBlocks,
            .grids = resultGrids,
        };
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

    const part2 = runPart2For(alloc, example, false) catch |err| {
        _ = runPart2For(alloc, example, true) catch {};
        return err;
    };
    _ = part2;
    // std.testing.expectEqual(2, part2) catch |err| {
    //     _ = runPart2For(alloc, example, true) catch {};
    //     return err;
    // };
}

// test "part 1 should be ?" {
//     var gpa = std.heap.DebugAllocator(.{}){};
//     var alloc = gpa.allocator();

//     const input = try getInput(alloc);
//     defer alloc.free(input);

//     const part1 = try runPart1For(alloc, input, false);
//     try std.testing.expectEqual(0, part1);
// }
test "part 1 example should be 2" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = runPart1For(alloc, example, false) catch |err| {
        _ = runPart1For(alloc, example, true) catch {};
        return err;
    };
    std.testing.expectEqual(2, part1) catch |err| {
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
