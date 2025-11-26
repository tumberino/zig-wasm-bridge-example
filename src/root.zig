const std = @import("std");
const testing = std.testing;
const proto = @import("./proto/person.pb.zig");

const walloc = std.heap.wasm_allocator;

const Person = struct {
    name: []const u8,
    age: u32,
    email: []const u8,
};

// A host defined function. Read is a request for the host to put the
// data into linear memory at position ptr. The expected len is also
// provided, but this is normally the same value that was sent to the
// original function, so the host should already know the length
extern fn read(ptr: [*]const u8, len: usize) void;

// Frees memory previous allocated, by zig. As returned to the callee
pub export fn free(buf: [*]u8, length: usize) void {
    walloc.free(buf[0..length]);
}

// Greet will prefix the input with "Hello, ".
// Greet uses the external function read to get the input
// once memory has been allocated for it, this allows zig to
// control all the memory allocation (callee would still need to
// free any returned allocated data)
pub export fn greet(length: usize) ?[*]u8 {
    // The prefix
    const greeting = "Hello, ";
    // Allocate a buffer that can contain the prefix and the name (plus one for null terminator)
    const buff = walloc.alloc(u8, greeting.len + length + 1) catch return null;
    // Add the greeting into output buffer
    @memcpy(buff[0..greeting.len], greeting);

    const input = walloc.alloc(u8, length) catch return null;
    defer walloc.free(input);
    // Read the input from the host (assume the callee has setup read appropriately)
    read(input.ptr, length);

    // Add the input to the output buffer
    @memcpy(buff[greeting.len..(greeting.len + length)], input[0..length]);

    buff[greeting.len + length] = 0; // null terminator
    return buff.ptr;
}

// Json adds 10 years to the input Person's age
// The input for Json is read via the external "read" function
// assuming the callee has set read to the json bytes for the input
// Person. It then responses with the json bytes with the age incremented by 10
pub export fn json(length: usize) ?[*]u8 {
    // Read the input from the host (assume the callee has setup read appropriately)
    const input = walloc.alloc(u8, length) catch return null;
    defer walloc.free(input);

    read(input.ptr, length);

    // Get the slice to be parsed
    const json_slice = input[0..length];

    const parsed = std.json.parseFromSlice(Person, walloc, json_slice, .{}) catch return null;
    defer parsed.deinit();

    const outputPerson = Person{
        .name = parsed.value.name,
        .age = parsed.value.age + 10,
        .email = parsed.value.email,
    };
    // Serialize to JSON
    const json_string = std.json.Stringify.valueAlloc(walloc, outputPerson, .{}) catch return null;
    // Free the temporary JSON string
    defer walloc.free(json_string);

    // Allocator buffer for json string + null terminator
    const out_buffer = walloc.alloc(u8, json_string.len + 1) catch return null;

    // Copy JSON string to output buffer
    @memcpy(out_buffer[0..json_string.len], json_string);
    out_buffer[json_string.len] = 0; // null terminator

    return out_buffer.ptr;
}

const PersonProto = proto.PersonProto;
pub export fn protobuf(length: usize) ?[*]u8 {
    const input = walloc.alloc(u8, length) catch return null;
    defer walloc.free(input);

    read(input.ptr, length);

    var reader: std.Io.Reader = .fixed(input[0..length]);
    var decoded = PersonProto.decode(&reader, walloc) catch return null;
    defer decoded.deinit(walloc);

    const output: PersonProto = .{
        .name = decoded.name,
        .age = decoded.age + 10,
        .email = decoded.email,
    };

    var w: std.Io.Writer.Allocating = .init(walloc);
    defer w.deinit();

    output.encode(&w.writer, walloc) catch return null;

    const pb = w.written();

    const out_buffer = walloc.alloc(u8, pb.len + 1) catch return null;

    @memcpy(out_buffer[0..pb.len], pb);
    out_buffer[pb.len] = 0; // null terminator

    return out_buffer.ptr;
}
