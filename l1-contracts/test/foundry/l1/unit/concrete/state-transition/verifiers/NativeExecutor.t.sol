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
    RECEIPT_900001,
    RECEIPT_3840000,
    PREV_900001,
    NEXT_900001,
    OUTPUT_900001,
    PREV_3840000,
    NEXT_3840000,
    OUTPUT_3840000,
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
    // Each measured guest input starts from a different state. Seed its own previously verified parent.
    function testOnlyAdvanceCommittedBatchWithReceipt() public {
        _prove(900001, PREV_900001, NEXT_900001, OUTPUT_900001, RECEIPT_900001);
        _prove(3840000, PREV_3840000, NEXT_3840000, OUTPUT_3840000, RECEIPT_3840000);
    }

    function _prove(uint64 _number, bytes32 _prev, bytes32 _next, bytes32 _output, bytes32 _id) private {
        IExecutor.StoredBatchInfo memory previous;
        previous.batchNumber = _number - 1;
        previous.batchHash = _prev;
        IExecutor.StoredBatchInfo[] memory batches = new IExecutor.StoredBatchInfo[](1);
        batches[0].batchNumber = _number;
        batches[0].batchHash = _next;
        batches[0].priorityOperationsHash = keccak256("");
        batches[0].l2LogsTreeRoot = LOGS_ROOT;
        batches[0].commitment = _output;
        NativeExecutorHarness executor = new NativeExecutorHarness(
            new ZKsyncOSGkrVerifier(RECURSION),
            previous,
            batches[0]
        );
        bytes memory data = bytes.concat(hex"01", abi.encode(previous, batches, new uint256[](0)));
        bytes memory query = abi.encodeCall(ISyscoinProofIndex.receipt, (_id));
        vm.mockCall(INDEX, query, abi.encode(bytes32(0)));
        vm.expectRevert(InvalidProof.selector);
        executor.proveBatchesSharedBridge(address(executor), _number, _number, data);
        assertEq(executor.verified(), _number - 1);
        vm.mockCall(INDEX, query, abi.encode(_id));
        executor.proveBatchesSharedBridge(address(executor), _number, _number, data);
        assertEq(executor.verified(), _number);
    }
}
