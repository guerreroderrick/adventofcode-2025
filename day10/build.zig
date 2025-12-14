const std = @import("std");

pub fn main() !void {
    var gpa = std.heap.DebugAllocator(.{}){};
    const alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    // const part1 = try runPart1For(alloc, input, false);
    // std.debug.print("part1: {d}\n", .{part1});

    const part2 = try runPart2For(alloc, input, false);
    std.debug.print("part2: {d}\n", .{part2});
}

fn runPart2BFor(alloc: std.mem.Allocator, input: []u8, debugRow: ?usize, debug: bool) !u64 {
    const configs = try Configuration.parse(alloc, input, debug);
    defer for (configs) |*config| config.deinit(alloc);

    var totalCount: u64 = 0;
    var i: usize = 0;
    for (configs) |config| {
        i += 1;
        const solution = try solveSimpleEquations_getNumOptions(
            alloc,
            config.options,
            config.joltage,
            debugRow == null or debugRow.? == i - 1,
        );
        defer alloc.free(solution);

        std.debug.print("{d}: {d}\n", .{ i, solution[0] });
        for (solution) |val| totalCount += val;
    }
    std.debug.print("total: {d}\n", .{totalCount});
    return error.Incomplete;
    // return totalCount;
}

fn solveSimpleEquations_getNumOptions(
    alloc: std.mem.Allocator,
    vars: []const []const usize,
    values: []const usize,
    debug: bool,
) ![]usize {
    var equations = try Equations.init(alloc, vars, values);
    defer equations.deinit(alloc);

    if (debug) {
        std.debug.print("values:{any} vars:{any}\n", .{ values, vars });
        equations.printMatrix();
    }

    const augmentedRows = try alloc.alloc([]i64, values.len);
    defer alloc.free(augmentedRows);
    for (augmentedRows) |*row| row.* = try alloc.alloc(i64, equations.matrixWidth + 1);
    defer for (augmentedRows) |row| alloc.free(row);

    var i: usize = 0;
    while (i < equations.matrixHeight) : (i += 1) {
        var j: usize = 0;
        const minRowIndex = i * equations.matrixWidth;
        while (j < equations.matrixWidth) : (j += 1) {
            augmentedRows[i][j] = equations.matrix[minRowIndex + j];
        }
        augmentedRows[i][j] = equations.values[i];
    }
    if (debug) {
        std.debug.print("augment:\n", .{});
        for (augmentedRows) |row| std.debug.print("{any}\n", .{row});
    }

    var rowChanged = true;
    while (rowChanged) {
        rowChanged = false;
        std.mem.sort([]usize, augmentedRows, {}, AugmentedMatrixRow.absDescendingRowOrder);
        if (debug) {
            std.debug.print("sort abs descending:\n", .{});
            for (augmentedRows) |row| std.debug.print("{any}\n", .{row});
        }
    }

    std.mem.sort([]usize, augmentedRows, {}, AugmentedMatrixRow.countAscValAsc);
    if (debug) {
        std.debug.print("sort count desc val asc:\n", .{});
        for (augmentedRows) |row| std.debug.print("{any}\n", .{row});
    }

    const valueRanges = try alloc.alloc(Range, vars.len);
    defer alloc.free(valueRanges);
    const valueMax = std.mem.max(usize, values);
    i = 0;
    while (i < vars.len) : (i += 1) {
        valueRanges[i] = .{ .max = valueMax };
    }

    var rangeChanged = true;
    while (rangeChanged) {
        rangeChanged = false;

        i = 0;
        while (i < values.len) : (i += 1) {
            var j: usize = 0;
            const matrixRowBase = i * equations.matrixWidth;
            const value = equations.values[i];
            while (j < equations.matrixWidth) : (j += 1) {
                const cell = equations.matrix[matrixRowBase + j];
                if (cell == 0) continue;
                var otherMinSum: i64 = 0;
                var otherMaxSum: i64 = 0;
                var k: usize = 0;
                while (k < valueRanges.len) : (k += 1) {
                    if (k == j) continue;
                    const otherCell = equations.matrix[matrixRowBase + k];
                    if (otherCell == 0) continue;
                    otherMinSum += @intCast(valueRanges[k].min);
                    otherMaxSum += @intCast(valueRanges[k].max);
                }
                const newMin: i64 = @max(0, value - otherMaxSum);
                const newMax: i64 = @max(0, value - otherMinSum);
                if (newMin > valueRanges[j].min) {
                    valueRanges[j].min = @intCast(newMin);
                    rangeChanged = true;
                }
                if (newMax < valueRanges[j].max) {
                    valueRanges[j].max = @intCast(newMax);
                    rangeChanged = true;
                }
                if (debug) std.debug.print("({d},{d}) {d} {d} : {d} {d} changed:{any}\n", .{
                    i,            j,
                    newMin,       newMax,
                    otherMinSum,  otherMaxSum,
                    rangeChanged,
                });
            }
        }

        const numOptions = Range.getNumOptions(valueRanges);
        if (debug) {
            std.debug.print("{any}\n\t{any} options => {any}\n", .{ valueRanges, numOptions, values });
            equations.printMatrixRanges(valueRanges);
        }
    }

    const numOptions = try Range.getNumOptions(valueRanges);
    var temp = try alloc.alloc(usize, 1);
    errdefer alloc.free(temp);
    temp[0] = numOptions;
    return temp;
}

