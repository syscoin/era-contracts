// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {SYSCOIN_MAINNET_CHAIN_ID, SYSCOIN_TANENBAUM_CHAIN_ID} from "contracts/common/SyscoinConfig.sol";
import {PROFILE_PATH} from "deploy-scripts/ctm/SyscoinDeploymentConfig.sol";
import {SyscoinDirect5757} from "deploy-scripts/ctm/SyscoinDirect5757.sol";
import {ZKsyncOSGkrVerifier} from "contracts/state-transition/verifiers/ZKsyncOSGkrVerifier.sol";

contract SyscoinDirect5757Test is Test {
    function check(address _adapter) external view {
        SyscoinDirect5757.genesisPath(_adapter);
    }

    function checkHashes(bytes memory _hashes) external pure {
        SyscoinDirect5757.checkBytecodes(_hashes);
    }

    function testRejectsWrongRegistrationRuntimes() public {
        vm.expectRevert("5757 genesis runtime mismatch");
        this.checkHashes(new bytes(11 * 32));
    }

    function operators(address _commit, address _prove, address _execute) external pure {
        SyscoinDirect5757.checkOperators(_commit, _prove, _execute);
    }

    function testRequiresSplitOperators() public {
        address a = address(1);
        address b = address(2);
        address c = address(3);
        this.operators(a, b, c);
        vm.expectRevert("5757 missing operator");
        this.operators(address(0), b, c);
        vm.expectRevert("5757 missing operator");
        this.operators(a, address(0), c);
        vm.expectRevert("5757 missing operator");
        this.operators(a, b, address(0));
        vm.expectRevert("5757 duplicate operator");
        this.operators(a, a, c);
        vm.expectRevert("5757 duplicate operator");
        this.operators(a, b, a);
        vm.expectRevert("5757 duplicate operator");
        this.operators(a, b, b);
    }

    function testRejectsOtherSettlementChain() public {
        vm.chainId(SYSCOIN_TANENBAUM_CHAIN_ID);
        vm.expectRevert("5757 requires NEVM 57");
        this.check(address(0));
    }

    function testRejectsDifferentRuntimeWithSameKey() public {
        vm.chainId(SYSCOIN_MAINNET_CHAIN_ID);
        string memory pins = vm.readFile(PROFILE_PATH);
        bytes32 vk = vm.parseJsonBytes32(pins, ".verification_key_hash");
        ZKsyncOSGkrVerifier adapter = new ZKsyncOSGkrVerifier(vm.parseJsonBytes32(pins, ".recursion_hash"));
        assertEq(adapter.verificationKeyHash(), vk);
        vm.etch(address(adapter), bytes.concat(address(adapter).code, hex"00"));
        assertEq(adapter.verificationKeyHash(), vk);
        vm.expectRevert("5757 adapter runtime");
        this.check(address(adapter));
    }
}
