use std::{fs::File, io::Write, path::PathBuf};

use alloy::primitives::{address, b256};
use anyhow::{Context, ensure};
use structopt::StructOpt;
use zksync_os_genesis_gen::{Genesis, InitialGenesisInput, build_genesis_root_hash};

const PATH_TO_LOCAL_GENESIS: &str = "../../configs/genesis/zksync-os/latest.json";

#[derive(StructOpt, Debug)]
#[structopt(name = "zksync-os-genesis-gen")]
struct Opt {
    /// Output file path
    #[structopt(long, parse(from_os_str))]
    output_file: Option<PathBuf>,

    /// SYSCOIN: Generate the isolated direct NEVM 57 genesis for zkSYS 5757.
    #[structopt(long)]
    syscoin_direct_5757: bool,
}

fn main() -> anyhow::Result<()> {
    let opt = Opt::from_args();
    // SYSCOIN: A release run must never overwrite the upstream default genesis.
    let output = match opt.output_file {
        Some(path) => path,
        None if opt.syscoin_direct_5757 => {
            anyhow::bail!("--syscoin-direct-5757 requires a new --output-file")
        }
        None => PathBuf::from("../../zksync-os-genesis.json"),
    };
    println!("Output file: {}", output.display());
    let mut genesis = update_local_genesis()?;
    if opt.syscoin_direct_5757 {
        apply_syscoin_direct_5757(&mut genesis)?;
        let json = serde_json::to_vec_pretty(&genesis)?;
        File::create_new(output)?.write_all(&json)?;
    } else {
        let json = serde_json::to_vec_pretty(&genesis)?;
        std::fs::write(PATH_TO_LOCAL_GENESIS, &json)?;
        std::fs::write(output, json)?;
    }
    Ok(())
}

fn update_local_genesis() -> anyhow::Result<Genesis> {
    // Load the original genesis file for getting the correct version fields
    let mut genesis: Genesis = serde_json::from_str(
        &std::fs::read_to_string(PATH_TO_LOCAL_GENESIS).expect("Failed to read local genesis file"),
    )?;
    let additional_storage_raw = genesis.initial_genesis.additional_storage_raw.clone();
    genesis.initial_genesis = InitialGenesisInput::local()?;
    genesis.initial_genesis.additional_storage_raw = additional_storage_raw;
    genesis.genesis_root = build_genesis_root_hash(&genesis.initial_genesis)?;
    Ok(genesis)
}

fn apply_syscoin_direct_5757(genesis: &mut Genesis) -> anyhow::Result<()> {
    let version = &genesis.protocol_semantic_version;
    ensure!(
        (version.major, version.minor, version.patch) == (0, 33, 2)
            && genesis.genesis_root
                == b256!("ed1f3e217cc83c6c18670c1dd04e83bfa423f80f7d16e19b3653e30794c470a7")
            && genesis.initial_genesis.initial_contracts.len() == 46
            && genesis
                .other
                .get("execution_version")
                .and_then(|v| v.as_u64())
                == Some(5),
        "expected the direct v33.2 system contracts and genesis"
    );
    // SYSCOIN: Authenticate the 5757 account rules in the bootloader prestate.
    // The registered GenesisUpgrade establishes the settlement chain in SystemContext.
    let bootloader = address!("0000000000000000000000000000000000008001");
    let slot = b256!("0678b576bbd3b9af1682ceb1adf154bbfad21b773c6a087fc156df41ec0645fc");
    let marker = b256!("f720218fa28ba623de48c9dcd9154cc40bbd14e2ece3b88479e0ea898b23f720");
    let storage = genesis
        .initial_genesis
        .additional_storage
        .entry(bootloader)
        .or_default();
    ensure!(
        storage.insert(slot, marker).is_none(),
        "frame profile slot already initialized"
    );
    // SYSCOIN: The inherited FFLONK metadata belongs to a different proof system.
    genesis
        .other
        .as_object_mut()
        .context("invalid genesis metadata")?
        .remove("prover");
    genesis.genesis_root = build_genesis_root_hash(&genesis.initial_genesis)?;
    Ok(())
}
