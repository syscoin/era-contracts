// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {MAINNET_CHAIN_ID} from "./Config.sol";
import {TokenMetadata} from "./Messaging.sol";
import {SYSCOIN_MAINNET_CHAIN_ID, SYSCOIN_TANENBAUM_CHAIN_ID} from "./SyscoinConfig.sol";

/// @notice Shares the production commit window and test-verifier restrictions across settlement networks.
/// @param _chainId The underlying settlement chain ID, which may differ from the chain hosting the facet.
function isSettlementMainnet(uint256 _chainId) pure returns (bool) {
    return _chainId == MAINNET_CHAIN_ID || _chainId == SYSCOIN_MAINNET_CHAIN_ID;
}

/// @notice Resolves the native-token sentinel using its origin chain.
/// @param _originChainId The registered token origin, independent of the settlement chain.
function nativeTokenMetadata(uint256 _originChainId) pure returns (TokenMetadata memory) {
    if (_originChainId == SYSCOIN_MAINNET_CHAIN_ID) {
        return TokenMetadata("Syscoin", "SYS", 18);
    }
    if (_originChainId == SYSCOIN_TANENBAUM_CHAIN_ID) {
        return TokenMetadata("Tanenbaum Syscoin", "TSYS", 18);
    }
    return TokenMetadata("Ether", "ETH", 18);
}
