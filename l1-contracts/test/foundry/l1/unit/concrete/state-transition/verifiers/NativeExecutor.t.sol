// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {ExecutorFacet} from "contracts/state-transition/chain-deps/facets/Executor.sol";
import {IExecutor} from "contracts/state-transition/chain-interfaces/IExecutor.sol";
import {InvalidProof} from "contracts/common/L1ContractErrors.sol";
import {ISyscoinProofIndex, ZKsyncOSGkrVerifier} from "contracts/state-transition/verifiers/ZKsyncOSGkrVerifier.sol";
import {
    EDGE_CHAIN_ID,
    INDEX,
    RECURSION,
    LAB_RECURSION,
    RECEIPT_100,
    RECEIPT_1000,
    PREV_100,
    NEXT_100,
    OUTPUT_100,
    NEXT_ZERO_TIP,
    OUTPUT_ZERO_TIP,
    RECEIPT_ZERO_TIP,
    PREV_1000,
    NEXT_1000,
    OUTPUT_1000,
    LOGS_ROOT
} from "./GkrTestConstants.sol";

contract NativeExecutorHarness is ExecutorFacet {
    constructor(
        ZKsyncOSGkrVerifier _verifier,
        StoredBatchInfo memory _previous,
        StoredBatchInfo memory _current
    ) reentrancyGuardInitializer {
        s.validators[msg.sender] = true;
        s.chainId = EDGE_CHAIN_ID;
        s.zksyncOS = true;
        s.verifier = _verifier;
        s.totalBatchesVerified = _previous.batchNumber;
        s.totalBatchesCommitted = _current.batchNumber;
        s.storedBatchHashes[_previous.batchNumber] = keccak256(abi.encode(_previous));
        s.storedBatchHashes[_current.batchNumber] = keccak256(abi.encode(_current));
    }

    function verified() external view returns (uint256) {
        return s.totalBatchesVerified;
    }
}

contract NativeExecutorTest is Test {
    // Foundry lacks the NEVM precompile. Stub only the exact receipt of the recorded proof.
    // Each case starts from its own seeded batch zero.
    function testOnlyAdvanceCommittedBatchWithReceipt() public {
        _prove(RECURSION, PREV_100, NEXT_100, OUTPUT_100, RECEIPT_100);
        _prove(RECURSION, PREV_100, NEXT_ZERO_TIP, OUTPUT_ZERO_TIP, RECEIPT_ZERO_TIP);
        _prove(LAB_RECURSION, PREV_1000, NEXT_1000, OUTPUT_1000, RECEIPT_1000);
    }

    function _prove(bytes32 _profile, bytes32 _prev, bytes32 _next, bytes32 _output, bytes32 _id) private {
        IExecutor.StoredBatchInfo memory previous;
        previous.batchHash = _prev;
        previous.priorityOperationsHash = keccak256("");
        previous.commitment = bytes32(uint256(1));
        IExecutor.StoredBatchInfo[] memory batches = new IExecutor.StoredBatchInfo[](1);
        batches[0].batchNumber = 1;
        batches[0].batchHash = _next;
        batches[0].priorityOperationsHash = keccak256("");
        batches[0].l2LogsTreeRoot = LOGS_ROOT;
        batches[0].commitment = _output;
        NativeExecutorHarness executor = new NativeExecutorHarness(
            new ZKsyncOSGkrVerifier(_profile),
            previous,
            batches[0]
        );
        bytes memory data = bytes.concat(hex"01", abi.encode(previous, batches, new uint256[](0)));
        bytes memory query = abi.encodeCall(ISyscoinProofIndex.receipt, (_id));
        vm.mockCall(INDEX, query, abi.encode(bytes32(0)));
        vm.expectRevert(InvalidProof.selector);
        executor.proveBatchesSharedBridge(address(executor), 1, 1, data);
        assertEq(executor.verified(), 0);
        vm.mockCall(INDEX, query, abi.encode(_id));
        executor.proveBatchesSharedBridge(address(executor), 1, 1, data);
        assertEq(executor.verified(), 1);
    }
}
