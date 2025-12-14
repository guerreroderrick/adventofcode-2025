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

const Equation = struct {
    values: []u64 = undefined,
    operation: u8,

    const Self = @This();
    fn init(self: *Self, alloc: std.mem.Allocator, size: usize) !void {
        self.values = try alloc.alloc(u64, size);
    }
    fn deinit(self: *Self, alloc: std.mem.Allocator) void {
        alloc.free(self.values);
    }
    fn swapValues(self: *Self, alloc: std.mem.Allocator, newValues: []u64) !void {
        alloc.free(self.values);
        self.values = newValues;
    }
    fn calculate(self: Self) !u64 {
        return switch (self.operation) {
            '+' => self.calcSum(),
            '*' => self.calcProduct(),
            else => error.InvalidOperation,
        };
    }
    fn calcSum(self: Self) u64 {
        var result: u64 = 0;
        for (self.values) |value| result += value;
        return result;
    }
    fn calcProduct(self: Self) u64 {
        var result: u64 = 1;
        for (self.values) |value| result *= value;
        return result;
    }
    fn parseInput(alloc: std.mem.Allocator, input: []u8, debug: bool) ![]Equation {
        var rows = try std.ArrayList(std.ArrayList(u64)).initCapacity(alloc, 1000);
        defer {
            for (rows.items) |*inner| inner.deinit(alloc);
            rows.deinit(alloc);
        }

        var rowIter = std.mem.splitAny(u8, input, "\r\n");
        var rowNext = rowIter.next();
        var numEquations: usize = 0;
        while (rowNext) |row| : (rowNext = rowIter.next()) {
            if (row.len == 0) continue;

            var valIter = std.mem.splitAny(u8, row, " \r");
            var valNext = valIter.next();
            var rowNumbers = try std.ArrayList(u64).initCapacity(alloc, 1000);
            errdefer rowNumbers.deinit(alloc);

            var foundOperator = false;
            while (valNext) |next| : (valNext = valIter.next()) {
                if (next.len == 0) continue;

                if (next[0] == '*' or next[0] == '+') {
                    foundOperator = true;
                    break;
                }
                const value = try std.fmt.parseInt(u64, next, 10);
                try rowNumbers.append(alloc, value);
            }

            if (foundOperator) break;
            if (rows.items.len == 0) {
                numEquations = rowNumbers.items.len;
                if (debug) std.debug.print("numEquations = {d}\n", .{numEquations});
            }
            if (debug) std.debug.print("row: {s}\n", .{row});
            try rows.append(alloc, rowNumbers);
        }

        const equations = try alloc.alloc(Equation, numEquations);
        errdefer {
            for (equations) |*inner| inner.deinit(alloc);
            alloc.free(equations);
        }
        for (equations) |*equation| {
            try equation.init(alloc, rows.items.len);
        }

        while (rowNext) |row| : (rowNext = rowIter.next()) {
            if (row.len == 0) continue;

            if (debug) std.debug.print("oprow: {s}\n", .{row});
            var valIter = std.mem.splitAny(u8, row, " \r");
            var valNext = valIter.next();
            var i: usize = 0;
            while (valNext) |next| : (valNext = valIter.next()) {
                if (next.len == 0) continue;

                equations[i].operation = next[0];
                i += 1;
            }
        }

        var rowNum: usize = 0;
        while (rowNum < rows.items.len) : (rowNum += 1) {
            const row = rows.items[rowNum];
            var eqNum: usize = 0;
            while (eqNum < numEquations) : (eqNum += 1) {
                equations[eqNum].values[rowNum] = row.items[eqNum];
            }
        }
        return equations;
    }
    fn parseCephalapodInput(alloc: std.mem.Allocator, input: []u8, debug: bool) ![]Equation {
        var rows = try std.ArrayList([]u8).initCapacity(alloc, 100);
        defer {
            for (rows.items) |*row| alloc.free(row.*);
            rows.deinit(alloc);
        }

        var rowIter = std.mem.splitAny(u8, input, "\r\n");
        var rowNext = rowIter.next();
        while (rowNext) |next| : (rowNext = rowIter.next()) {
            if (next.len == 0) continue;

            const row = try alloc.alloc(u8, next.len);
            errdefer alloc.free(row);

            @memcpy(row, next);
            try rows.append(alloc, row);
        }
        var equations = try std.ArrayList(Equation).initCapacity(alloc, 1000);
        errdefer {
            for (equations.items) |*equation| equation.deinit(alloc);
            equations.deinit(alloc);
        }

        var values = try std.ArrayList(u64).initCapacity(alloc, 20);
        defer values.deinit(alloc);

        var operation: u8 = 0;
        var ix: usize = 0;
        while (ix < rows.items[0].len) : (ix += 1) {
            const x = rows.items[0].len - 1 - ix;
            var allBlank = true;
            var y: usize = 0;
            var num: u64 = 0;
            while (y < rows.items.len) : (y += 1) {
                const c = rows.items[y][x];
                if (c == ' ') continue;
                allBlank = false;
                switch (c) {
                    '*', '+' => operation = c,
                    '0'...'9' => num = num * 10 + (c - '0'),
                    else => return error.InvalidInput,
                }
            }
            if (num > 0) try values.append(alloc, num);
            if (allBlank) {
                var equation = Equation{ .operation = operation };
                try equation.init(alloc, values.items.len);
                @memcpy(equation.values, values.items);
                try equations.append(alloc, equation);

                values.clearRetainingCapacity();
                operation = 0;
            }
        }
        {
            var equation = Equation{ .operation = operation };
            try equation.init(alloc, values.items.len);
            @memcpy(equation.values, values.items);
            try equations.append(alloc, equation);
        }

        if (debug) for (equations.items) |equation| std.debug.print("{any}\n", .{equation});
        return equations.toOwnedSlice(alloc);
    }
};

fn runPart2For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    const equations = try Equation.parseCephalapodInput(alloc, input, debug);
    defer {
        for (equations) |*equation| equation.deinit(alloc);
        alloc.free(equations);
    }

    var sum: u64 = 0;
    for (equations) |equation| {
        const result = try equation.calculate();
        if (debug) std.debug.print("calc: {any} => {d}\n", .{ equation, result });
        sum += result;
    }

    if (debug) std.debug.print("{any} {d}\n", .{ equations, sum });
    return sum;
}
fn runPart1For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    const equations = try Equation.parseInput(alloc, input, debug);
    defer {
        for (equations) |*equation| equation.deinit(alloc);
        alloc.free(equations);
    }

    var sum: u64 = 0;
    for (equations) |equation| {
        const result = try equation.calculate();
        if (debug) std.debug.print("calc: {any} => {d}\n", .{ equation, result });
        sum += result;
    }

    if (debug) std.debug.print("{any} {d}\n", .{ equations, sum });
    return sum;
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

test "part 2 example should be 3263827" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = try runPart2For(alloc, example, true);
    try std.testing.expectEqual(3263827, part1);
}
test "part 1 should be 6295830249262" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part1 = try runPart1For(alloc, input, false);
    try std.testing.expectEqual(6295830249262, part1);
}
test "part 1 example should be 4277556" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = try runPart1For(alloc, example, false);
    try std.testing.expectEqual(4277556, part1);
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
