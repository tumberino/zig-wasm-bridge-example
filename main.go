package main

import (
	"encoding/json"
	"fmt"
	"os"

	"github.com/bytecodealliance/wasmtime-go"
	"google.golang.org/protobuf/proto"
)

type Person struct {
	Name  string `json:"name"`
	Age   uint32 `json:"age"`
	Email string `json:"email"`
}

func main() {
	wasm, err := os.ReadFile(os.Args[1])
	check(err)

	executioner := NewExecutioner(wasm)

	executioner.Greet("James")

	executioner.Greet("Bobby")

	executioner.Json(Person{
		Name:  "Alice",
		Age:   1,
		Email: "alice@example.com",
	})

	executioner.Protobuf(&PersonProto{
		Name:  "Bob",
		Age:   25,
		Email: "bob@example.com",
	})

}

type Executioner struct {
	instance *wasmtime.Instance
	store    wasmtime.Storelike
	data     []byte
}

// Executioner is a helper for calling the WASM functions
// using "read" approach to fetch arbitary data via WASM
// linear memory
func NewExecutioner(wasm []byte) *Executioner {
	store := wasmtime.NewStore(wasmtime.NewEngine())
	module, err := wasmtime.NewModule(store.Engine, wasm)
	check(err)
	var instance *wasmtime.Instance

	executioner := Executioner{
		store: store,
	}

	// The "read" function is a host function imported by the WASM module.
	// WASM calls this to request data from the host. This implements a "pull" pattern
	// where WASM asks for data rather than the host pushing it.
	read := wasmtime.WrapFunc(store, func(ptr, length int32) {

		// Write "data" directly to WASM memory at a specific address
		memory := instance.GetExport(store, "memory").Memory()
		memData := memory.UnsafeData(store)
		// Copy data directly into linear memory at the address (ptr)
		copy(memData[ptr:], executioner.data)
	})

	instance, err = wasmtime.NewInstance(store, module, []wasmtime.AsExtern{
		read,
	})
	check(err)

	executioner.instance = instance
	return &executioner
}

// Call the greet function defined in Zig
func (e *Executioner) Greet(s string) {
	// Get a reference to the exported function
	greet := e.instance.GetFunc(e.store, "greet")
	if greet == nil {
		panic("greet is not a function")
	}
	fmt.Printf("Input: \"%s\"\n", s)

	// Store data that will be requested via the "read" callback
	e.data = []byte(s)

	// Call the greet function, passing the length of data available
	// this will call our "read" function to pull the actual data
	result, err := greet.Call(e.store, int32(len(s)))
	check(err)
	greeting, err := e.Extract(result)
	check(err)
	fmt.Printf("Response: \"%s\"\n", string(greeting))
}

// Call the json function defined in Zig
func (e *Executioner) Json(p Person) {
	fn := e.instance.GetFunc(e.store, "json")
	if fn == nil {
		panic("json is not a function")
	}

	fmt.Printf("Input Person: %v\n", p)

	data, err := json.Marshal(p)
	check(err)
	e.data = data

	result, err := fn.Call(e.store, int32(len(data)))
	check(err)

	response, err := e.Extract(result)
	check(err)

	var outP Person
	err = json.Unmarshal(response, &outP)
	check(err)

	fmt.Printf("Response Person: %v\n", outP)

}

// Call the protobuf function defined in Zig
func (e *Executioner) Protobuf(p *PersonProto) {
	fn := e.instance.GetFunc(e.store, "protobuf")
	if fn == nil {
		panic("protobuf is not a function")
	}

	fmt.Printf("Input PersonProto: {%s %d %s}\n", p.Name, p.Age, p.Email)

	data, err := proto.Marshal(p)
	check(err)
	e.data = data

	result, err := fn.Call(e.store, int32(len(data)))
	check(err)

	response, err := e.Extract(result)
	check(err)

	var outP PersonProto
	err = proto.Unmarshal(response, &outP)
	check(err)

	fmt.Printf("Response PersonProto: {%s %d %s}\n", outP.Name, outP.Age, outP.Email)

}

func (e Executioner) Extract(result any) ([]byte, error) {
	// If the function returned a pointer, extract the string from memory
	if ptr, ok := result.(int32); ok && ptr != 0 {
		memory := e.instance.GetExport(e.store, "memory").Memory()
		memData := memory.UnsafeData(e.store)
		// Read string from memory until null terminator
		var output []byte
		for i := ptr; i < int32(len(memData)); i++ {
			if memData[i] == 0 {
				break
			}
			output = append(output, memData[i])
		}
		free := e.instance.GetFunc(e.store, "free")
		if free == nil {
			panic("free is not a function")
		}
		// Free the memory as we've copied it across to the host
		// Plus one to remove the null-terminator
		free.Call(e.store, result, len(output)+1)
		return output, nil
	}
	return nil, fmt.Errorf("result is not a pointer")
}

func check(e error) {
	if e != nil {
		panic(e)
	}
}
