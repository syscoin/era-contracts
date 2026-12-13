// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {INDEX, BATCH_100, BATCH_1000, RECEIPT_100, RECEIPT_1000, RECURSION} from "./GkrTestConstants.sol";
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
        assertFalse(verifier.verify(_inputs(BATCH_100), proof));
        vm.mockCall(INDEX, abi.encodeCall(ISyscoinProofIndex.receipt, (RECEIPT_100)), abi.encode(RECEIPT_100));
        assertTrue(verifier.verify(_inputs(BATCH_100), proof));
        assertFalse(verifier.verify(_inputs(BATCH_100 ^ bytes32(uint256(1))), proof));
        assertFalse(verifier.verify(_inputs(BATCH_1000), proof));
        vm.mockCall(INDEX, abi.encodeCall(ISyscoinProofIndex.receipt, (RECEIPT_1000)), abi.encode(RECEIPT_1000));
        assertTrue(verifier.verify(_inputs(BATCH_1000), proof));
        // After a reorg only the first receipt remains in the NEVM index.
        vm.mockCall(INDEX, abi.encodeCall(ISyscoinProofIndex.receipt, (RECEIPT_1000)), abi.encode(bytes32(0)));
        assertFalse(verifier.verify(_inputs(BATCH_1000), proof));
        assertTrue(verifier.verify(_inputs(BATCH_100), proof));
    }

    function testRequiresExactEchoAndCanonicalProofReference() public {
        bytes memory query = abi.encodeCall(ISyscoinProofIndex.receipt, (RECEIPT_100));
        vm.mockCall(INDEX, query, abi.encode(RECEIPT_1000));
        assertFalse(verifier.verify(_inputs(BATCH_100), new uint256[](0)));
        vm.mockCall(INDEX, query, abi.encode(RECEIPT_100));
        assertFalse(verifier.verify(_inputs(BATCH_100), new uint256[](1)));
        assertFalse(verifier.verify(new uint256[](0), new uint256[](0)));
        uint256[] memory pair = new uint256[](2);
        pair[0] = uint256(BATCH_100);
        pair[1] = uint256(BATCH_1000);
        assertFalse(verifier.verify(pair, new uint256[](0)));
    }

    function testVerifierIdentity() public {
        assertEq(verifier.RECURSION_HASH(), RECURSION);
        assertEq(verifier.verificationKeyHash(), keccak256(abi.encode(INDEX, RECURSION)));
        vm.expectRevert(ZKsyncOSGkrVerifier.InvalidRecursionHash.selector);
        new ZKsyncOSGkrVerifier(bytes32(0));
    }
}