const Range = struct {
    min: usize = 0,
    max: usize = 0,
    fn getMax(ranges: []Range) ?usize {
        var max: ?usize = null;
        for (ranges) |range| {
            if (max == null or max.? < range.max) {
                max = range.max;
            }
        }
        return max;
    }
    fn getNumOptions(ranges: []Range) !usize {
        var numOptions: usize = 1;
        for (ranges) |range| numOptions = try std.math.mul(usize, numOptions, (range.max - range.min) + 1);
        return numOptions;
    }
};
const AugmentedMatrixRow = struct {
    fn countAscValAsc(_: void, r1: []usize, r2: []usize) bool {
        std.debug.assert(r1.len == r2.len);
        var i: usize = 0;
        var c1: usize = 0;
        var c2: usize = 0;
        while (i < r1.len) : (i += 1) {
            c1 += if (r1[i] == 0) 0 else 1;
            c2 += if (r2[i] == 0) 0 else 1;
        }
        if (c1 < c2) return true;
        if (c1 > c2) return false;
        return r1[r1.len - 1] < r2[r1.len - 1];
    }
    fn absDescendingRowOrder(_: void, r1: []usize, r2: []usize) bool {
        std.debug.assert(r1.len == r2.len);
        const result = _absDescendingRowOrder(r1, r2);
        // std.debug.print("{any} < {any} = {any}\n", .{ r1, r2, result });
        return result;
    }
    fn _absDescendingRowOrder(r1: []usize, r2: []usize) bool {
        var i: usize = 0;
        while (i < r1.len) : (i += 1) {
            const v1 = @abs(r1[i]);
            const v2 = @abs(r2[i]);
            if (v1 > v2) return true;
            if (v1 < v2) return false;
        }
        return false;
    }
};

