// SYSCOIN: Run from the pinned Syscoin go-ethereum checkout. The EVM state is entirely in memory.
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"flag"
	"fmt"
	"log"
	"math"
	"math/big"
	"os"
	"path/filepath"
	"strconv"

	"github.com/ethereum/go-ethereum/common"
	"github.com/ethereum/go-ethereum/common/hexutil"
	"github.com/ethereum/go-ethereum/core/state"
	"github.com/ethereum/go-ethereum/core/tracing"
	"github.com/ethereum/go-ethereum/core/types"
	"github.com/ethereum/go-ethereum/core/vm/runtime"
	"github.com/ethereum/go-ethereum/crypto"
	"github.com/ethereum/go-ethereum/params"
)

// Keep the release constants with the single-file go run entry point.
const (
	settlementChainID = 57
	edgeChainID       = 5757
	libertyBlock      = 975316
	nevmGenesis       = "0x2112327cad6deec6ada8bd7e5d33d263b57742a8495f3b641faa326b55b1c666"
	setupSHA256       = "c3a35ea8ae81b3ac2db27556d07a35cf4fc142f9165d8686d417f0fdf273112d"
	wrapSHA256        = "c94fca1b65250e4c8dae393e0dbeeb96c0c1eed675f16dcc6a5fa44a1d478963"
	adapterSHA256     = "066e420072b34ba5274122983c18ecb41b871ca7f003f9d65631d30515b76ffe"
)

type releasePins struct {
	Schema        string      `json:"schema"`
	Profile       string      `json:"proof_profile"`
	SetupHash     string      `json:"split_setup_sha256"`
	SetupRuntime  common.Hash `json:"split_setup_runtime_keccak256"`
	FinalPC       uint64      `json:"split_final_pc"`
	Level         uint64      `json:"split_setup_level"`
	L2            uint64      `json:"edge_chain_id"`
	L1            uint64      `json:"settlement_chain_id"`
	NEVM          common.Hash `json:"nevm_genesis"`
	TrustedSHA256 string      `json:"trusted_params_sha256"`
	GuestBin      string      `json:"guest_bin_sha256"`
	GuestText     string      `json:"guest_text_sha256"`
	GenesisSHA256 string      `json:"genesis_sha256"`
	GenesisState  common.Hash `json:"genesis_state_commitment"`
	BatchZero     common.Hash `json:"stored_batch_zero_hash"`
	Recursion     common.Hash `json:"recursion_hash"`
}

type creation struct {
	Role         string         `json:"role"`
	Nonce        uint64         `json:"nonce"`
	Address      common.Address `json:"address"`
	InitHash     common.Hash    `json:"init_keccak256"`
	RuntimeHash  common.Hash    `json:"runtime_keccak256"`
	RuntimeBytes int            `json:"runtime_bytes"`
}

func verify(ok bool, message string) {
	if !ok {
		log.Fatal(message)
	}
}

func read(path string) []byte {
	data, err := os.ReadFile(path)
	if err != nil {
		log.Fatal(err)
	}
	return data
}

func parse(data []byte, out any) {
	if err := json.Unmarshal(data, out); err != nil {
		log.Fatal(err)
	}
}

func digest(data []byte) string { return fmt.Sprintf("%x", sha256.Sum256(data)) }

func creationCode(dir, file, expected string) []byte {
	var artifact struct {
		Bytecode struct{ Object hexutil.Bytes }
	}
	parse(read(filepath.Join(dir, file)), &artifact)
	verify(digest(artifact.Bytecode.Object) == expected, "unexpected creation code in "+file)
	return artifact.Bytecode.Object
}

func word(v uint64) []byte                { return common.LeftPadBytes(new(big.Int).SetUint64(v).Bytes(), 32) }
func addressWord(a common.Address) []byte { return common.LeftPadBytes(a.Bytes(), 32) }

