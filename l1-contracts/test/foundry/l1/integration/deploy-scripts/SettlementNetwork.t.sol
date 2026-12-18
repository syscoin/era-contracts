// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test, stdError} from "forge-std/Test.sol";
import {MAINNET_CHAIN_ID} from "contracts/common/Config.sol";
import {SYSCOIN_MAINNET_CHAIN_ID, SYSCOIN_TANENBAUM_CHAIN_ID} from "contracts/common/SyscoinConfig.sol";
import {CommitterFacet} from "contracts/state-transition/chain-deps/facets/Committer.sol";
import {IVerifier} from "contracts/state-transition/chain-interfaces/IVerifier.sol";
import {IVerifierV2} from "contracts/state-transition/chain-interfaces/IVerifierV2.sol";
import {EraTestnetVerifier} from "contracts/state-transition/verifiers/EraTestnetVerifier.sol";
import {ZKsyncOSTestnetVerifier} from "contracts/state-transition/verifiers/ZKsyncOSTestnetVerifier.sol";

contract CommitWindow is CommitterFacet {
    constructor(uint256 _l1ChainId) CommitterFacet(_l1ChainId) {}

    function window() external view returns (uint256) {
        return COMMIT_TIMESTAMP_NOT_OLDER;
    }
}

contract SettlementNetworkTest is Test {
    function testProductionSettlement() public {
        _checkMainnet(SYSCOIN_MAINNET_CHAIN_ID);
        _checkMainnet(MAINNET_CHAIN_ID);
    }

    function _checkMainnet(uint256 _chainId) private {
        // A gateway can host the facet on a different chain than the settlement chain.
        vm.chainId(SYSCOIN_TANENBAUM_CHAIN_ID);
        assertEq(new CommitWindow(_chainId).window(), 3 days);
        vm.chainId(_chainId);
        vm.expectRevert(stdError.assertionError);
        new ZKsyncOSTestnetVerifier(IVerifier(address(1)));
        vm.expectRevert(stdError.assertionError);
        new EraTestnetVerifier(IVerifierV2(address(2)), IVerifier(address(1)));
    }

    function testTanenbaum() public {
        vm.chainId(SYSCOIN_TANENBAUM_CHAIN_ID);
        assertEq(new CommitWindow(SYSCOIN_TANENBAUM_CHAIN_ID).window(), 30 days);
        assertTrue(new ZKsyncOSTestnetVerifier(IVerifier(address(1))).IS_TESTNET_VERIFIER());
        assertTrue(new EraTestnetVerifier(IVerifierV2(address(2)), IVerifier(address(1))).IS_TESTNET_VERIFIER());
    }
}
