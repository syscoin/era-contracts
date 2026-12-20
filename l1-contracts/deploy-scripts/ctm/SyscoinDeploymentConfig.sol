// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Vm} from "forge-std/Vm.sol";

Vm constant VM = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
string constant GENESIS_PATH = "../configs/genesis/zksync-os/syscoin-direct-5757.json";
string constant PROFILE_PATH = "../tools/zksync-os-genesis-gen/qualification/5757-v33.2.json";

// Keep deployment pins out of SyscoinConfig.sol so repinning a profile does not change L1 runtime metadata.
bytes32 constant ZKSYS_PROFILE_SHA256 = 0xf0fd462b7b34f013edd5ccdad4e7ad92728de6fb787be8e7627dbd97a83766e2;
bytes32 constant ZKSYS_GENESIS_BYTECODES_SHA256 = 0x4d622b0087f946bffd00e05c7c94fbb52a798cdc6fb772a098a18558cc7488c4;
bytes32 constant ZKSYS_DA_VALIDATOR_CODEHASH = 0xd95fb52bfeda364dfea70b4671663629bdaa7bc8b1aedc965e3729ec8d0b9b85;
