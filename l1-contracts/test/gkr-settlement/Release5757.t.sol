// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {ZKsyncOSGkrVerifier} from "contracts/state-transition/verifiers/ZKsyncOSGkrVerifier.sol";

// Only the isolated build has the release metadata. The historical receipt fixtures use other recursion hashes.
contract Release5757Test is Test {
    function testReleaseAdapterIdentity() public {
        string memory pins = vm.envString("ZKSYS_5757_PROFILE");
        bytes32 recursion = vm.parseJsonBytes32(pins, ".recursion_hash");
        ZKsyncOSGkrVerifier adapter = new ZKsyncOSGkrVerifier(recursion);

        assertEq(adapter.RECURSION_HASH(), recursion);
        assertEq(address(adapter).codehash, vm.parseJsonBytes32(pins, ".adapter_runtime_keccak256"));
        assertEq(adapter.verificationKeyHash(), vm.parseJsonBytes32(pins, ".verification_key_hash"));
    }
}
