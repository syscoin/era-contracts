'use strict';

// SYSCOIN: Check the emitted upgrade against the deployed system layout independently of the receipt.
module.exports = {
    protocolVersion: 33 * 2 ** 32 + 2,
    upgradeTxType: 126,
    genesisUpgrader: 0x10001,
    nativeTokenVault: 0x10004,
    nativeToken: '0x01',
    nativeMetadata: ['Syscoin', 'SYS', 18],
};
