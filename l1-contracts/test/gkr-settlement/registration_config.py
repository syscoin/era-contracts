"""Chain and artifact settings for the private Syscoin registration fixture."""

from pathlib import Path

NEVM_CHAIN = 57
EDGE_CHAIN = 5757
DA_SCHEME = 5
TEMPLATE_CHAIN = 10
ANVIL_TIMESTAMP = 1_733_000_000
ANVIL_BLOCK_SECONDS = 5
ANVIL_GAS_LIMIT = 250_000_000

ROOT = Path(__file__).resolve().parents[3]
TEMPLATES = ROOT / "l1-contracts/test/anvil-interop/config"
FOUNDRY_PROFILE = f"syscoin-direct-{EDGE_CHAIN}"
PROFILE = Path("tools/zksync-os-genesis-gen/qualification") / f"{EDGE_CHAIN}-v33.2.json"
GENESIS = Path("configs/genesis/zksync-os") / f"{FOUNDRY_PROFILE}.json"
