const { ethers } = require("hardhat");

async function main() {
  const contractAddress = process.env.CONTRACT_ADDRESS;
  const wethAddress =
    process.env.WETH_SEPOLIA || "0x7b79995e5f793A07Bc00c21412e50Ecae098E7f9";

  if (!contractAddress) {
    throw new Error("CONTRACT_ADDRESS not set in .env");
  }

  const [signer] = await ethers.getSigners();
  const RigWorkZ = await ethers.getContractFactory("RigWorkZ");
  const rig = RigWorkZ.attach(contractAddress);

  const tx = await rig.updateWETHPath(wethAddress);
  console.log("Transaction sent:", tx.hash);
  await tx.wait();
  console.log("WETH path updated:", wethAddress);
}

main().catch((err) => {
  console.error("Error:", err.message || err);
  if (err.message && err.message.includes("Not timelock")) {
    console.error(
      "Hint: the signer must be the TIMELOCK address (check PRIVATE_KEY)."
    );
  }
  process.exit(1);
});
