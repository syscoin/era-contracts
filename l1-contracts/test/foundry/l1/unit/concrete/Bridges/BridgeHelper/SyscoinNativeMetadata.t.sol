// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {IL1Nullifier} from "contracts/bridge/interfaces/IL1Nullifier.sol";
import {L1NativeTokenVault} from "contracts/bridge/ntv/L1NativeTokenVault.sol";
import {ETH_TOKEN_ADDRESS, MAINNET_CHAIN_ID} from "contracts/common/Config.sol";
import {SYSCOIN_MAINNET_CHAIN_ID, SYSCOIN_TANENBAUM_CHAIN_ID, ZKSYS_CHAIN_ID} from "contracts/common/SyscoinConfig.sol";
import {DataEncoding} from "contracts/common/libraries/DataEncoding.sol";
import {ZKChainStorage} from "contracts/state-transition/chain-deps/ZKChainStorage.sol";
import {ZKChainSpecificForceDeploymentsData} from "contracts/state-transition/l2-deps/IL2GenesisUpgrade.sol";
import {L1FixedForceDeploymentsHelper} from "contracts/upgrades/L1FixedForceDeploymentsHelper.sol";
import {L2UpgradeTxLib} from "contracts/upgrades/L2UpgradeTxLib.sol";

contract SyscoinNativeMetadataTest is Test, L1FixedForceDeploymentsHelper {
    ZKChainStorage private chain;
    L1NativeTokenVault public nativeTokenVault;
    address public immutable assetRouter = address(this);

    // This contract stands in for the hub and router to isolate the real vault and both metadata encoders.
    function setAssetHandlerAddressThisChain(bytes32, address) external {}

    function baseTokenAssetId(uint256) external view returns (bytes32) {
        return chain.baseTokenAssetId;
    }

    function test_Syscoin() public {
        _check(SYSCOIN_MAINNET_CHAIN_ID, "Syscoin", "SYS");
    }

    function test_Tanenbaum() public {
        _check(SYSCOIN_TANENBAUM_CHAIN_ID, "Tanenbaum Syscoin", "TSYS");
    }

    function test_Ethereum() public {
        _check(MAINNET_CHAIN_ID, "Ether", "ETH");
        bytes memory etherMetadata = nativeTokenVault.getERC20Getters(ETH_TOKEN_ADDRESS, MAINNET_CHAIN_ID);
        vm.chainId(SYSCOIN_MAINNET_CHAIN_ID);
        assertEq(nativeTokenVault.getERC20Getters(ETH_TOKEN_ADDRESS, MAINNET_CHAIN_ID), etherMetadata);
    }

    function _check(uint256 _origin, string memory _name, string memory _symbol) private {
        vm.chainId(_origin);
        nativeTokenVault = new L1NativeTokenVault(address(2), assetRouter, IL1Nullifier(address(3)));
        nativeTokenVault.registerEthToken();
        chain.bridgehub = address(this);
        chain.baseTokenAssetId = nativeTokenVault.BASE_TOKEN_ASSET_ID();
        assertEq(nativeTokenVault.originChainId(chain.baseTokenAssetId), _origin);
        assertEq(
            nativeTokenVault.getERC20Getters(ETH_TOKEN_ADDRESS, _origin),
            DataEncoding.encodeTokenData(_origin, abi.encode(_name), abi.encode(_symbol), abi.encode(uint8(18)))
        );

        bytes memory encoded = getZKChainSpecificForceDeploymentsData(chain, address(0), ETH_TOKEN_ADDRESS);
        ZKChainSpecificForceDeploymentsData memory data = abi.decode(encoded, (ZKChainSpecificForceDeploymentsData));
        assertEq(data.baseTokenMetadata.name, _name);
        assertEq(data.baseTokenMetadata.symbol, _symbol);
        assertEq(data.baseTokenMetadata.decimals, 18);
        assertEq(data.baseTokenBridgingData.originChainId, _origin);
        assertEq(data.baseTokenBridgingData.originToken, ETH_TOKEN_ADDRESS);
        assertEq(L2UpgradeTxLib.buildChainSpecificForceDeploymentsData(address(this), ZKSYS_CHAIN_ID), encoded);
    }
}
