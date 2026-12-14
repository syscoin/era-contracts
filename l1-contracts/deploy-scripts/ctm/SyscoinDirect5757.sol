// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {SYSCOIN_MAINNET_CHAIN_ID, ZKSYS_PROTOCOL_VERSION} from "contracts/common/SyscoinConfig.sol";
import {Vm} from "forge-std/Vm.sol";
import {ChainTypeManagerBase} from "contracts/state-transition/ChainTypeManagerBase.sol";
import {IVerifier} from "contracts/state-transition/chain-interfaces/IVerifier.sol";

library SyscoinDirect5757 {
    Vm private constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    string private constant GENESIS_PATH = "../configs/genesis/zksync-os/syscoin-direct-5757.json";

    // Keep the profile digest in sync with the offline CREATE planner. A verification key alone
    // does not identify the code that implements verify().
    function checkAdapter(address _adapter) private view returns (string memory pins) {
        require(block.chainid == SYSCOIN_MAINNET_CHAIN_ID, "5757 requires NEVM 57");
        pins = VM.readFile("../tools/zksync-os-genesis-gen/qualification/5757-v33.2.json");
        require(
            sha256(bytes(pins)) == 0x61adad0339ce7b8ca09e5c22346992c90a78e662a9d631d81e1df5a74e21fa51,
            "5757 profile"
        );
        require(_adapter.codehash == VM.parseJsonBytes32(pins, ".adapter_runtime_keccak256"), "5757 adapter runtime");
        require(
            IVerifier(_adapter).verificationKeyHash() == VM.parseJsonBytes32(pins, ".verification_key_hash"),
            "5757 verification key"
        );
    }

    function genesisPath(address _adapter) internal view returns (string memory path) {
        string memory pins = checkAdapter(_adapter);
        path = GENESIS_PATH;
        bytes32 expected = VM.parseBytes32(string.concat("0x", VM.parseJsonString(pins, ".genesis_sha256")));
        require(sha256(bytes(VM.readFile(path))) == expected, "5757 genesis");
    }

    function checkCTM(ChainTypeManagerBase _ctm, address _adapter) internal view {
        string memory pins = checkAdapter(_adapter);
        uint256 version = _ctm.protocolVersion();
        require(_ctm.isZKsyncOS() && version == ZKSYS_PROTOCOL_VERSION, "5757 protocol");
        require(_ctm.protocolVersionVerifier(version) == _adapter, "5757 CTM adapter");
        require(_ctm.storedBatchZero() == VM.parseJsonBytes32(pins, ".stored_batch_zero_hash"), "5757 batch zero");
    }

    // Pin the ordered BLAKE2s hashes in DeployCTM, including the proxy. Compiler remappings
    // can change these runtimes even with identical Solidity sources.
    function checkBytecodes(bytes memory _hashes) internal pure {
        require(
            sha256(_hashes) == 0x4d622b0087f946bffd00e05c7c94fbb52a798cdc6fb772a098a18558cc7488c4,
            "5757 genesis runtime mismatch"
        );
    }

    // The server signs commit, prove and execute independently. Never fall back to the ETH operator.
    function checkOperators(address _commit, address _prove, address _execute) internal pure {
        require(_commit != address(0) && _prove != address(0) && _execute != address(0), "5757 missing operator");
        require(_commit != _prove && _commit != _execute && _prove != _execute, "5757 duplicate operator");
    }

    function checkDA(address _validator) internal view {
        require(
            _validator.codehash == 0xd95fb52bfeda364dfea70b4671663629bdaa7bc8b1aedc965e3729ec8d0b9b85,
            "5757 DA validator"
        );
    }
}
