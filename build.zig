const std = @import("std");
const protobuf = @import("protobuf");

pub fn build(b: *std.Build) void {
    const stdtarget = b.standardTargetOptions(.{});
    // const target = stdtarget;

    // Create a cross-compilation target for WebAssembly
    const target = b.resolveTargetQuery(.{
        .cpu_arch = .wasm32,
        .os_tag = .freestanding,
    });

    // Standard optimization options allow the person running `zig build` to select
    // between Debug, ReleaseSafe, ReleaseFast, and ReleaseSmall.
    const optimize = b.standardOptimizeOption(.{});

    // Create an executable for WebAssembly
    const exe = b.addExecutable(.{
        .name = "zig-wasm-bridge",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/root.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });

    // Configure for WebAssembly
    exe.entry = .disabled; // No _start function needed
    exe.rdynamic = true; // Export all symbols

    // first create a build for the dependency
    const protobuf_dep = b.dependency("protobuf", .{
        .target = target,
        .optimize = optimize,
    });

    // and lastly use the dependency as a module
    exe.root_module.addImport("protobuf", protobuf_dep.module("protobuf"));

    // Install the executable artifact (will produce .wasm file)
    b.installArtifact(exe);

    const gen_proto = b.step("gen-proto", "generates zig files from protocol buffer definitions");

    const protoc_step = protobuf.RunProtocStep.create(protobuf_dep.builder, stdtarget, .{
        // out directory for the generated zig files
        .destination_directory = b.path("src/proto"),
        .source_files = &.{
            "person/person.proto",
        },
        .include_directories = &.{},
    });

    gen_proto.dependOn(&protoc_step.step);
}
