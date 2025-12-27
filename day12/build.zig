const std = @import("std");

pub fn main() !void {
    var gpa = std.heap.DebugAllocator(.{}){};
    const alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const example = try getExample(alloc);
    defer alloc.free(example);

    const maxIterations = 1_000;
    const exampleP1 = try runPart1For(alloc, example, maxIterations, false);
    std.debug.print("example: {d}\n", .{exampleP1});

    const part1 = try runPart1For(alloc, input, maxIterations, false);
    std.debug.print("part1: {d}\n", .{part1});

    // const part2 = try runPart2For(alloc, input, false);
    // std.debug.print("part2: {d}\n", .{part2});
}

fn runPart2For(alloc: std.mem.Allocator, input: []u8, debug: bool) !u64 {
    const maxLoops = 10_000;

    const lines = try readLines(alloc, input);
    defer alloc.free(lines);

    _ = maxLoops;
    _ = debug;
    return 0;
}
fn runPart1For(alloc: std.mem.Allocator, input: []u8, maxIterations: usize, debug: bool) !u64 {
    const lines = try readLines(alloc, input);
    defer alloc.free(lines);

    const config = try Config.parse(alloc, lines);
    defer config.deinit(alloc);
    // if (debug) std.debug.print("Parsed {f}\n", .{config});

    const buckets = try alloc.alloc([]Block, config.blocks.len);
    @memset(buckets, &[_]Block{});
    defer alloc.free(buckets);
    defer for (buckets) |bucket| {
        Block.deinitSlice(alloc, bucket);
        alloc.free(bucket);
    };

    var i: usize = 0;
    while (i < buckets.len) : (i += 1) {
        buckets[i] = try config.blocks[i].permute(alloc);
    }

    // if (debug) {
    // std.debug.print("Buckets:\n", .{});
    // i = 0;
    // while (i < buckets.len) : (i += 1) {
    //     const bucket = buckets[i];
    //     std.debug.print("bucket {d}\n", .{i});
    //     for (bucket) |block| std.debug.print("{f}\n", .{block});
    // }
    // }
    // for (config.grids) |grid| {
    //     const placements = grid.countRotations(buckets, false);
    //     std.debug.print("Grid: {f} rotation placements: {any}\n", .{ grid, placements });
    //     // all of the input requirements are overflows.....................
    // }
    var count: usize = 0;
    for (config.grids) |grid| {
        if (debug) {
            std.debug.print("Grid: {f}\n", .{grid});
        } else {
            std.debug.print("Grid: {f}...", .{grid});
        }
        const arrangeable = grid.arrange(alloc, buckets, maxIterations, false) catch |err| arrangeCatch: {
            switch (err) {
                error.MaxIterationsExceeded => {
                    std.debug.print("Max iterations exceeded!!!\n", .{});
                    break :arrangeCatch false;
                },
                else => return err,
            }
        };
        if (!debug) std.debug.print(" arrangeable = {any}\n", .{arrangeable});
        if (arrangeable) count += 1;
    }
    return count;
}

