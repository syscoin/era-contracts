// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {INDEX, BATCH_900001, BATCH_3840000, RECEIPT_900001, RECEIPT_3840000, RECURSION} from "./GkrTestConstants.sol";
import {ISyscoinProofIndex, ZKsyncOSGkrVerifier} from "contracts/state-transition/verifiers/ZKsyncOSGkrVerifier.sol";

contract ZKsyncOSGkrVerifierTest is Test {
    ZKsyncOSGkrVerifier internal verifier;

    function setUp() public {
        verifier = new ZKsyncOSGkrVerifier(RECURSION);
        vm.mockCall(INDEX, abi.encodePacked(ISyscoinProofIndex.receipt.selector), abi.encode(bytes32(0)));
    }

    function _inputs(bytes32 _batch) internal pure returns (uint256[] memory result) {
        result = new uint256[](1);
        result[0] = uint256(_batch);
    }

    function testLiveReceipts() public {
        uint256[] memory proof = new uint256[](0);
        assertFalse(verifier.verify(_inputs(BATCH_900001), proof));
        vm.mockCall(INDEX, abi.encodeCall(ISyscoinProofIndex.receipt, (RECEIPT_900001)), abi.encode(RECEIPT_900001));
        assertTrue(verifier.verify(_inputs(BATCH_900001), proof));
        assertFalse(verifier.verify(_inputs(BATCH_900001 ^ bytes32(uint256(1))), proof));
        assertFalse(verifier.verify(_inputs(BATCH_3840000), proof));
        vm.mockCall(INDEX, abi.encodeCall(ISyscoinProofIndex.receipt, (RECEIPT_3840000)), abi.encode(RECEIPT_3840000));
        assertTrue(verifier.verify(_inputs(BATCH_3840000), proof));
        // After a reorg only the first receipt remains in the NEVM index.
        vm.mockCall(INDEX, abi.encodeCall(ISyscoinProofIndex.receipt, (RECEIPT_3840000)), abi.encode(bytes32(0)));
        assertFalse(verifier.verify(_inputs(BATCH_3840000), proof));
        assertTrue(verifier.verify(_inputs(BATCH_900001), proof));
    }

    function testRequiresExactEchoAndCanonicalProofReference() public {
        bytes memory query = abi.encodeCall(ISyscoinProofIndex.receipt, (RECEIPT_900001));
        vm.mockCall(INDEX, query, abi.encode(RECEIPT_3840000));
        assertFalse(verifier.verify(_inputs(BATCH_900001), new uint256[](0)));
        vm.mockCall(INDEX, query, abi.encode(RECEIPT_900001));
        assertFalse(verifier.verify(_inputs(BATCH_900001), new uint256[](1)));
        assertFalse(verifier.verify(new uint256[](0), new uint256[](0)));
        uint256[] memory pair = new uint256[](2);
        pair[0] = uint256(BATCH_900001);
        pair[1] = uint256(BATCH_3840000);
        assertFalse(verifier.verify(pair, new uint256[](0)));
    }

    function testVerifierIdentity() public {
        assertEq(verifier.RECURSION_HASH(), RECURSION);
        assertEq(verifier.verificationKeyHash(), keccak256(abi.encode(INDEX, RECURSION)));
        vm.expectRevert(ZKsyncOSGkrVerifier.InvalidRecursionHash.selector);
        new ZKsyncOSGkrVerifier(bytes32(0));
    }
}
