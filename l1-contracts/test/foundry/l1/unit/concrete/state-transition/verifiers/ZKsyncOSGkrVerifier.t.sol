// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {BATCH, RECURSION} from "./GkrTestConstants.sol";
import {ZKsyncOSGkrVerifier} from "contracts/state-transition/verifiers/ZKsyncOSGkrVerifier.sol";

// Isolate receipt handling and caller checks. Full proof verification runs in test/gkr-settlement.
contract GkrCallbackSource {
    function report(ZKsyncOSGkrVerifier _registry, bytes32 _publicInput, bytes32 _auxInput) external {
        _registry.markVerified(_publicInput, _auxInput);
    }
}

contract ZKsyncOSGkrVerifierTest is Test {
    GkrCallbackSource internal source;
    ZKsyncOSGkrVerifier internal verifier;

    function setUp() public {
        source = new GkrCallbackSource();
        verifier = new ZKsyncOSGkrVerifier(address(source), address(source).codehash, RECURSION);
    }

    function inputs(bytes32 _batch) internal pure returns (uint256[] memory result) {
        result = new uint256[](1);
        result[0] = uint256(_batch);
    }

    function test_settlementRequiresAnAuthenticatedExactBatch() public {
        uint256[] memory emptyProof = new uint256[](0);
        assertFalse(verifier.verify(inputs(BATCH), emptyProof));
        vm.expectEmit(address(verifier));
        emit ZKsyncOSGkrVerifier.BatchProofVerified(BATCH);
        source.report(verifier, BATCH, RECURSION);
        vm.recordLogs();
        source.report(verifier, BATCH, RECURSION);
        assertEq(vm.getRecordedLogs().length, 0);
        assertTrue(verifier.verify(inputs(BATCH), emptyProof));
        assertFalse(verifier.verify(inputs(BATCH ^ bytes32(uint256(1))), emptyProof));
        assertFalse(verifier.verify(new uint256[](0), emptyProof));
        assertFalse(verifier.verify(new uint256[](2), emptyProof));
        assertFalse(verifier.verify(inputs(BATCH), new uint256[](1)));
    }

    function test_wrongRecursionAndDirectCallbackCannotRecordABatch() public {
        vm.expectRevert(ZKsyncOSGkrVerifier.InvalidRecursionHash.selector);
        source.report(verifier, BATCH, bytes32(uint256(RECURSION) ^ 1));
        vm.expectRevert(ZKsyncOSGkrVerifier.UnauthorizedVerifier.selector);
        verifier.markVerified(BATCH, RECURSION);
        assertFalse(verifier.verify(inputs(BATCH), new uint256[](0)));
    }

    function test_pinsDeploymentAndRecursion() public {
        assertEq(
            verifier.verificationKeyHash(),
            keccak256(abi.encode(address(source), address(source).codehash, RECURSION))
        );
        vm.expectRevert(ZKsyncOSGkrVerifier.InvalidVerifierCode.selector);
        new ZKsyncOSGkrVerifier(address(this), address(source).codehash, RECURSION);
        vm.expectRevert(ZKsyncOSGkrVerifier.InvalidVerifierCode.selector);
        new ZKsyncOSGkrVerifier(address(0x1234), address(0x1234).codehash, RECURSION);
        vm.expectRevert(ZKsyncOSGkrVerifier.InvalidRecursionHash.selector);
        new ZKsyncOSGkrVerifier(address(source), address(source).codehash, bytes32(0));
        vm.etch(address(source), hex"00");
        vm.prank(address(source));
        vm.expectRevert(ZKsyncOSGkrVerifier.UnauthorizedVerifier.selector);
        verifier.markVerified(BATCH, RECURSION);
    }
}
