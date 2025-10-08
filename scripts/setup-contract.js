const { ethers } = require("hardhat");

async function main() {
  const contractAddress = process.env.CONTRACT_ADDRESS;
  const wethAddress = process.env.WETH_SEPOLIA;

  if (!contractAddress) {
    throw new Error("CONTRACT_ADDRESS not set in .env");
  }

  const RigWorkZ = await ethers.getContractFactory("RigWorkZ");
  const rig = RigWorkZ.attach(contractAddress);

  // Optional: update WETH path if provided
  if (wethAddress) {
    const tx = await rig.updateWETHPath(wethAddress);
    await tx.wait();
    console.log("WETH path updated to:", wethAddress);
  } else {
    console.log("WETH_SEPOLIA not set; skipping WETH path update.");
  }

  // Read and display current configuration
  const [
    investment,
    investmentPct,
    marketing,
    marketingPct,
    development,
    developmentPct,
    treasury,
    treasuryPct,
  ] = await rig.getTaxBeneficiaries();

  console.log("Tax distribution:");
  console.log("  Investment:", investment, "→", investmentPct + "%");
  console.log("  Marketing: ", marketing, "→", marketingPct + "%");
  console.log("  Development:", development, "→", developmentPct + "%");
  console.log("  Treasury:", treasury, "→", treasuryPct + "%");

  const swapThreshold = await rig.swapThreshold();
  const totalSupply = await rig.MAX_SUPPLY();
  const thresholdPct = (
    (Number(swapThreshold) * 100) /
    Number(totalSupply)
  ).toFixed(4);

  console.log("Swap settings:");
  console.log("  Threshold (ROGZ):", ethers.formatEther(swapThreshold));
  console.log("  Threshold (% of supply):", thresholdPct + "%");

  const buyTax = await rig.buyTaxBps();
  const sellTax = await rig.sellTaxBps();
  console.log("Tax rates:");
  console.log("  Buy:", Number(buyTax) / 100 + "%");
  console.log("  Sell:", Number(sellTax) / 100 + "%");

  console.log("Setup verification complete.");
}

main().catch((err) => {
  console.error("Setup error:", err);
  process.exit(1);
});
