// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IVerifier} from "../chain-interfaces/IVerifier.sol";

/// @dev NEVM echoes the requested ID only for a native proof checked by Core on this chain.
interface ISyscoinProofIndex {
    function receipt(bytes32 _id) external view returns (bytes32);
}

/// @notice Looks up one full-width batch statement under the release recursion program.
contract ZKsyncOSGkrVerifier is IVerifier {
    error InvalidRecursionHash();

    ISyscoinProofIndex internal constant PROOF_INDEX = ISyscoinProofIndex(address(0x67));
    bytes32 public immutable RECURSION_HASH;

    /// @param _recursionHash Hash derived from the release guest and its fixed recursion schedule.
    constructor(bytes32 _recursionHash) {
        if (_recursionHash == bytes32(0)) {
            revert InvalidRecursionHash();
        }
        RECURSION_HASH = _recursionHash;
    }

    /// @inheritdoc IVerifier
    /// @dev Executor supplies the statement from committed batches. The proof travels in a Core sidecar.
    function verify(uint256[] calldata _publicInputs, uint256[] calldata _proof) external view override returns (bool) {
        if (_publicInputs.length != 1 || _proof.length != 0) {
            return false;
        }
        bytes32 id = keccak256(abi.encode(RECURSION_HASH, _publicInputs[0]));
        return id != bytes32(0) && PROOF_INDEX.receipt(id) == id;
    }

    /// @inheritdoc IVerifier
    function verificationKeyHash() external view override returns (bytes32) {
        return keccak256(abi.encode(PROOF_INDEX, RECURSION_HASH));
    }
}
