// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {SyscoinDirect5757} from "deploy-scripts/ctm/SyscoinDirect5757.sol";
import {ZKsyncOSGkrVerifier} from "contracts/state-transition/verifiers/ZKsyncOSGkrVerifier.sol";
import {RECURSION} from "foundry-test/l1/unit/concrete/state-transition/verifiers/GkrTestConstants.sol";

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
        vm.chainId(5700);
        vm.expectRevert("5757 requires NEVM 57");
        this.check(address(0));
    }

    function testRejectsDifferentRuntimeWithSameKey() public {
        vm.chainId(57);
        ZKsyncOSGkrVerifier adapter = new ZKsyncOSGkrVerifier(RECURSION);
        bytes32 vk = adapter.verificationKeyHash();
        vm.etch(address(adapter), bytes.concat(address(adapter).code, hex"00"));
        assertEq(adapter.verificationKeyHash(), vk);
        vm.expectRevert("5757 adapter runtime");
        this.check(address(adapter));
    }
}
