#!/bin/bash

zig build-exe src/root.zig -target wasm32-freestanding -fno-entry -fstrip -rdynamic
go run main.go root.wasm