const Equations = struct {
    equations: []IndexList,
    values: []const i64,
    matrixWidth: usize,
    matrixHeight: usize,
    matrix: []const i64,
    const IndexList = std.ArrayList(usize);
    fn deinit(self: *Equations, alloc: std.mem.Allocator) void {
        alloc.free(self.matrix);
        alloc.free(self.values);
        for (self.equations) |*equ| equ.deinit(alloc);
        alloc.free(self.equations);
    }
    fn init(alloc: std.mem.Allocator, vars: []const []const usize, values: []const usize) !Equations {
        var equations = try alloc.alloc(std.ArrayList(usize), values.len);
        errdefer for (equations) |*equ| equ.deinit(alloc);
        for (equations) |*equ| equ.* = try std.ArrayList(usize).initCapacity(alloc, values.len);

        var i: usize = 0;
        while (i < vars.len) : (i += 1) {
            const @"var" = vars[i];
            for (@"var") |val| try equations[val].append(alloc, i);
        }
        const valuesCopy = try alloc.alloc(i64, values.len);
        errdefer alloc.free(valuesCopy);
        i = 0;
        while (i < values.len) : (i += 1) valuesCopy[i] = @intCast(values[i]);

        const matrixWidth = vars.len;
        const matrixHeight = values.len;
        const matrix = try alloc.alloc(i64, matrixWidth * matrixHeight);
        errdefer alloc.free(matrix);
        i = 0;
        // std.debug.print("{d} x {d}\n", .{ vars.len, values.len });
        while (i < matrixHeight) : (i += 1) {
            var j: usize = 0;
            const equ = equations[i];
            var equIndex: usize = 0;
            // std.debug.print("{d}: {any}\n", .{ i, equ });
            while (j < matrixWidth) : (j += 1) {
                const mIndex = i * matrixWidth + j;
                if (equIndex >= equ.items.len or j < equ.items[equIndex]) {
                    matrix[mIndex] = 0;
                } else {
                    matrix[mIndex] = 1;
                    equIndex += 1;
                }
            }
        }

        return .{
            .equations = equations,
            .values = valuesCopy,
            .matrixWidth = matrixWidth,
            .matrixHeight = matrixHeight,
            .matrix = matrix,
        };
    }
    fn printMatrix(self: Equations) void {
        var i: usize = 0;
        const width = self.matrixWidth;
        while (i < self.matrixHeight) : (i += 1) {
            std.debug.print("[{any}]\n", .{self.matrix[i * width .. (i + 1) * width]});
        }
    }
    fn printMatrixRanges(self: Equations, ranges: []Range) void {
        std.debug.assert(self.matrixWidth == ranges.len);
        var i: usize = 0;
        while (i < self.matrixHeight) : (i += 1) {
            std.debug.print("[", .{});
            var j: usize = 0;
            const matrixRowBase = i * self.matrixWidth;
            while (j < self.matrixWidth) : (j += 1) {
                if (self.matrix[matrixRowBase + j] == 0) {
                    std.debug.print(" 0:[-,-]", .{});
                } else {
                    std.debug.print(" {d}:[{d},{d}]", .{ self.matrix[matrixRowBase + j], ranges[j].min, ranges[j].max });
                }
            }
            std.debug.print(" ] = {d}\n", .{self.values[i]});
        }
    }
    const letters = "abcdefghijklmnopqrstuvwxyz";
    pub fn format(self: Equations, writer: anytype) !void {
        std.debug.assert(self.equations.len == self.values.len);
        try writer.writeAll("{");
        var i: usize = 0;
        while (i < self.equations.len) : (i += 1) {
            const equ = self.equations[i];
            const val = self.values[i];
            try writer.print(" {d} =", .{val});
            for (equ.items) |@"var"| try writer.print(" + {c}", .{letters[@"var"]});
            try writer.writeAll("; ");
        }
        try writer.writeAll("}");
    }
};

fn runPart2For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    const configs = try Configuration.parse(alloc, input, debug);
    defer for (configs) |*config| config.deinit(alloc);

    var totalCount: u64 = 0;
    var start = try std.time.Timer.start();
    const started = start.read();
    var i: usize = 0;
    for (configs) |config| {
        i += 1;
        if (debug) std.debug.print("test config {d} of {d}\n", .{ i, configs.len });
        const count = try config.findMinPressesForJoltage(
            alloc,
            i,
            &start,
            started,
            10 * 60_000,
            debug,
        );
        totalCount += count;
    }
    return totalCount;
}
fn runPart1For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    const configs = try Configuration.parse(alloc, input, debug);
    defer for (configs) |*config| config.deinit(alloc);

    var totalCount: u64 = 0;
    var start = try std.time.Timer.start();
    const started = start.read();
    var i: usize = 0;
    for (configs) |config| {
        i += 1;
        if (debug) std.debug.print("test config {d} of {d}\n", .{ i, configs.len });
        const count = try config.findMinPressesForLights(
            alloc,
            i,
            &start,
            started,
            60 * 60_000,
            debug,
        );
        totalCount += count;
    }
    return totalCount;
}

