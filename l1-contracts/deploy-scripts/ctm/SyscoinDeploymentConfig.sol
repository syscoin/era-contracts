// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

// Keep deployment pins out of SyscoinConfig.sol so repinning a profile does not change L1 runtime metadata.
bytes32 constant ZKSYS_PROFILE_SHA256 = 0xd819d4348753fec288e3354d9bbede496e016c175a5587e07b478014cf70032f;
bytes32 constant ZKSYS_GENESIS_BYTECODES_SHA256 = 0x4d622b0087f946bffd00e05c7c94fbb52a798cdc6fb772a098a18558cc7488c4;
bytes32 constant ZKSYS_DA_VALIDATOR_CODEHASH = 0xd95fb52bfeda364dfea70b4671663629bdaa7bc8b1aedc965e3729ec8d0b9b85;
