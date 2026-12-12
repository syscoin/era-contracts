// SPDX-License-Identifier: MIT
pragma solidity =0.8.38;

import {MergedBase} from "./MergedBase.sol";

interface IReceiptVerifier {
    function verify(uint256[] calldata _publicInputs, uint256[] calldata _proof) external view returns (bool);
}

interface ICreateNonce {
    function getNonce(address _account) external view returns (uint64);
    function computeCreateAddress(address _deployer, uint256 _nonce) external pure returns (address);
}

/// Runs inside the pinned upstream Forge project to exercise the generated verifier and the Era artifact together.
contract GkrSettlementTest is MergedBase {
    bytes proof;
    bytes32 statement;
    bytes32 recursion;

    function setUp() external {
        _installSetup();
        proof = _hex(string.concat(DATA, "single_tx_calldata.hex"));
        (statement, recursion) = abi.decode(_hex(string.concat(DATA, "verified_mark.hex")), (bytes32, bytes32));
    }

    function deployPair(bytes32 _expectedRecursion) internal returns (IReceiptVerifier receipt, address wrap) {
        // The wrap constructor binds the registry address. Deploy the registry immediately after it.
        ICreateNonce nonces = ICreateNonce(address(vm));
        address predicted = nonces.computeCreateAddress(address(this), uint256(nonces.getNonce(address(this))) + 1);
        (wrap, , ) = _deployVerifier(VERIFIER_ARTIFACT, predicted, setupAddress, programValues);
        string memory artifact = vm.readFile(string.concat(DATA, "era-receipt.json"));
        bytes memory init = abi.encodePacked(
            vm.parseJsonBytes(artifact, ".bytecode.object"),
            abi.encode(wrap, wrap.codehash, _expectedRecursion)
        );
        (address deployed, ) = _create(init);
        require(deployed == predicted, "registry and wrap disagree");
        receipt = IReceiptVerifier(deployed);
    }

    function accepts(IReceiptVerifier _receipt, bytes32 _batch) internal view returns (bool) {
        uint256[] memory inputs = new uint256[](1);
        inputs[0] = uint256(_batch);
        return _receipt.verify(inputs, new uint256[](0));
    }

    function test_fullProofQualifiesOnlyTheExpectedBatch() external {
        (IReceiptVerifier receipt, address wrap) = deployPair(recursion);
        require(!accepts(receipt, statement), "batch accepted before proving");
        (bool ok, bytes memory result) = wrap.call(proof);
        require(ok && keccak256(result) == keccak256(abi.encode(statement, recursion)), "unexpected verifier output");
        require(accepts(receipt, statement), "genuine proof not recorded");
        require(!accepts(receipt, statement ^ bytes32(uint256(1))), "different batch accepted");
    }

    function test_genuineProofForAnotherRecursionCannotQualify() external {
        (IReceiptVerifier receipt, address wrap) = deployPair(recursion ^ bytes32(uint256(1)));
        (bool ok, ) = wrap.call(proof);
        require(!ok && !accepts(receipt, statement), "wrong recursion accepted");
    }

    function test_modifiedWrapCannotQualify() external {
        (IReceiptVerifier receipt, address wrap) = deployPair(recursion);
        proof[proof.length - 1] ^= 0x01;
        (bool ok, ) = wrap.call(proof);
        require(!ok && !accepts(receipt, statement), "modified proof accepted");
    }
}
