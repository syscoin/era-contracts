// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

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
    bytes32 internal constant DIGEST = keccak256("sidecar key");
    bytes32 internal constant BATCH = keccak256("registered batch");
    bytes32 internal constant RECURSION = keccak256("release recursion");
    ZKsyncOSGkrVerifier internal receipt;
    RelayCallbackControl internal wrap;
    ZKsyncOSGkrProofRelay internal relay;

    function setUp() public {
        vm.chainId(31337);
        wrap = new RelayCallbackControl();
        receipt = new ZKsyncOSGkrVerifier(address(wrap), address(wrap).codehash, RECURSION);
        relay = new ZKsyncOSGkrProofRelay(receipt, receipt.verificationKeyHash());
    }

    function test_pinsPrivateChainAndVerifierIdentity() public {
        vm.expectRevert(ZKsyncOSGkrProofRelay.InvalidVerifier.selector);
        new ZKsyncOSGkrProofRelay(receipt, bytes32(uint256(1)));
        bytes32 vk = receipt.verificationKeyHash();
        vm.chainId(57);
        vm.expectRevert(ZKsyncOSGkrProofRelay.InvalidVerifier.selector);
        new ZKsyncOSGkrProofRelay(receipt, vk);
    }

    function test_absentWireReverts() public {
        vm.expectRevert(ZKsyncOSGkrProofRelay.InvalidReference.selector);
        relay.submitBlake2s(1, DIGEST, BATCH, hex"01");
    }

    function test_failedStatementCheckRollsBackReceipt() public {
        vm.mockCall(address(0x67), abi.encode(DIGEST), abi.encodeCall(wrap.report, (receipt, BATCH, RECURSION)));
        uint256[] memory inputs = new uint256[](1);
        inputs[0] = uint256(BATCH);
        vm.expectRevert(ZKsyncOSGkrProofRelay.InvalidProof.selector);
        relay.submitBlake2s(1, DIGEST, BATCH ^ bytes32(uint256(1)), hex"01");
        assertFalse(receipt.verify(inputs, new uint256[](0)));
        relay.submitBlake2s(1, DIGEST, BATCH, hex"01");
        assertTrue(receipt.verify(inputs, new uint256[](0)));
    }
}
