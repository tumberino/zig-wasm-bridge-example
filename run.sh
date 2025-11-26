#!/bin/bash

# protoc --go_out=. person.proto
# zig build gen-proto
zig build --prefix-exe-dir . -p .
go run . zig-wasm-bridge.wasm
