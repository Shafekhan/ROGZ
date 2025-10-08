const { ethers, network } = require("hardhat");

async function main() {
  let investmentWallet,
    marketingWallet,
    developmentWallet,
    treasuryWallet,
    timelock,
    router;
  let initialPairs = [];

  if (network.name === "localhost" || network.name === "hardhat") {
    const accounts = await ethers.getSigners();
    investmentWallet = accounts[1].address;
    marketingWallet = accounts[2].address;
    developmentWallet = accounts[3].address;
    treasuryWallet = accounts[4].address;
    timelock = accounts[5].address;

    // Deploy a mock router for local testing
    const MockRouter = await ethers.getContractFactory("MockRouter");
    const mockRouter = await MockRouter.deploy();
    await mockRouter.waitForDeployment();
    router = mockRouter.target;

    console.log("Local deployment using test accounts.");
  } else {
    // Read production/testnet addresses from env
    investmentWallet = process.env.INVESTMENT_WALLET;
    marketingWallet = process.env.MARKETING_WALLET;
    developmentWallet = process.env.DEVELOPMENT_WALLET;
    treasuryWallet = process.env.TREASURY_WALLET;
    timelock = process.env.TIMELOCK;
    router = process.env.ROUTER;
    initialPairs = process.env.INITIAL_PAIRS
      ? process.env.INITIAL_PAIRS.split(",")
      : [];

    if (
      !investmentWallet ||
      !marketingWallet ||
      !developmentWallet ||
      !treasuryWallet ||
      !timelock ||
      !router
    ) {
      throw new Error(
        "Missing required env vars: INVESTMENT_WALLET, MARKETING_WALLET, DEVELOPMENT_WALLET, TREASURY_WALLET, TIMELOCK, ROUTER"
      );
    }

    console.log(`Deploying to network: ${network.name}`);
  }

  // Deploy token contract
  const RigWorkZ = await ethers.getContractFactory("RigWorkZ");
  const rig = await RigWorkZ.deploy(
    investmentWallet,
    marketingWallet,
    developmentWallet,
    treasuryWallet,
    router,
    timelock,
    initialPairs
  );
  await rig.waitForDeployment();

  // Summary
  const totalSupply = await rig.MAX_SUPPLY();
  const swapThreshold = await rig.swapThreshold();

  console.log("RigWorkZ deployed:", rig.target);
  console.log("Total supply (ROGZ):", ethers.formatEther(totalSupply));
  console.log("Swap threshold (ROGZ):", ethers.formatEther(swapThreshold));
  console.log("Tax beneficiaries:");
  console.log("  Investment:", investmentWallet, "→ 50%");
  console.log("  Marketing: ", marketingWallet, "→ 25%");
  console.log("  Development:", developmentWallet, "→ 15%");
  console.log("  Treasury:", treasuryWallet, "→ 10%");

  // Helpful reminder for verification/liquidity (kept concise)
  console.log(
    "Post-deploy: verify contract on Etherscan and add Uniswap liquidity."
  );
}

main().catch((err) => {
  console.error("Deployment error:", err);
  process.exit(1);
});
