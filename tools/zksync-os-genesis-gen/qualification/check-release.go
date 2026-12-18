//go:build ignore

// SYSCOIN: Compile with config.go so the publisher and the planner use the same pins.
package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"log"
	"os"
	"strings"
)

func read(path string) []byte {
	data, err := os.ReadFile(path)
	if err != nil {
		log.Fatal(err)
	}
	return data
}

func main() {
	if len(os.Args) != 3 {
		log.Fatal("usage: check-release PROFILE ADAPTER")
	}
	profile := read(os.Args[1])
	if fmt.Sprintf("%x", sha256.Sum256(profile)) != profileSHA256 {
		log.Fatal("profile differs from planner release")
	}

	var pins struct {
		Runtime string `json:"adapter_runtime_keccak256"`
	}
	if err := json.Unmarshal(profile, &pins); err != nil {
		log.Fatal(err)
	}
	if pins.Runtime != adapterRuntime {
		log.Fatal("adapter runtime differs from planner release")
	}

	var artifact struct{ Bytecode struct{ Object string } }
	if err := json.Unmarshal(read(os.Args[2]), &artifact); err != nil {
		log.Fatal(err)
	}
	// The planner hashes the creation bytes including metadata, before constructor arguments.
	raw, ok := strings.CutPrefix(artifact.Bytecode.Object, "0x")
	code, err := hex.DecodeString(raw)
	if !ok || err != nil || fmt.Sprintf("%x", sha256.Sum256(code)) != adapterSHA256 {
		log.Fatal("unexpected adapter creation code")
	}
}
