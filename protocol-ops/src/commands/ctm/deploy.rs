use alloy::primitives::{Address, B256};
use anyhow::bail;
use serde::Serialize;

use crate::common::abi::IDeployCTMAbi;
use crate::common::forge::scripts::{
    deploy_ctm::{DeployCTMConfig, DeployCTMOutput},
    deploy_ecosystem::InitialDeploymentConfig,
    DEPLOY_CTM_INVOCATION,
};
use crate::common::{
    forge::ForgeRunner,
    traits::{ReadConfig, SaveConfig},
    wallets::Wallet,
};
use crate::types::{L1Network, VMOption};

/// Input parameters for deploying CTM contracts.
#[derive(Debug, Clone, Serialize)]
pub struct CtmDeployInput {
    pub bridgehub: Address,
    pub owner: Address,
    pub vm_type: VMOption,
    pub reuse_gov_and_admin: bool,
    pub with_testnet_verifier: bool,
    pub zk_token_asset_id: Option<B256>,
    pub create2_factory_salt: Option<B256>,
}

/// Deploy CTM contracts.
pub fn deploy(
    runner: &mut ForgeRunner,
    auth: &Wallet,
    input: &CtmDeployInput,
) -> anyhow::Result<DeployCTMOutput> {
    let chain_id = crate::common::ethereum::query_chain_id_sync(&runner.rpc_url)?;
    let zk_token_asset_id = resolve_token_asset_id(
        chain_id,
        input.with_testnet_verifier,
        input.zk_token_asset_id,
    )?;
    let mut initial_deployment_config = InitialDeploymentConfig::default();

    // CREATE2 factory address isn't configurable: the Solidity script
    // unconditionally uses `Utils.DETERMINISTIC_CREATE2_ADDRESS`
    // (0x4e59b4…c, an EVM-wide constant).
    if let Some(salt) = input.create2_factory_salt {
        initial_deployment_config.create2_factory_salt = salt;
    }

    let deploy_config = DeployCTMConfig::new(
        input.owner,
        &initial_deployment_config,
        input.with_testnet_verifier,
        zk_token_asset_id,
        // The legacy shared-bridge test support this gated was removed.
        false,
        input.vm_type,
    );

    let input_path = runner.input_path(&DEPLOY_CTM_INVOCATION)?;
    deploy_config.save(input_path)?;

    // protocol-ops always states the script's IO paths explicitly (the
    // conventional ones unless a per-run --subdir is set); `runWithBridgehub`
    // with its baked-in paths is for manual forge use.
    let forge = runner
        .script_call(IDeployCTMAbi::runInnerCall {
            inputPath: runner.script_rel_path(DEPLOY_CTM_INVOCATION.input_rel()),
            outputPath: runner.script_rel_path(DEPLOY_CTM_INVOCATION.output_rel()),
            bridgehub: input.bridgehub,
            reuseGovAndAdmin: input.reuse_gov_and_admin,
            skipL1Deployments: false,
        })
        .with_wallet(auth)
        .with_env(
            "CREATE2_FACTORY_SALT",
            format!("{:#x}", initial_deployment_config.create2_factory_salt),
        );

    runner.run(forge)?;

    let output_path = runner.output_path(&DEPLOY_CTM_INVOCATION);
    DeployCTMOutput::read(output_path)
}

fn resolve_token_asset_id(
    chain_id: u64,
    with_testnet_verifier: bool,
    configured: Option<B256>,
) -> anyhow::Result<B256> {
    // A real verifier and an explicit token require no network-specific defaults.
    if let (false, Some(asset_id)) = (with_testnet_verifier, configured) {
        return Ok(asset_id);
    }
    let network = L1Network::from_chain_id(chain_id)?;
    ensure_testnet_verifier_allowed(network, with_testnet_verifier)?;
    configured
        .map(Ok)
        .unwrap_or_else(|| network.zk_token_asset_id())
}

fn ensure_testnet_verifier_allowed(
    l1_network: L1Network,
    with_testnet_verifier: bool,
) -> anyhow::Result<()> {
    if with_testnet_verifier && matches!(l1_network, L1Network::Mainnet) {
        bail!(
            "--with-testnet-verifier cannot be used on mainnet. \
             Testnet verifier constructors intentionally reject mainnet, and \
             spoofing the simulation chain id would generate calldata for the wrong L1."
        );
    }

    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn custom_l1_requires_explicit_asset_and_real_verifier() {
        let asset = B256::from([7; 32]);
        for chain_id in [57, 5700, 31338] {
            assert_eq!(
                resolve_token_asset_id(chain_id, false, Some(asset)).unwrap(),
                asset
            );
            assert!(resolve_token_asset_id(chain_id, false, None).is_err());
            assert!(resolve_token_asset_id(chain_id, true, Some(asset)).is_err());
        }
        assert!(resolve_token_asset_id(1, true, Some(asset)).is_err());
        assert_eq!(
            resolve_token_asset_id(31337, false, None).unwrap(),
            L1Network::Localhost.zk_token_asset_id().unwrap()
        );
    }

    #[test]
    fn rejects_testnet_verifier_on_mainnet() {
        let err = ensure_testnet_verifier_allowed(L1Network::Mainnet, true).unwrap_err();

        assert!(err.to_string().contains("--with-testnet-verifier"));
    }

    #[test]
    fn allows_real_verifier_on_mainnet() {
        ensure_testnet_verifier_allowed(L1Network::Mainnet, false).unwrap();
    }

    #[test]
    fn allows_testnet_verifier_off_mainnet() {
        ensure_testnet_verifier_allowed(L1Network::Sepolia, true).unwrap();
        ensure_testnet_verifier_allowed(L1Network::Holesky, true).unwrap();
        ensure_testnet_verifier_allowed(L1Network::Localhost, true).unwrap();
    }
}
