// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

bytes32 constant BATCH = keccak256("stored batch");
bytes32 constant RECURSION = keccak256("release recursion");
bytes32 constant DIGEST = keccak256("sidecar key");
uint256 constant SYSCOIN_MAINNET_CHAIN_ID = 57;
uint256 constant SYSCOIN_PRIVATE_CHAIN_ID = 31337;
address constant SYSCOIN_PROOF_WIRE_PRECOMPILE = address(0x67);
