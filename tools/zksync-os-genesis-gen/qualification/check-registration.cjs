'use strict';

const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { readFileSync } = require('node:fs');
const { createRequire } = require('node:module');
const { resolve } = require('node:path');
const l1 = resolve(__dirname, '../../../l1-contracts');
const { utils: u } = createRequire(resolve(l1, 'package.json'))('ethers');
const abi = u.defaultAbiCoder;
const pins = require('./5757-v33.2.json');
const config = require('./registration-config.cjs');
const [genesis, receipt, block, diamond, upgrade] = process.argv.slice(2);
assert.equal(process.argv.length, 7, 'Expected GENESIS RECEIPT BLOCK_HASH DIAMOND UPGRADE_TX_HASH');
const raw = readFileSync(genesis);
assert.equal(createHash('sha256').update(raw).digest('hex'), pins.genesis_sha256);
const initial = new Map(JSON.parse(raw).initial_contracts.map(([a, c]) => [a.toLowerCase(), c]));
const artifact = n => require(resolve(l1, 'out', n + '.sol', n + '.json'));
const iface = n => new u.Interface(artifact(n).abi);
const code = n => artifact(n).deployedBytecode.object;
const info = n => {
    const bytes = u.arrayify(code(n));
    return abi.encode(['bytes32', 'uint32', 'bytes32'], [
        createHash('blake2s256').update(bytes).digest(), bytes.length, u.keccak256(bytes)
    ]);
};

const r = JSON.parse(readFileSync(receipt));
assert.equal(Number(r.status), 1);
assert.equal(r.blockHash, block);
const emitter = u.getAddress(diamond);
const l1Upgrade = iface('IL1GenesisUpgrade');
const topic = l1Upgrade.getEventTopic('GenesisUpgrade');
const events = r.logs.filter(log => log.topics[0] === topic && u.getAddress(log.address) === emitter);
assert.equal(events.length, 1);
const [log] = events;
assert.ok(!log.removed && log.blockHash === block && log.transactionHash === r.transactionHash);
const { eventFragment, args } = l1Upgrade.parseLog(log);
const [chain, tx, version, deps] = args;
assert.deepEqual(l1Upgrade.encodeEventLog(eventFragment, args), { topics: log.topics, data: log.data });
assert.equal(chain, emitter);
assert.equal(version.toNumber(), config.protocolVersion);
assert.equal(tx.txType.toNumber(), config.upgradeTxType);
assert.equal(deps.length + tx.factoryDeps.length, 0);
assert.equal(u.keccak256(abi.encode([eventFragment.inputs[1]], [tx])), upgrade);

function decode(contract, method, data) {
    const api = iface(contract);
    const values = api.decodeFunctionData(method, data);
    assert.equal(api.encodeFunctionData(method, values), data);
    return values;
}

const [target, data] = decode('IComplexUpgrader', 'upgrade', tx.data);
assert.equal(Number(target), config.genesisUpgrader);
const [os, edge, , fixed, extra] = decode('IL2GenesisUpgrade', 'genesisUpgrade', data);
assert.ok(os && edge.eq(pins.edge_chain_id));
const names = ['L2Bridgehub', 'L2AssetRouter', 'L2NativeTokenVaultZKOS', 'L2MessageRoot', 'L2ChainAssetHandler',
    'InteropCenter', 'L2InteropHandler', 'L2AssetTracker', 'UpgradeableBeaconDeployer', 'BaseTokenHolder'];
const types = ['uint256', 'uint256', 'address', 'bytes32', 'address', 'uint256', ...names.map(() => 'bytes'),
    'address', 'address', 'address', 'address', 'bytes32'];
const tuple = 'tuple(' + types.join(',') + ')';
const [fields] = abi.decode([tuple], fixed);
assert.equal(abi.encode([tuple], [fields]), fixed);
assert.ok(fields[0].eq(pins.settlement_chain_id));
assert.equal(fields[3], u.keccak256(code('BeaconProxy')));
const proxy = info('SystemContractProxy');
assert.ok([...initial.values()].includes(code('SystemContractProxy')));
for (const [i, name] of names.entries()) {
    const impl = info(name);
    const address = '0x' + u.keccak256(u.hexConcat([u.hexZeroPad('0x', 32), impl])).slice(-40);
    assert.equal(initial.get(address), code(name), name);
    assert.equal(fields[6 + i], abi.encode(['bytes', 'bytes'], [impl, proxy]), name);
}
const token = u.hexZeroPad(config.nativeToken, 20);
const asset = u.keccak256(abi.encode(
    ['uint256', 'uint256', 'address'], [pins.settlement_chain_id, config.nativeTokenVault, token]
));
const zero = u.hexZeroPad('0x', 20);
assert.equal(fields[19], zero, 'test-only forced beacon');
assert.equal(extra, abi.encode(['tuple(address,address,address,(string,string,uint8),(bytes32,uint256,address))'],
    [[zero, zero, token, config.nativeMetadata, [asset, pins.settlement_chain_id, token]]]));
console.log(JSON.stringify(log));
