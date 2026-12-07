// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IVerifier} from "../chain-interfaces/IVerifier.sol";

/// @notice Authorizes one GKR/WHIR verifier deployment and recursion chain for single-batch settlement.
/// @dev The generated verifier calls markVerified only after checking the complete wrap. Executor supplies
/// the full batch hash to verify after checking the stored batches and chain configuration.
contract ZKsyncOSGkrVerifier is IVerifier {
    error InvalidVerifierCode();
    error InvalidRecursionHash();
    error UnauthorizedVerifier();

    address public immutable WRAP_VERIFIER;
    bytes32 public immutable WRAP_RUNTIME_HASH;
    bytes32 public immutable RECURSION_HASH;

    mapping(bytes32 publicInput => bool) private verified;

    event BatchProofVerified(bytes32 indexed publicInput);

    /// @param _wrapVerifier The generated verifier configured to call this contract at its predicted address.
    /// @param _wrapRuntimeHash Independently reproduced runtime hash including registry, setup, setup hash and final PC.
    /// @param _recursionHash Expected hash derived from the release guest and its fixed recursion schedule.
    constructor(address _wrapVerifier, bytes32 _wrapRuntimeHash, bytes32 _recursionHash) {
        if (_wrapVerifier.code.length == 0 || _wrapVerifier.codehash != _wrapRuntimeHash) revert InvalidVerifierCode();
        if (_recursionHash == bytes32(0)) revert InvalidRecursionHash();
        WRAP_VERIFIER = _wrapVerifier;
        WRAP_RUNTIME_HASH = _wrapRuntimeHash;
        RECURSION_HASH = _recursionHash;
    }

    /// @notice Records the two words authenticated by the pinned wrap verifier.
    function markVerified(bytes32 _publicInput, bytes32 _auxInput) external {
        if (msg.sender != WRAP_VERIFIER || msg.sender.codehash != WRAP_RUNTIME_HASH) revert UnauthorizedVerifier();
        if (_auxInput != RECURSION_HASH) revert InvalidRecursionHash();
        if (!verified[_publicInput]) {
            verified[_publicInput] = true;
            emit BatchProofVerified(_publicInput);
        }
    }

    /// @inheritdoc IVerifier
    /// @dev The proof is submitted to WRAP_VERIFIER separately. An empty word array is the canonical reference.
    function verify(uint256[] calldata _publicInputs, uint256[] calldata _proof) external view override returns (bool) {
        return _publicInputs.length == 1 && _proof.length == 0 && verified[bytes32(_publicInputs[0])];
    }

    /// @inheritdoc IVerifier
    function verificationKeyHash() external view override returns (bytes32) {
        return keccak256(abi.encode(WRAP_VERIFIER, WRAP_RUNTIME_HASH, RECURSION_HASH));
    }
}
