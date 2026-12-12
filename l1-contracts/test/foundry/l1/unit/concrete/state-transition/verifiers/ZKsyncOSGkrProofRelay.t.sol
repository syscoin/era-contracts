// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {
    BATCH,
    DIGEST,
    RECURSION,
    SYSCOIN_MAINNET_CHAIN_ID,
    SYSCOIN_PRIVATE_CHAIN_ID,
    SYSCOIN_PROOF_WIRE_PRECOMPILE
} from "./GkrTestConstants.sol";
import {Test} from "forge-std/Test.sol";
import {ZKsyncOSGkrProofRelay} from "contracts/state-transition/verifiers/ZKsyncOSGkrProofRelay.sol";
import {ZKsyncOSGkrVerifier} from "contracts/state-transition/verifiers/ZKsyncOSGkrVerifier.sol";

contract RelayCallbackControl {
    function report(
        ZKsyncOSGkrVerifier _receipt,
        bytes32 _batch,
        bytes32 _recursion
    ) external returns (bytes32, bytes32) {
        _receipt.markVerified(_batch, _recursion);
        return (_batch, _recursion);
    }
}

contract ZKsyncOSGkrProofRelayTest is Test {
    ZKsyncOSGkrVerifier internal receipt;
    RelayCallbackControl internal wrap;
    ZKsyncOSGkrProofRelay internal relay;

    function setUp() public {
        vm.chainId(SYSCOIN_PRIVATE_CHAIN_ID);
        wrap = new RelayCallbackControl();
        receipt = new ZKsyncOSGkrVerifier(address(wrap), address(wrap).codehash, RECURSION);
        relay = new ZKsyncOSGkrProofRelay(receipt, receipt.verificationKeyHash());
    }

    function test_pinsPrivateChainAndVerifierIdentity() public {
        vm.expectRevert(ZKsyncOSGkrProofRelay.InvalidVerifier.selector);
        new ZKsyncOSGkrProofRelay(receipt, bytes32(uint256(1)));
        bytes32 vk = receipt.verificationKeyHash();
        vm.chainId(SYSCOIN_MAINNET_CHAIN_ID);
        vm.expectRevert(ZKsyncOSGkrProofRelay.InvalidVerifier.selector);
        new ZKsyncOSGkrProofRelay(receipt, vk);
    }

    function test_absentWireReverts() public {
        vm.recordLogs();
        vm.expectRevert(ZKsyncOSGkrProofRelay.InvalidReference.selector);
        relay.submitBlake2s(1, DIGEST, BATCH, hex"01");
        assertEq(vm.getRecordedLogs().length, 0);
    }

    function test_failedStatementCheckRollsBackReceipt() public {
        // Isolate receipt rollback. The mock wire and callback omit client authentication and proof verification.
        vm.mockCall(
            SYSCOIN_PROOF_WIRE_PRECOMPILE,
            abi.encode(DIGEST),
            abi.encodeCall(wrap.report, (receipt, BATCH, RECURSION))
        );
        uint256[] memory inputs = new uint256[](1);
        inputs[0] = uint256(BATCH);
        // Foundry records even reverted logs. Verify rollback by requiring a fresh first-receipt event on retry.
        vm.expectRevert(ZKsyncOSGkrProofRelay.InvalidProof.selector);
        relay.submitBlake2s(1, DIGEST, BATCH ^ bytes32(uint256(1)), hex"01");
        assertFalse(receipt.verify(inputs, new uint256[](0)));
        vm.expectEmit(address(receipt));
        emit ZKsyncOSGkrVerifier.BatchProofVerified(BATCH);
        relay.submitBlake2s(1, DIGEST, BATCH, hex"01");
        assertTrue(receipt.verify(inputs, new uint256[](0)));
    }
}