func main() {
	log.SetFlags(0)
	trusted := flag.String("trusted", "", "exact release trusted-params JSON from Airbender")
	profile := flag.String("profile", "", "checked-in 5757 release pins")
	guest := flag.String("guest", "", "directory with the approved guest app.bin and app.text")
	genesis := flag.String("genesis", "", "generated 5757 genesis JSON")
	artifacts := flag.String("artifacts", "", "directory containing setup.json, wrap.json and adapter.json")
	deployer := flag.String("deployer", "", "public address for three consecutive CREATE operations")
	nonceText := flag.String("nonce", "", "first CREATE nonce")
	proofPath := flag.String("proof", "", "optional raw binary GKR proof")
	input := flag.String("statement", "", "independently derived 32-byte batch hash required with proof")
	flag.Parse()
	verify(flag.NArg() == 0 && *profile != "" && *genesis != "" && *artifacts != "", "provide -profile, -genesis, and -artifacts")
	verify(common.IsHexAddress(*deployer) && common.HexToAddress(*deployer) != (common.Address{}), "provide a nonzero deployer address")
	nonce, err := strconv.ParseUint(*nonceText, 10, 64)
	verify(err == nil && nonce <= math.MaxUint64-3, "provide a valid first CREATE nonce")
	verify((*proofPath == "") == (*input == ""), "supply both -proof and -statement")
	origin := common.HexToAddress(*deployer)
	var pins releasePins
	parse(read(*profile), &pins)
	verify(pins.Schema == "syscoin-direct-gkr-genesis-v1" && pins.L1 == settlementChainID && pins.L2 == edgeChainID && pins.NEVM == params.SyscoinGenesisHash, "incorrect release domain")
	verify(pins.Profile == "compact64-wrap22-32-21-benchmark", "expected RC1 benchmark profile")
	verify(*trusted != "" && digest(read(*trusted)) == pins.TrustedSHA256, "unrecognized trusted parameters")
	verify(*guest != "" && digest(read(filepath.Join(*guest, "app.bin"))) == pins.GuestBin && digest(read(filepath.Join(*guest, "app.text"))) == pins.GuestText, "guest binary or text does not match release pins")
	gen := read(*genesis)
	verify(digest(gen) == pins.GenesisSHA256, "genesis SHA-256 mismatch")
	var g struct {
		Root common.Hash `json:"genesis_root"`
	}
	parse(gen, &g)
	verify(pins.GenesisState != (common.Hash{}) && g.Root == pins.GenesisState, "genesis commitment mismatch")
	// Nine static ABI words of Era v33.2 IExecutor.StoredBatchInfo for the genesis batch.
	batchZero := crypto.Keccak256Hash(word(0), g.Root[:], word(0), word(0), crypto.Keccak256(nil), word(0), word(0), word(0), word(1))
	verify(batchZero == pins.BatchZero && pins.Recursion != (common.Hash{}), "invalid batch zero or missing recursion pin")
	setupJSON := read(filepath.Join(*artifacts, "setup.json"))
	verify(digest(setupJSON) == pins.SetupHash && pins.SetupHash == setupSHA256, "unexpected split verifier setup")
	var setup struct {
		Level    uint64
		FinalPC  uint64 `json:"final_pc"`
		Contract struct {
			InitCode    hexutil.Bytes
			RuntimeHash common.Hash `json:"runtime_hash"`
		}
	}
	parse(setupJSON, &setup)
	verify(setup.Level == pins.Level && setup.FinalPC == pins.FinalPC && setup.Contract.RuntimeHash == pins.SetupRuntime, "wrong terminal setup")
	wrap := creationCode(*artifacts, "wrap.json", wrapSHA256)
	adapter := creationCode(*artifacts, "adapter.json", adapterSHA256)
	chain := params.SyscoinChainConfig
	verify(chain.ChainID.Uint64() == settlementChainID && chain.LibertyBlock.Uint64() == libertyBlock && params.SyscoinGenesisHash == common.HexToHash(nevmGenesis), "unexpected sysgeth mainnet rules")
	db, err := state.New(types.EmptyRootHash, state.NewDatabaseForTesting())
	if err != nil {
		log.Fatal(err)
	}
	db.SetNonce(origin, nonce, tracing.NonceChangeUnspecified)
	cfg := &runtime.Config{ChainConfig: chain, Origin: origin, BlockNumber: chain.LibertyBlock, State: db, GasLimit: 15_000_000}
	var creates []creation
	create := func(role string, init []byte) creation {
		n := nonce + uint64(len(creates))
		code, addr, _, err := runtime.Create(init, cfg)
		if err != nil {
			log.Fatalf("%s constructor: %v", role, err)
		}
		verify(addr == crypto.CreateAddress(origin, n) && len(code) > 0 && len(code) <= 24576 && len(init) <= 49152 && bytes.Equal(code, db.GetCode(addr)), "incorrect CREATE result: "+role)
		c := creation{role, n, addr, crypto.Keccak256Hash(init), crypto.Keccak256Hash(code), len(code)}
		creates = append(creates, c)
		return c
	}
	s := create("setup", setup.Contract.InitCode)
	verify(s.RuntimeHash == setup.Contract.RuntimeHash, "setup runtime mismatch")
	a := crypto.CreateAddress(origin, nonce+2)
	w := create("wrap", bytes.Join([][]byte{wrap, addressWord(a), addressWord(s.Address), s.RuntimeHash[:], word(setup.FinalPC)}, nil))
	args := bytes.Join([][]byte{addressWord(w.Address), w.RuntimeHash[:], pins.Recursion[:]}, nil)
	registry := create("adapter", append(adapter, args...))
	verify(registry.Address == a, "registry address mismatch")
	checkCall := func(addr common.Address, calldata, expected []byte) {
		ret, _, err := runtime.Call(addr, calldata, cfg)
		if err != nil || !bytes.Equal(ret, expected) {
			log.Fatalf("call to %s returned %x, error %v", addr, ret, err)
		}
	}
	vk := crypto.Keccak256Hash(args)
	checkCall(a, crypto.Keccak256([]byte("verificationKeyHash()"))[:4], vk[:])
	result := map[string]any{"mode": "offline", "proof_profile": pins.Profile, "chain_id": settlementChainID, "edge_chain_id": edgeChainID, "deployer": origin, "creates": creates, "recursion_hash": pins.Recursion, "verification_key_hash": vk, "stored_batch_zero_hash": batchZero}
	if *proofPath != "" {
		statement, err := hexutil.Decode(*input)
		verify(err == nil && len(statement) == 32, "invalid batch statement")
		proof := read(*proofPath)
		checkCall(w.Address, proof, append(bytes.Clone(statement), pins.Recursion[:]...))
		// ABI offsets start after the selector.
		query := bytes.Join([][]byte{crypto.Keccak256([]byte("verify(uint256[],uint256[])"))[:4], word(64), word(128), word(1), statement, word(0)}, nil)
		checkCall(a, query, word(1))
		result["verified_statement"] = hexutil.Encode(statement)
		result["proof_sha256"] = digest(proof)
	}
	out := json.NewEncoder(os.Stdout)
	out.SetIndent("", "  ")
	if err := out.Encode(result); err != nil {
		log.Fatal(err)
	}
}
