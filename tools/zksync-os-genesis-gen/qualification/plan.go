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
	profileSHA256     = "55230bee41dcafb99ac75b4e7ea17b1ada42889dea375131ef3c21e5e47313c7"
	adapterSHA256     = "c1564e7e7f4d3044b1046d92fe64ec61823b809568515b937d4fd7cf24738e66"
	adapterRuntime    = "0x4742e9adc10ebb8e2a623c19c8b922a45c3774d3a6e79c9543963178ca79dc38"
)

type releasePins struct {
	Schema        string         `json:"schema"`
	Profile       string         `json:"proof_profile"`
	Index         common.Address `json:"native_proof_precompile"`
	Runtime       common.Hash    `json:"adapter_runtime_keccak256"`
	VK            common.Hash    `json:"verification_key_hash"`
	L2            uint64         `json:"edge_chain_id"`
	L1            uint64         `json:"settlement_chain_id"`
	NEVM          common.Hash    `json:"nevm_genesis"`
	TrustedSHA256 string         `json:"trusted_params_sha256"`
	GuestBin      string         `json:"guest_bin_sha256"`
	GuestText     string         `json:"guest_text_sha256"`
	GenesisSHA256 string         `json:"genesis_sha256"`
	GenesisState  common.Hash    `json:"genesis_state_commitment"`
	BatchZero     common.Hash    `json:"stored_batch_zero_hash"`
	Recursion     common.Hash    `json:"recursion_hash"`
}

type creation struct {
	Role         string         `json:"role"`
	Nonce        uint64         `json:"nonce"`
	Address      common.Address `json:"address"`
	InitCode     hexutil.Bytes  `json:"init_code"`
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
	artifacts := flag.String("artifacts", "", "directory containing adapter.json")
	deployer := flag.String("deployer", "", "public address for adapter CREATE")
	nonceText := flag.String("nonce", "", "adapter CREATE nonce")
	flag.Parse()
	verify(flag.NArg() == 0 && *profile != "" && *genesis != "" && *artifacts != "", "provide -profile, -genesis, and -artifacts")
	verify(common.IsHexAddress(*deployer) && common.HexToAddress(*deployer) != (common.Address{}), "provide a nonzero deployer address")
	nonce, err := strconv.ParseUint(*nonceText, 10, 64)
	verify(err == nil && nonce < math.MaxUint64, "provide a valid adapter CREATE nonce")
	origin := common.HexToAddress(*deployer)
	var pins releasePins
	profileBytes := read(*profile)
	parse(profileBytes, &pins)
	verify(pins.Schema == "syscoin-direct-native-genesis-v1" && pins.L1 == settlementChainID && pins.L2 == edgeChainID && pins.NEVM == params.SyscoinGenesisHash, "incorrect release domain")
	verify(pins.Profile == "native-ext6-nc1" && pins.Index == common.HexToAddress("0x67"), "expected native Ext6 profile")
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
	adapter := creationCode(*artifacts, "adapter.json", adapterSHA256)
	chain := params.SyscoinChainConfig
	verify(chain.ChainID.Uint64() == settlementChainID && chain.LibertyBlock.Uint64() == libertyBlock && params.SyscoinGenesisHash == common.HexToHash(nevmGenesis), "unexpected sysgeth mainnet rules")
	db, err := state.New(types.EmptyRootHash, state.NewDatabaseForTesting())
	if err != nil {
		log.Fatal(err)
	}
	db.SetNonce(origin, nonce, tracing.NonceChangeUnspecified)
	cfg := &runtime.Config{ChainConfig: chain, Origin: origin, BlockNumber: chain.LibertyBlock, State: db, GasLimit: 15_000_000}
	init := append(adapter, pins.Recursion[:]...)
	code, addr, _, err := runtime.Create(init, cfg)
	if err != nil {
		log.Fatalf("adapter constructor: %v", err)
	}
	verify(addr == crypto.CreateAddress(origin, nonce) && bytes.Equal(code, db.GetCode(addr)), "incorrect CREATE result")
	verify(crypto.Keccak256Hash(code) == pins.Runtime && pins.Runtime == common.HexToHash(adapterRuntime), "adapter runtime mismatch")
	adapterCreate := creation{"adapter", nonce, addr, init, crypto.Keccak256Hash(init), pins.Runtime, len(code)}
	vk := crypto.Keccak256Hash(addressWord(pins.Index), pins.Recursion[:])
	ret, _, err := runtime.Call(addr, crypto.Keccak256([]byte("verificationKeyHash()"))[:4], cfg)
	verify(err == nil && vk == pins.VK && bytes.Equal(ret, vk[:]), "verification key mismatch")
	verify(digest(profileBytes) == profileSHA256, "profile differs from planner release")
	result := map[string]any{
		"mode": "offline", "proof_profile": pins.Profile, "chain_id": settlementChainID, "edge_chain_id": edgeChainID,
		"deployer": origin, "creates": []creation{adapterCreate}, "recursion_hash": pins.Recursion,
		"verification_key_hash": vk, "stored_batch_zero_hash": batchZero, "native_proof_precompile": pins.Index,
	}
	out := json.NewEncoder(os.Stdout)
	out.SetIndent("", "  ")
	if err := out.Encode(result); err != nil {
		log.Fatal(err)
	}
}
