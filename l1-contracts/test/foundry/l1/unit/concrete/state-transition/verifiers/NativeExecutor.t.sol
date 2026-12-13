// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {ExecutorFacet} from "contracts/state-transition/chain-deps/facets/Executor.sol";
import {IExecutor} from "contracts/state-transition/chain-interfaces/IExecutor.sol";
import {InvalidProof} from "contracts/common/L1ContractErrors.sol";
import {ISyscoinProofIndex, ZKsyncOSGkrVerifier} from "contracts/state-transition/verifiers/ZKsyncOSGkrVerifier.sol";
import {INDEX, RECURSION} from "./GkrTestConstants.sol";

contract NativeExecutorHarness is ExecutorFacet {
    constructor(
        ZKsyncOSGkrVerifier _verifier,
        StoredBatchInfo memory _previous,
        StoredBatchInfo memory _current
    ) reentrancyGuardInitializer {
        s.validators[msg.sender] = true;
        s.chainId = 5757;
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
    function testOnlyAdvanceCommittedBatchWithReceipt() public {
        IExecutor.StoredBatchInfo memory previous;
        previous.batchHash = keccak256("previous");
        IExecutor.StoredBatchInfo[] memory batches = new IExecutor.StoredBatchInfo[](1);
        batches[0].batchNumber = 1;
        batches[0].batchHash = keccak256("current");
        batches[0].commitment = keccak256("output");
        NativeExecutorHarness executor = new NativeExecutorHarness(
            new ZKsyncOSGkrVerifier(RECURSION),
            previous,
            batches[0]
        );
        bytes32 config = keccak256(abi.encode(uint256(5757), uint256(0), uint256(1 << 24), uint256(0)));
        bytes32 statement = keccak256(abi.encode(previous.batchHash, batches[0].batchHash, config, batches[0].commitment));
        bytes memory data = bytes.concat(hex"01", abi.encode(previous, batches, new uint256[](0)));
        bytes32 id = keccak256(abi.encode(RECURSION, statement));
        bytes memory query = abi.encodeCall(ISyscoinProofIndex.receipt, (id));
        vm.mockCall(INDEX, query, abi.encode(bytes32(0)));
        vm.expectRevert(InvalidProof.selector);
        executor.proveBatchesSharedBridge(address(executor), 1, 1, data);
        assertEq(executor.verified(), 0);
        vm.mockCall(INDEX, query, abi.encode(id));
        executor.proveBatchesSharedBridge(address(executor), 1, 1, data);
        assertEq(executor.verified(), 1);
    }
}
