# Zig-WASM Bridge

A simple demonstration of calling Zig-compiled WebAssembly functions from Go using the wasmtime runtime.

## Overview

This project showcases how to:
- Compile Zig code to WebAssembly
- Call WASM functions from Go
- Manage memory between Go host and WASM guest
- Pass complex data (strings, JSON, Protocol Buffers) across the boundary

## Architecture

The project implements a "pull" pattern where:
1. Go calls a WASM function with the data length
2. WASM allocates memory and calls the host's `read` function
3. Go writes data directly into WASM's linear memory
4. WASM processes the data and returns a pointer to the result
5. Go extracts the result and frees the WASM memory

## Features

### `greet(name: string) -> string`
Takes a name and returns a greeting message prefixed with "Hello, ".

### `json(person: Person) -> Person`
Takes a Person JSON object and returns it with the age incremented by 10.

### `protobuf(person: PersonProto) -> PersonProto`
Takes a Person Protocol Buffer message and returns it with the age incremented by 10. Demonstrates binary serialization format support.

## Prerequisites

- Go 1.x or later
- Zig compiler
- wasmtime-go library

## Building

```bash
# Build the Zig WASM module
zig build-lib src/root.zig -target wasm32-freestanding -dynamic -rdynamic

# Run the Go program
go run main.go root.wasm
```

Or use the provided script:
```bash
./run.sh
```

## Project Structure

```
.
├── main.go          # Go host implementation
├── src/
│   └── root.zig     # Zig WASM guest implementation
├── build.zig        # Zig build configuration
├── person.proto     # Protocol Buffer definition
└── run.sh           # Build and run script
```

## How It Works

1. **Memory Management**: The Zig side controls all memory allocation using `wasm_allocator`
2. **Data Transfer**: The host implements a `read` callback that WASM calls to pull data
3. **Cleanup**: Go calls the exported `free` function to deallocate WASM memory after use

## Example Output

```
Input: "James"
Response: "Hello, James"
Input: "Bobby"
Response: "Hello, Bobby"
Input Person: {Alice 1 alice@example.com}
Response Person: {Alice 11 alice@example.com}
Input PersonProto: {Bob 25 bob@example.com}
Response PersonProto: {Bob 35 bob@example.com}
```