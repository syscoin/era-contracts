// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

// Config.sol is a transitive metadata input to the pinned zkOS genesis runtimes.
// Keep settlement-only constants out of those bytecodes.
uint256 constant SYSCOIN_MAINNET_CHAIN_ID = 57;
uint256 constant SYSCOIN_TANENBAUM_CHAIN_ID = 5700;
uint256 constant ZKSYS_CHAIN_ID = 5757;
uint256 constant ZKSYS_PROTOCOL_VERSION = (33 << 32) + 2;