const Configuration = struct {
    line: []const u8,
    numLights: usize,
    requirement: []const usize,
    options: []const []const usize,
    joltage: []const usize,
    fn deinit(self: *Configuration, alloc: std.mem.Allocator) void {
        alloc.free(self.joltage);
        for (self.options) |optionButtons| alloc.free(optionButtons);
        alloc.free(self.options);
        alloc.free(self.requirement);
        alloc.free(self.line);
    }
    fn parse(alloc: std.mem.Allocator, input: []u8, debug: bool) ![]Configuration {
        const lines = try readLines(alloc, input);
        defer alloc.free(lines);

        var list = try std.ArrayList(Configuration).initCapacity(alloc, 200);
        defer {
            for (list.items) |*config| config.deinit(alloc);
            list.deinit(alloc);
        }

        for (lines) |line| {
            try list.append(alloc, try parseLine(alloc, line, debug));
        }
        return list.toOwnedSlice(alloc);
    }
    fn parseLine(alloc: std.mem.Allocator, line: []const u8, debug: bool) !Configuration {
        const copyLine = try alloc.alloc(u8, line.len);
        errdefer alloc.free(copyLine);
        @memcpy(copyLine, line);

        const buttonEnd = std.mem.indexOfScalar(u8, line, ']') orelse return error.InvalidInput;
        var i: usize = 1;
        var numLightsOn: usize = 0;
        const numLights = buttonEnd - 1;
        while (i < buttonEnd) : (i += 1) {
            if (line[i] == '#') numLightsOn += 1;
        }
        var requirement = try alloc.alloc(usize, numLightsOn);
        errdefer alloc.free(requirement);

        i = 1;
        var j: usize = 0;
        while (i < buttonEnd) : (i += 1) {
            if (line[i] == '#') {
                requirement[j] = i - 1;
                j += 1;
            }
        }

        const optionsEnd = std.mem.indexOfScalar(u8, line, '{') orelse return error.InvalidInput;
        var buttonHolder = try std.ArrayList(std.ArrayList(usize)).initCapacity(alloc, 10);
        defer {
            for (buttonHolder.items) |*holder| holder.deinit(alloc);
            buttonHolder.deinit(alloc);
        }

        while (i < optionsEnd) : (i += 1) {
            const optionStart = std.mem.indexOfScalarPos(u8, line, i, '(') orelse break;
            const optionEnd = std.mem.indexOfScalarPos(u8, line, optionStart, ')') orelse return error.InvalidInput;
            const buttons = line[optionStart + 1 .. optionEnd];

            var buttonIter = std.mem.splitScalar(u8, buttons, ',');
            var buttonNext = buttonIter.next();
            try buttonHolder.append(alloc, try std.ArrayList(usize).initCapacity(alloc, 10));
            while (buttonNext) |button| : (buttonNext = buttonIter.next()) {
                const buttonNum = try std.fmt.parseInt(usize, button, 10);
                try buttonHolder.items[buttonHolder.items.len - 1].append(alloc, buttonNum);
            }
            i = optionEnd;
        }
        const options = try alloc.alloc([]const usize, buttonHolder.items.len);

        i = 0;
        for (buttonHolder.items) |*buttons| {
            const optionButtons = try alloc.alloc(usize, buttons.items.len);
            errdefer alloc.free(optionButtons);
            @memcpy(optionButtons, buttons.items);

            options[i] = optionButtons;
            i += 1;
        }
        errdefer {
            for (options) |option| alloc.free(option);
        }

        const joltageEnd = std.mem.indexOfScalar(u8, line, '}') orelse return error.InvalidInput;
        const joltageSlice = line[optionsEnd + 1 .. joltageEnd];
        var joltageList = try std.ArrayList(usize).initCapacity(alloc, 10);
        defer joltageList.deinit(alloc);

        var joltageIter = std.mem.splitScalar(u8, joltageSlice, ',');
        var joltageNext = joltageIter.next();
        while (joltageNext) |val| : (joltageNext = joltageIter.next()) {
            const joltageNum = try std.fmt.parseInt(usize, val, 10);
            try joltageList.append(alloc, joltageNum);
        }

        const joltage = try joltageList.toOwnedSlice(alloc);
        errdefer alloc.free(joltage);

        if (debug) std.debug.print("{s} line numLights:{d} req:{any} options:{any} joltage:{any}\n", .{ copyLine, numLights, requirement, options, joltage });

        return .{
            .numLights = numLights,
            .line = copyLine,
            .requirement = requirement,
            .options = options,
            .joltage = joltage,
        };
    }

    fn findMinPressesForLights(
        self: Configuration,
        alloc: std.mem.Allocator,
        configNum: usize,
        start: *std.time.Timer,
        started: u64,
        maxTimeMs: u64,
        debug: bool,
    ) !u64 {
        const initialState = try LightsState.init(alloc, self.numLights);
        if (initialState.matches(self.requirement)) return 0;

        var tests = try std.ArrayList(LightsState).initCapacity(alloc, 1000);
        defer {
            for (tests.items) |t| t.deinit(alloc);
            tests.deinit(alloc);
        }

        try tests.append(alloc, initialState);

        var last = start.read();
        var i: usize = 0;
        var timerPrinted = false;
        while (tests.items.len > 0) {
            var state = tests.orderedRemove(0);
            defer state.deinit(alloc);

            var optionIndex: usize = 0;
            for (self.options) |option| {
                if (state.lastOptionIndex) |oi| if (oi == optionIndex) {
                    optionIndex += 1;
                    continue;
                };
                const nextState = try state.press(alloc, option, optionIndex);
                errdefer nextState.deinit(alloc);
                optionIndex += 1;

                if (debug) std.debug.print("numTests:{d}\n", .{tests.items.len});
                if (debug) std.debug.print("state:{f} -> {any} => {f}\n", .{ state, option, nextState });
                if (nextState.containsLoop()) {
                    if (debug) std.debug.print("skip loop:{f}\n", .{nextState});
                    nextState.deinit(alloc);
                    continue;
                }
                try tests.append(alloc, nextState);
                if (nextState.matches(self.requirement)) {
                    if (timerPrinted) std.debug.print("\n", .{});
                    std.debug.print("[{d}] found solution {f} after {d}\n", .{ configNum, nextState, nextState.numPresses });
                    return nextState.numPresses;
                }
            }

            const now = start.read();
            if (now - last > std.time.ns_per_s) {
                last = now;
                std.debug.print("\r[{d}] tests.len:{d} lastState:{f}\t\t", .{ configNum, tests.items.len, state });
                timerPrinted = true;
            }
            if (now - started > std.time.ns_per_ms * maxTimeMs) {
                if (timerPrinted) std.debug.print("\n", .{});
                std.debug.print("Exiting Early after timeout!\n", .{});
                return error.TimerExceeded;
            }
            i += 1;
            if (i > 1000000) {
                if (timerPrinted) std.debug.print("\n", .{});
                std.debug.print("Exiting early for loop counter.\n", .{});
                return error.LoopCounterExceeded;
            }
        }
        return 0;
    }

    fn findMinPressesForJoltage(
        self: Configuration,
        alloc: std.mem.Allocator,
        configNum: usize,
        start: *std.time.Timer,
        started: u64,
        maxTimeMs: u64,
        debug: bool,
    ) !u64 {
        const initialState = try JoltageState.init(alloc, self.joltage.len);
        const initialCompare = try initialState.compare(self.joltage);
        if (initialCompare == 0) return 0;
        if (initialCompare > 0) return error.InvalidInput;

        var tests = try std.ArrayList(JoltageState).initCapacity(alloc, 1000);
        defer {
            for (tests.items) |t| t.deinit(alloc);
            tests.deinit(alloc);
        }

        try tests.append(alloc, initialState);
        var map = std.HashMap(
            []const usize,
            usize,
            struct {
                const Self = @This();
                pub fn hash(_: Self, key: []const usize) u64 {
                    var h = std.hash.Wyhash.init(0);
                    h.update(std.mem.sliceAsBytes(key));
                    return h.final();
                }
                pub fn eql(_: Self, k1: []const usize, k2: []const usize) bool {
                    return std.mem.eql(usize, k1, k2);
                }
            },
            std.hash_map.default_max_load_percentage,
        ).init(alloc);
        defer {
            var iter = map.iterator();
            var next = iter.next();
            while (next) |entry| : (next = iter.next()) {
                // alloc.free(entry.value_ptr.*);
                alloc.free(entry.key_ptr.*);
            }
            map.deinit();
        }

        var last = start.read();
        var i: usize = 0;
        var timerPrinted = false;
        while (tests.items.len > 0) {
            std.mem.sort(JoltageState, tests.items, self.joltage, JoltageState.lessThan);
            var state = tests.orderedRemove(0);
            defer state.deinit(alloc);

            var optionIndex: usize = 0;
            for (self.options) |option| {
                const nextState = try state.press(alloc, option);
                errdefer nextState.deinit(alloc);
                optionIndex += 1;

                // if (debug) std.debug.print("numTests:{d} for {any}\n", .{ tests.items.len, self.joltage });
                if (debug) std.debug.print("state:{f} -> {any} => {f}\n", .{ state, option, nextState });
                const compare = try nextState.compare(self.joltage);
                if (compare > 0) {
                    if (debug) std.debug.print("discard too high {f} -> {any}\n", .{ nextState, self.joltage });
                    nextState.deinit(alloc);
                    continue;
                }

                if (map.contains(nextState.joltage)) {
                    const val = map.getPtr(nextState.joltage);
                    if (val.?.* <= nextState.numPresses) {
                        if (debug) std.debug.print("discard: existing has same or better presses\n", .{});
                        nextState.deinit(alloc);
                        continue;
                    }
                    if (debug) std.debug.print("update numPresses {any} from {d} to {d}\n", .{
                        nextState.joltage,
                        val.?.*,
                        nextState.numPresses,
                    });
                    val.?.* = nextState.numPresses;
                } else {
                    const key = try alloc.alloc(usize, nextState.joltage.len);
                    errdefer alloc.free(key);

                    @memcpy(key, nextState.joltage);
                    try map.put(key, nextState.numPresses);
                }
                try tests.append(alloc, nextState);
                if (compare == 0) {
                    if (timerPrinted) std.debug.print("\n", .{});
                    std.debug.print("[{d}] found solution {f} after {d}\n", .{ configNum, nextState, nextState.numPresses });
                    return nextState.numPresses;
                }
            }

            const now = start.read();
            if (now - last > std.time.ns_per_s) {
                last = now;
                std.debug.print("\r[{d}] tests.len:{d} lastState:{f} for {any}\t\t", .{
                    configNum,
                    tests.items.len,
                    state,
                    self.joltage,
                });
                timerPrinted = true;
            }
            if (now - started > std.time.ns_per_ms * maxTimeMs) {
                if (timerPrinted) std.debug.print("\n", .{});
                std.debug.print("Exiting Early after timeout!\n", .{});
                return error.TimerExceeded;
            }
            i += 1;
            if (i > 1000_000_000) {
                if (timerPrinted) std.debug.print("\n", .{});
                std.debug.print("Exiting early for loop counter.\n", .{});
                return error.LoopCounterExceeded;
            }
        }
        return 0;
    }
};
const JoltageState = struct {
    joltage: []usize,
    numPresses: usize = 0,
    fn deinit(self: JoltageState, alloc: std.mem.Allocator) void {
        alloc.free(self.joltage);
    }
    fn init(alloc: std.mem.Allocator, num: usize) !JoltageState {
        const joltage = try alloc.alloc(usize, num);
        errdefer alloc.free(joltage);

        @memset(joltage, 0);
        return .{
            .joltage = joltage,
        };
    }
    pub fn format(self: JoltageState, writer: anytype) !void {
        try writer.print("{d}{{{any}}}", .{ self.numPresses, self.joltage });
    }
    fn lessThan(required: []const usize, s1: JoltageState, s2: JoltageState) bool {
        var sumRequired: i64 = 0;
        for (required) |r| sumRequired += @as(i64, @intCast(r));
        var sum1: i64 = 0;
        for (s1.joltage) |j| sum1 += @as(i64, @intCast(j));
        var sum2: i64 = 0;
        for (s2.joltage) |j| sum2 += @as(i64, @intCast(j));
        const d1: i64 = @as(i64, @intCast(@abs(sum1 - sumRequired)));
        const d2: i64 = @as(i64, @intCast(@abs(sum1 - sumRequired)));
        if (d1 != d2) return d1 < d2;

        return s1.numPresses < s2.numPresses;
    }
    fn compare(self: JoltageState, requiredJoltage: []const usize) !i8 {
        if (self.joltage.len != requiredJoltage.len) return error.InvalidInput;
        var i: usize = 0;
        var allEqual = true;
        while (i < requiredJoltage.len) : (i += 1) {
            const j = requiredJoltage[i];
            const s = self.joltage[i];
            if (s > j) return 1;
            if (s < j) allEqual = false;
        }
        return if (allEqual) 0 else -1;
    }
    fn press(self: JoltageState, alloc: std.mem.Allocator, buttons: []const usize) !JoltageState {
        const joltage = try alloc.alloc(usize, self.joltage.len);
        errdefer alloc.free(joltage);

        var i: usize = 0;
        while (i < joltage.len) : (i += 1) {
            const buttonIndex = std.mem.indexOfScalar(usize, buttons, i);
            const add: usize = if (buttonIndex) |_| 1 else 0;
            joltage[i] = self.joltage[i] + add;
        }
        return .{
            .joltage = joltage,
            .numPresses = self.numPresses + 1,
        };
    }
};
const LightsState = struct {
    lights: []bool,
    lastOptionIndex: ?usize = null,
    numPresses: usize = 0,
    loopTests: [][]bool,
    fn deinit(self: LightsState, alloc: std.mem.Allocator) void {
        for (self.loopTests) |prev| alloc.free(prev);
        alloc.free(self.loopTests);
        alloc.free(self.lights);
    }
    fn init(alloc: std.mem.Allocator, num: usize) !LightsState {
        const lights = try alloc.alloc(bool, num);
        errdefer alloc.free(lights);

        @memset(lights, false);
        const empty = try alloc.alloc([]bool, 0);
        errdefer alloc.free(empty);

        return .{
            .lights = lights,
            .loopTests = empty,
        };
    }
    fn containsLoop(self: LightsState) bool {
        var i: usize = 1;
        const last = self.loopTests[self.loopTests.len - 1];
        while (i < self.loopTests.len - 1) : (i += 1) {
            const testLoop = self.loopTests[self.loopTests.len - 1 - i];
            if (std.mem.eql(bool, last, testLoop)) return true;
        }
        return false;
    }
    fn matches(self: LightsState, requirement: []const usize) bool {
        var r: usize = 0;
        var i: usize = 0;
        while (r < requirement.len) : (r += 1) {
            const nextRequired = requirement[r];
            while (i < nextRequired) : (i += 1) {
                std.debug.assert(i < self.lights.len);
                if (self.lights[i]) return false;
            }
            if (!self.lights[i]) return false;
            i += 1;
        }
        while (i < self.lights.len) : (i += 1) {
            if (self.lights[i]) return false;
        }
        return true;
    }
    fn press(self: LightsState, alloc: std.mem.Allocator, buttons: []const usize, optionIndex: usize) !LightsState {
        const lights = try alloc.alloc(bool, self.lights.len);
        errdefer alloc.free(lights);
        @memcpy(lights, self.lights);

        for (buttons) |button| lights[button] = !lights[button];

        var loopTests = try alloc.alloc([]bool, self.loopTests.len + 1);
        var i: usize = 0;
        errdefer {
            var j: usize = 0;
            while (j < i) : (j += 1) alloc.free(loopTests[j]);
            alloc.free(loopTests);
        }
        while (i < self.loopTests.len) : (i += 1) {
            const priorTest = try alloc.alloc(bool, lights.len);
            errdefer alloc.free(priorTest);

            @memcpy(priorTest, self.loopTests[i]);
            loopTests[i] = priorTest;
        }
        const lastTest = try alloc.alloc(bool, lights.len);
        errdefer alloc.free(lastTest);

        @memcpy(lastTest, lights);
        loopTests[i] = lastTest;
        i += 1;
        return .{
            .lights = lights,
            .lastOptionIndex = optionIndex,
            .numPresses = self.numPresses + 1,
            .loopTests = loopTests,
        };
    }
    pub fn format(self: LightsState, writer: anytype) !void {
        try writer.print("{d}[", .{self.numPresses});
        for (self.lights) |light| try writer.writeAll(if (light) "#" else ".");
        try writer.writeAll("]");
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

test "part 2 b should run for input" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const part2 = runPart2BFor(alloc, input, 0, true) catch |err| {
        _ = runPart2BFor(alloc, input, null, true) catch {};
        return err;
    };
    std.testing.expectEqual(1, part2) catch |err| {
        _ = runPart2BFor(alloc, input, null, true) catch {};
        return err;
    };
}

test "part 2 b example should be 33" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    // const part2 = runPart2BFor(alloc, example, null, false) catch |err| {
    //     _ = runPart2BFor(alloc, example, null, true) catch {};
    //     return err;
    // };
    // std.testing.expectEqual(33, part2) catch |err| {
    //     _ = runPart2BFor(alloc, example, null, true) catch {};
    //     return err;
    // };
}
test "part 2 example should be 33" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part2 = try runPart2For(alloc, example, false);
    std.testing.expectEqual(33, part2) catch |err| {
        _ = runPart2For(alloc, example, true) catch {};
        return err;
    };
}

// test "part 1 should be 441" {
//     var gpa = std.heap.DebugAllocator(.{}){};
//     var alloc = gpa.allocator();

//     const input = try getInput(alloc);
//     defer alloc.free(input);

//     const part1 = try runPart1For(alloc, input, false);
//     try std.testing.expectEqual(441, part1);
// }
test "part 1 example should be 7" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const part1 = try runPart1For(alloc, example, false);
    std.testing.expectEqual(7, part1) catch |err| {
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
