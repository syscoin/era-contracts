// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ZKsyncOSGkrVerifier} from "./ZKsyncOSGkrVerifier.sol";

/// @notice Private NEVM relay for a proof published in a previous paired Core block.
contract ZKsyncOSGkrProofRelay {
    error InvalidVerifier();
    error InvalidReference();
    error InvalidProof();

    address public immutable WRAP;
    bytes32 public immutable WRAP_CODE_HASH;
    bytes32 public immutable RECURSION;

    constructor(ZKsyncOSGkrVerifier _receipt, bytes32 _expectedVerificationKeyHash) {
        if (block.chainid != 31337) revert InvalidVerifier();
        WRAP = _receipt.WRAP_VERIFIER();
        WRAP_CODE_HASH = _receipt.WRAP_RUNTIME_HASH();
        RECURSION = _receipt.RECURSION_HASH();
        if (
            WRAP.code.length == 0 ||
            WRAP.codehash != WRAP_CODE_HASH ||
            keccak256(abi.encode(WRAP, WRAP_CODE_HASH, RECURSION)) != _expectedVerificationKeyHash
        ) revert InvalidVerifier();
    }

    /// @dev The execution client authenticates the signed publication witness against the
    /// previous paired block before the EVM starts. 0x67 exposes only this transaction's wire.
    function submitBlake2s(
        uint64 _publicationHeight,
        bytes32 _digest,
        bytes32 _expectedBatch,
        bytes calldata _publication
    ) external {
        if (_publicationHeight == 0 || _publication.length == 0) revert InvalidReference();
        (bool available, bytes memory wire) = address(0x67).staticcall(abi.encode(_digest));
        if (!available || wire.length == 0) revert InvalidReference();
        if (WRAP.codehash != WRAP_CODE_HASH) revert InvalidVerifier();

        (bool verified, bytes memory result) = WRAP.call(wire);
        if (!verified || result.length != 64) revert InvalidProof();
        (bytes32 batch, bytes32 recursion) = abi.decode(result, (bytes32, bytes32));
        // A mismatch rolls back the verifier's receipt callback in the same transaction.
        if (batch != _expectedBatch || recursion != RECURSION) revert InvalidProof();
    }
}