const Block = struct {
    lines: []const []u8,
    bitLines: []const u64,
    numDots: u64,
    fn deinit(self: Block, alloc: std.mem.Allocator) void {
        for (self.lines) |line| alloc.free(line);
        alloc.free(self.lines);
        alloc.free(self.bitLines);
    }
    fn deinitSlice(alloc: std.mem.Allocator, slice: []Block) void {
        for (slice) |block| block.deinit(alloc);
    }
    fn place(
        self: Block,
        alloc: std.mem.Allocator,
        widthOffset: u64,
        lengthOffset: usize,
        board: []u64,
        endValue: u64,
        debug: bool,
    ) !void {
        const minBoardLine = lengthOffset;
        const maxBoardLine = self.lines.len + lengthOffset;
        if (maxBoardLine > board.len) return error.CannotPlace_LengthOffsetTooLarge;

        const lines = board[minBoardLine..maxBoardLine];
        if (debug) {
            std.debug.print("Place onto {any}[{d}..{d}]:\n{f}", .{ board, minBoardLine, maxBoardLine, self });
        }
        const values = try alloc.alloc(u64, self.lines.len);
        defer alloc.free(values);

        var i: usize = 0;
        const widthShift = try std.math.powi(u64, 2, widthOffset);
        while (i < values.len) : (i += 1) {
            const shifted = @mulWithOverflow(self.bitLines[i], widthShift);
            if (shifted.@"1" == 1) return error.CannotPlace_OverFlow;
            const value = shifted.@"0";
            if (value >= endValue) return error.CannotPlace_ShiftTooFar;
            values[i] = value;
            if (lines[i] & value != 0) {
                // std.debug.print("Conflict: {d} & {d} = {d}\n", .{ lines[i], value, lines[i] & value });
                return error.CannotPlace_Conflict;
            }
        }
        i = 0;
        while (i < values.len) : (i += 1) {
            lines[i] |= values[i];
        }
        if (debug) {
            std.debug.print("Overwrite lines [{d}..{d}] to {any}:\n", .{ minBoardLine, maxBoardLine, lines });
        }
    }
    pub fn format(self: Block, writer: anytype) !void {
        std.debug.assert(self.lines.len == self.bitLines.len);
        var i: usize = 0;
        while (i < self.lines.len) : (i += 1) {
            try writer.print("{s}\t{d}\n", .{ self.lines[i], self.bitLines[i] });
        }
    }
    fn cloneFromSlice(alloc: std.mem.Allocator, block: []const []const u8) !Block {
        var clone = try alloc.alloc([]u8, block.len);
        @memset(clone, &[0]u8{});
        errdefer alloc.free(clone);
        errdefer for (clone) |e| alloc.free(e);

        var i: usize = 0;
        while (i < clone.len) : (i += 1) {
            clone[i] = try alloc.alloc(u8, block[i].len);
            @memcpy(clone[i], block[i]);
        }
        return _takeFromSlice(alloc, clone);
    }
    fn takeFromArrayList(alloc: std.mem.Allocator, lines: *std.ArrayList([]const u8)) !Block {
        const block = try lines.toOwnedSlice(alloc);
        defer alloc.free(block);
        return cloneFromSlice(alloc, block);
    }
    fn _takeFromSlice(alloc: std.mem.Allocator, block: [][]u8) !Block {
        const bitBlock = try _bitsFromBlock(alloc, block);
        errdefer alloc.free(bitBlock);

        var numDots: u64 = 0;
        for (block) |row| for (row) |c| if (c == '#') {
            numDots += 1;
        };

        return .{
            .lines = block,
            .bitLines = bitBlock,
            .numDots = numDots,
        };
    }
    fn permute(self: Block, alloc: std.mem.Allocator) ![]Block {
        var result = try std.ArrayList(Block).initCapacity(alloc, 16);
        defer result.deinit(alloc);
        defer for (result.items) |item| item.deinit(alloc);

        {
            var block = try Block.cloneFromSlice(alloc, self.lines);
            errdefer block.deinit(alloc);
            try result.append(alloc, block);
        }
        {
            var block = try result.items[result.items.len - 1].rotate90(alloc);
            errdefer block.deinit(alloc);
            try result.append(alloc, block);
        }
        {
            var block = try result.items[result.items.len - 1].rotate90(alloc);
            errdefer block.deinit(alloc);
            try result.append(alloc, block);
        }
        {
            var block = try result.items[result.items.len - 1].rotate90(alloc);
            errdefer block.deinit(alloc);
            try result.append(alloc, block);
        }
        {
            var i: usize = 0;
            const priorLen = result.items.len;
            while (i < priorLen) : (i += 1) {
                var block = try result.items[i].flipHorizontal(alloc);
                errdefer block.deinit(alloc);
                try result.append(alloc, block);
            }
        }
        {
            var i: usize = 0;
            const priorLen = result.items.len;
            while (i < priorLen) : (i += 1) {
                var block = try result.items[i].flipVertical(alloc);
                errdefer block.deinit(alloc);
                try result.append(alloc, block);
            }
        }
        var i: usize = 1;
        while (i < result.items.len) : (i += 1) {
            var j: usize = 0;
            while (j < i) : (j += 1) {
                if (std.mem.eql(u64, result.items[j].bitLines, result.items[i].bitLines)) {
                    result.swapRemove(i).deinit(alloc);
                    i -= 1;
                    break;
                }
            }
        }

        return result.toOwnedSlice(alloc);
    }
    fn rotate90(self: Block, alloc: std.mem.Allocator) !Block {
        std.debug.assert(self.lines.len > 0);
        var clone = try alloc.alloc([]u8, self.lines[0].len);
        @memset(clone, &[0]u8{});
        errdefer alloc.free(clone);
        errdefer for (clone) |e| alloc.free(e);

        var i: usize = 0;
        while (i < clone.len) : (i += 1) {
            clone[i] = try alloc.alloc(u8, self.lines.len);
            @memset(clone[i], '-');
        }

        var rotated = try _takeFromSlice(alloc, clone);
        errdefer rotated.deinit(alloc);

        var y: usize = 0;
        while (y < rotated.lines.len) : (y += 1) {
            var x: usize = 0;
            while (x < rotated.lines[y].len) : (x += 1) {
                rotated.lines[y][x] = self.lines[x][self.lines[x].len - 1 - y];
            }
        }
        const newBits = try _bitsFromBlock(alloc, rotated.lines);
        errdefer alloc.free(newBits);

        alloc.free(rotated.bitLines);
        rotated.bitLines = newBits;
        return rotated;
    }
    fn flipHorizontal(self: Block, alloc: std.mem.Allocator) !Block {
        var flipped = try cloneFromSlice(alloc, self.lines);
        errdefer flipped.deinit(alloc);

        var y: usize = 0;
        while (y < flipped.lines.len) : (y += 1) {
            var x: usize = 0;
            while (x < flipped.lines[y].len) : (x += 1) {
                flipped.lines[y][x] = self.lines[y][self.lines[y].len - 1 - x];
            }
        }
        const newBits = try _bitsFromBlock(alloc, flipped.lines);
        errdefer alloc.free(newBits);

        alloc.free(flipped.bitLines);
        flipped.bitLines = newBits;
        return flipped;
    }
    fn flipVertical(self: Block, alloc: std.mem.Allocator) !Block {
        var flipped = try cloneFromSlice(alloc, self.lines);
        errdefer flipped.deinit(alloc);

        var y: usize = 0;
        while (y < flipped.lines.len) : (y += 1) {
            var x: usize = 0;
            while (x < flipped.lines[y].len) : (x += 1) {
                flipped.lines[flipped.lines.len - 1 - y][x] = self.lines[y][x];
            }
        }
        const newBits = try _bitsFromBlock(alloc, flipped.lines);
        errdefer alloc.free(newBits);

        alloc.free(flipped.bitLines);
        flipped.bitLines = newBits;
        return flipped;
    }

    fn _bitsFromBlock(alloc: std.mem.Allocator, blockLines: []const []const u8) ![]const u64 {
        const lines = try alloc.alloc(u64, blockLines.len);
        errdefer alloc.free(lines);

        var i: usize = 0;
        while (i < lines.len) : (i += 1) {
            const line = blockLines[i];
            var j: usize = 0;
            var value: u64 = 0;
            while (j < line.len) : (j += 1) {
                if (line[line.len - 1 - j] == '#') value += std.math.pow(u64, 2, j);
            }
            lines[i] = value;
        }
        return lines;
    }
};
const Option = struct {
    minWidthOffset: u64 = 0,
    minLengthOffset: usize = 0,
    maxWidthOffset: u64,
    maxLengthOffset: usize,
    bucket: usize,
    minIndex: usize = 0,
    maxIndex: usize,
    fn isLocked(self: Option) bool {
        return self.minWidthOffset == self.maxWidthOffset and self.minLengthOffset == self.maxLengthOffset and self.minIndex == self.maxIndex;
    }
    fn testPlacement(
        alloc: std.mem.Allocator,
        slice: []Option,
        buckets: [][]Block,
        board: []u64,
        endValue: u64,
        debug: bool,
    ) !bool {
        var foundAll = true;
        var i: usize = 0;
        while (i < slice.len) : (i += 1) {
            const option = slice[i];
            if (!option.isLocked()) {
                foundAll = false;
                continue;
            }
            try buckets[option.bucket][option.minIndex].place(
                alloc,
                option.minWidthOffset,
                option.minLengthOffset,
                board,
                endValue,
                debug,
            );
            if (debug) {
                std.debug.print("placed {any}, endValue={d}\n", .{
                    board,
                    endValue,
                });
                for (board) |row| {
                    var widthVal = @divTrunc(endValue, 2);
                    while (widthVal > 0) : ({
                        widthVal = @divTrunc(widthVal, 2);
                    }) {
                        std.debug.print("{s}", .{if (row & widthVal != 0) "#" else "."});
                    }
                    std.debug.print("\n", .{});
                }
            }
        }
        return foundAll;
    }
    fn split(alloc: std.mem.Allocator, slice: []Option) ![][]Option {
        var i: usize = 0;
        var lockWidth = false;
        var lockLength = false;
        var lockIndex = false;
        while (i < slice.len) : (i += 1) {
            if (slice[i].minIndex < slice[i].maxIndex) {
                lockIndex = true;
                break;
            }
            if (slice[i].minWidthOffset < slice[i].maxWidthOffset) {
                lockWidth = true;
                break;
            }
            if (slice[i].minLengthOffset < slice[i].maxLengthOffset) {
                lockLength = true;
                break;
            }
        }
        if (i >= slice.len) return error.NoOptions;
        const next = try alloc.alloc([]Option, 2);
        @memset(next, &[0]Option{});
        errdefer alloc.free(next);
        errdefer for (next) |n| alloc.free(n);

        for (next) |*n| {
            n.* = try alloc.alloc(Option, slice.len);
            @memcpy(n.*, slice);
        }
        if (lockWidth) {
            next[0][i].maxWidthOffset = next[0][i].minWidthOffset;
            next[1][i].minWidthOffset += 1;
        } else if (lockLength) {
            next[0][i].maxLengthOffset = next[0][i].minLengthOffset;
            next[1][i].minLengthOffset += 1;
        } else if (lockIndex) {
            next[0][i].maxIndex = next[0][i].minIndex;
            next[1][i].minIndex += 1;
        }
        return next;
    }
    pub fn format(self: Option, writer: anytype) !void {
        if (self.minWidthOffset == self.maxWidthOffset) try writer.print("{d}", .{self.minWidthOffset}) else try writer.print("[{d}-{d}]", .{ self.minWidthOffset, self.maxWidthOffset });
        try writer.writeAll("x");
        if (self.minLengthOffset == self.maxLengthOffset) try writer.print("{d}", .{self.minLengthOffset}) else try writer.print("[{d}-{d}]", .{ self.minLengthOffset, self.maxLengthOffset });
        try writer.writeAll("@");
        if (self.minIndex == self.maxIndex) try writer.print("{d}", .{self.minIndex}) else try writer.print("[{d}-{d}]", .{ self.minIndex, self.maxIndex });
    }

    fn init(width: u64, length: usize, bucketIndex: usize, blocks: []Block) Option {
        std.debug.assert(blocks.len > 0);
        std.debug.assert(blocks[0].lines.len > 0);

        var minWidth = blocks[0].lines[0].len;
        var minLength = blocks[0].lines.len;
        var i: usize = 1;
        while (i < blocks.len) : (i += 1) {
            std.debug.assert(blocks[i].lines.len > 0);
            minWidth = @min(minWidth, blocks[i].lines[0].len);
            minLength = @min(minLength, blocks[i].lines.len);
        }
        return .{
            .maxWidthOffset = width - minWidth,
            .maxLengthOffset = length - minLength,
            .bucket = bucketIndex,
            .maxIndex = blocks.len - 1,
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
    fn quickAreaCheck(self: Grid, buckets: [][]Block, debug: bool) !bool {
        var maxWidth: usize = 0;
        var maxLength: usize = 0;
        for (buckets) |bucket| for (bucket) |block| {
            maxWidth = @max(maxWidth, block.lines[0].len);
            maxLength = @max(maxLength, block.lines.len);
        };
        var numBlocks: usize = 0;
        for (self.requirements) |req| numBlocks += req;

        const maxTaken = numBlocks * maxWidth * maxLength;
        const gridArea = self.width * self.length;
        const pass = maxTaken < gridArea;
        if (debug) std.debug.print("check full fit {f} for {d} blocks max size {d}x{d}, upperBound={d} in grid area {d}, pass={any}\n", .{
            self,
            numBlocks,
            maxWidth,
            maxLength,
            maxTaken,
            gridArea,
            pass,
        });
        return pass;
    }
    fn quickAreaCheck_compressIndex3and4(self: Grid, buckets: [][]Block, debug: bool) !bool {
        var maxWidth: usize = 0;
        var maxLength: usize = 0;
        for (buckets) |bucket| for (bucket) |block| {
            maxWidth = @max(maxWidth, block.lines[0].len);
            maxLength = @max(maxLength, block.lines.len);
        };
        var numBlocks: usize = 0;
        for (self.requirements) |req| numBlocks += req;

        var totalDots: usize = 0;
        var i: usize = 0;
        while (i < self.requirements.len) : (i += 1) {
            totalDots += self.requirements[i] * buckets[i][0].numDots;
        }

        var reduction: u64 = 0;
        if (self.requirements.len > 4) {
            const min3or4 = @min(self.requirements[3], self.requirements[4]);
            // input blocks 3 and 4 can be compressed to 4x3 instead of 6x3
            reduction = min3or4 * 6;
        }

        const maxTaken = numBlocks * maxWidth * maxLength;
        const boundGuess = maxTaken - reduction;
        const gridArea = self.width * self.length;
        const pass = boundGuess <= gridArea;
        const dotsPass = totalDots < gridArea;
        if (pass != dotsPass) {
            return error.DebugStop;
        }
        const diff: i64 = if (pass) 0 else @as(i64, @intCast(boundGuess)) - @as(i64, @intCast(gridArea));
        if (debug and !pass) std.debug.print("check full fit {f} for {d} blocks max size {d}x{d}, upperBound={d} compressed {d} = {d} in grid {d} ({d})=> {d}, pass={any}\n", .{
            self,
            numBlocks,
            maxWidth,
            maxLength,
            maxTaken,
            reduction,
            boundGuess,
            gridArea,
            totalDots,
            diff,
            pass,
        });
        return pass;
    }

    fn choose(n: u64, k: u64) u64 {
        const kSymmetry = n - k;
        const maxK = @max(k, kSymmetry);
        const minK = @min(k, kSymmetry);
        var numerator: u64 = 1;
        var i: u64 = maxK + 1;
        while (i <= n) : (i += 1) {
            numerator *= i;
        }
        var divisor: u64 = 1;
        i = 2;
        while (i <= minK) : (i += 1) {
            divisor *= i;
        }
        const result = @divExact(numerator, divisor);
        return result;
    }
    fn countRotations(self: Grid, buckets: [][]Block, debug: bool) !usize {
        std.debug.assert(self.requirements.len == buckets.len);
        var count: usize = 1;
        var i: usize = 0;
        while (i < buckets.len) : (i += 1) {
            const req = self.requirements[i];
            if (req == 0) continue;
            const bucket = buckets[i];
            const choices = bucket.len;
            const repetitionItems = choices + req - 1;
            const combinations = choose(repetitionItems, req);
            const mul = @mulWithOverflow(count, combinations);
            if (mul.@"1" == 1) {
                if (!debug) {
                    std.debug.print("Overflow from count {d} next step {d} combinations\n", .{ count, combinations });
                    _ = self.countRotations(buckets, true) catch {};
                }
                return error.OverFlow;
            }
            count = mul.@"0";
            if (debug) std.debug.print("choose({d} + {d} - 1 = {d}, {d}) = {d}\tcount: {d}\n", .{ choices, req, repetitionItems, req, combinations, count });
        }
        return count;
    }
    fn arrange(self: Grid, alloc: std.mem.Allocator, buckets: [][]Block, maxIterations: usize, debug: bool) !bool {
        // const quickAreaCheckPass = try self.quickAreaCheck(buckets, true);
        // if (quickAreaCheckPass) return true;
        const quickAreaCheckPass_compressIndex3and4 = try self.quickAreaCheck_compressIndex3and4(buckets, true);
        if (quickAreaCheckPass_compressIndex3and4) return true;

        var searches = try std.ArrayList([]Option).initCapacity(alloc, 1000);
        defer searches.deinit(alloc);
        defer for (searches.items) |item| alloc.free(item);

        {
            var options = try std.ArrayList(Option).initCapacity(alloc, 100);
            defer options.deinit(alloc);
            var i: usize = 0;
            while (i < self.requirements.len) : (i += 1) {
                const req = self.requirements[i];
                try options.appendNTimes(alloc, Option.init(self.width, self.length, i, buckets[i]), req);
            }

            const slice = try options.toOwnedSlice(alloc);
            errdefer alloc.free(slice);
            try searches.append(alloc, slice);
        }

        const board = try alloc.alloc(u64, self.length);
        defer alloc.free(board);

        var iteration: usize = 0;
        const endValue: u64 = try std.math.powi(u64, 2, self.width);
        while (searches.items.len > 0) : (iteration += 1) {
            if (iteration > maxIterations) {
                std.debug.print("bailing early, estimate false, unexplored {d}\n", .{searches.items.len});
                return error.MaxIterationsExceeded;
            }
            const top = searches.orderedRemove(0);
            defer alloc.free(top);
            if (debug) {
                std.debug.print("iter {d}\n", .{iteration});
                for (top) |option| std.debug.print("{f}\n", .{option});
            }

            @memset(board, 0);
            // const debugPlacement = top[0].minIndex == top[0].maxIndex and top[1].minIndex == top[1].maxIndex and ((top[0].minIndex == 1 and top[1].minIndex == 3) or (top[1].minIndex == 1 and top[0].minIndex == 3));
            if (Option.testPlacement(alloc, top, buckets, board, endValue, debug) catch |err| {
                if (debug) {
                    std.debug.print("Placement failed: {any}\n", .{err});
                }
                continue;
            }) {
                if (debug) {
                    std.debug.print("Found solution:\n", .{});
                    for (top) |option| std.debug.print("{f}\n", .{option});
                }
                return true;
            }
            const next = Option.split(alloc, top) catch {
                if (debug) {
                    std.debug.print("Cannot split:\n", .{});
                    for (top) |option| std.debug.print("{f}\n", .{option});
                }
                continue;
            };
            errdefer alloc.free(next);
            errdefer for (next) |option| alloc.free(option);

            if (debug) {
                std.debug.print("split to {d} options:\n", .{next.len});
                var i: usize = 0;
                while (i < next.len) : (i += 1) {
                    std.debug.print("{d}:\t", .{i});
                    var first = true;
                    for (next[i]) |option| {
                        std.debug.print("{s}{f}", .{
                            if (first) "" else ", ",
                            option,
                        });
                        first = false;
                    }
                    std.debug.print("\n", .{});
                }
            }
            try searches.appendSlice(alloc, next);
        }
        return false;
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

        for (blocks.items) |*block| {
            try saveBlocks.append(alloc, try Block.takeFromArrayList(alloc, block));
        }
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

// test "permute shapes does rotations, flips, and collapses identical shapes" {
//     var gpa = std.heap.DebugAllocator(.{}){};
//     const alloc = gpa.allocator();

//     var blocks: ?[]Block = null;
//     defer if (blocks != null) alloc.free(blocks.?);
//     defer if (blocks != null) for (blocks.?) |*block| block.*.deinit(alloc);

//     {
//         const block = try Block.cloneFromSlice(alloc, &[_][]const u8{
//             // "#..",
//             // "###",
//             "##.#",
//             "#.#.",
//             "#..#",
//         });
//         errdefer block.deinit(alloc);

//         blocks = try block.permute(alloc);
//     }
//     for (blocks.?) |block| std.debug.print("{f}\n", .{block});
// }

test "part 1 should be > 389" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const maxIterations = 100;
    const part1 = runPart1For(alloc, input, maxIterations, false) catch |err| {
        _ = runPart1For(alloc, input, maxIterations, true) catch {};
        return err;
    };
    try std.testing.expect(part1 > 389);
}
test "part 1 should have all grid widths less than 64" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const input = try getInput(alloc);
    defer alloc.free(input);

    const lines = try readLines(alloc, input);
    defer alloc.free(lines);

    const config = try Config.parse(alloc, lines);
    defer config.deinit(alloc);

    for (config.grids) |grid| {
        try std.testing.expect(grid.width < 64);
    }
}
test "part 1 example should be 2" {
    var gpa = std.heap.DebugAllocator(.{}){};
    var alloc = gpa.allocator();

    const example = try getExample(alloc);
    defer alloc.free(example);

    const maxIterations = 10_000;
    const part1 = runPart1For(alloc, example, maxIterations, false) catch |err| {
        _ = runPart1For(alloc, example, maxIterations, true) catch {};
        return err;
    };
    std.testing.expectEqual(2, part1) catch |err| {
        _ = try runPart1For(alloc, example, maxIterations, true);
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
