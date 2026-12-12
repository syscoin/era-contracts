// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {AdminTest} from "./_Admin_Shared.t.sol";
import {InvalidL2DACommitmentScheme, Unauthorized} from "contracts/common/L1ContractErrors.sol";
import {L1DAValidatorAddressIsZero, NotL1, NotZKsyncOS} from "contracts/state-transition/L1StateTransitionErrors.sol";
import {L2DACommitmentScheme, PubdataContent} from "contracts/common/Config.sol";
import {IAdmin} from "contracts/state-transition/chain-interfaces/IAdmin.sol";

contract SetDAValidatorPair is AdminTest {
    function test_syscoinPoDARequiresZKsyncOSOnL1() public {
        address admin = utilsFacet.util_getAdmin();
        vm.prank(admin);
        vm.expectRevert(NotZKsyncOS.selector);
        adminFacet.setDAValidatorPair(address(1), L2DACommitmentScheme.SYSCOIN_PODA);

        utilsFacet.util_setZksyncOS(true);
        uint256 otherChain = block.chainid + 1;
        vm.chainId(otherChain);
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(NotL1.selector, otherChain));
        adminFacet.setDAValidatorPair(address(1), L2DACommitmentScheme.SYSCOIN_PODA);
    }

    function test_syscoinPoDARequiresFullPubdataInEitherConfigurationOrder() public {
        utilsFacet.util_setZksyncOS(true);
        address admin = utilsFacet.util_getAdmin();
        L2DACommitmentScheme scheme = L2DACommitmentScheme.SYSCOIN_PODA;
        bytes memory invalidScheme = abi.encodeWithSelector(InvalidL2DACommitmentScheme.selector, scheme);
        vm.startPrank(admin);
        vm.expectEmit(address(adminFacet));
        emit IAdmin.NewPubdataContent(PubdataContent.FULL_PUBDATA, PubdataContent.LOGS_ONLY);
        adminFacet.setPubdataContent(PubdataContent.LOGS_ONLY);
        vm.expectRevert(invalidScheme);
        adminFacet.setDAValidatorPair(address(1), scheme);
        vm.expectEmit(address(adminFacet));
        emit IAdmin.NewPubdataContent(PubdataContent.LOGS_ONLY, PubdataContent.FULL_PUBDATA);
        adminFacet.setPubdataContent(PubdataContent.FULL_PUBDATA);
        vm.expectEmit(address(adminFacet));
        emit IAdmin.NewL1DAValidator(address(0), address(1));
        vm.expectEmit(address(adminFacet));
        emit IAdmin.NewL2DACommitmentScheme(L2DACommitmentScheme.NONE, scheme);
        adminFacet.setDAValidatorPair(address(1), scheme);
        vm.expectRevert(invalidScheme);
        adminFacet.setPubdataContent(PubdataContent.LOGS_ONLY);
        vm.stopPrank();
        assert(utilsFacet.util_getL2DACommimentScheme() == scheme);
    }

    function test_revertWhen_calledByNonAdmin() public {
        address nonAdmin = makeAddr("nonAdmin");

        vm.startPrank(nonAdmin);

        vm.expectRevert(abi.encodeWithSelector(Unauthorized.selector, nonAdmin));
        adminFacet.setDAValidatorPair(address(1), L2DACommitmentScheme.EMPTY_NO_DA);

        vm.stopPrank();
    }

    function test_SuccessfulSet() public {
        address admin = utilsFacet.util_getAdmin();

        vm.expectEmit(true, true, true, true, address(adminFacet));
        emit IAdmin.NewL1DAValidator(address(0), address(1));
        vm.expectEmit(true, true, true, true, address(adminFacet));
        emit IAdmin.NewL2DACommitmentScheme(L2DACommitmentScheme.NONE, L2DACommitmentScheme.EMPTY_NO_DA);

        vm.startPrank(admin);
        adminFacet.setDAValidatorPair(address(1), L2DACommitmentScheme.EMPTY_NO_DA);

        assert(utilsFacet.util_getL2DACommimentScheme() == L2DACommitmentScheme.EMPTY_NO_DA);
    }

    function test_revertWhen_validatorAddressIsZero() public {
        address admin = utilsFacet.util_getAdmin();

        vm.startPrank(admin);
        vm.expectRevert(L1DAValidatorAddressIsZero.selector);
        adminFacet.setDAValidatorPair(address(0), L2DACommitmentScheme.EMPTY_NO_DA);

        vm.stopPrank();
    }

    function test_revertWhen_l2CommitmentSchemeIsNone() public {
        address admin = utilsFacet.util_getAdmin();

        vm.startPrank(admin);
        vm.expectRevert(abi.encodeWithSelector(InvalidL2DACommitmentScheme.selector, L2DACommitmentScheme.NONE));
        adminFacet.setDAValidatorPair(address(1), L2DACommitmentScheme.NONE);

        vm.stopPrank();
    }

    function test_revertWhen_blobsZKsyncOSOnEraChain() public {
        address admin = utilsFacet.util_getAdmin();

        // BLOBS_ZKSYNC_OS is ZKsync-OS-only and must be rejected on an Era VM chain.
        vm.startPrank(admin);
        vm.expectRevert(NotZKsyncOS.selector);
        adminFacet.setDAValidatorPair(address(1), L2DACommitmentScheme.BLOBS_ZKSYNC_OS);

        vm.stopPrank();
    }

    function test_SuccessfulSet_zksyncOSOnlySchemeAllowedOnZKsyncOS() public {
        address admin = utilsFacet.util_getAdmin();
        // Mark the chain as ZKsync OS so a ZKsync-OS-only scheme is accepted.
        utilsFacet.util_setZksyncOS(true);

        vm.startPrank(admin);
        adminFacet.setDAValidatorPair(address(1), L2DACommitmentScheme.BLOBS_ZKSYNC_OS);
        vm.stopPrank();

        assert(utilsFacet.util_getL2DACommimentScheme() == L2DACommitmentScheme.BLOBS_ZKSYNC_OS);
    }
}
