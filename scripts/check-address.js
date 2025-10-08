const { ethers } = require("hardhat");

async function main() {
  const [signer] = await ethers.getSigners();

  console.log("=== Checking Your Wallet ===\n");
  console.log("Your current address:", signer.address);
  console.log(
    "\nExpected TIMELOCK address:",
    "0xc3479bC62AB1C3391356A866cffCCC9313Adc145"
  );

  if (
    signer.address.toLowerCase() ===
    "0xc3479bC62AB1C3391356A866cffCCC9313Adc145".toLowerCase()
  ) {
    console.log("✅ MATCH! Your private key is correct.");
  } else {
    console.log(
      "❌ MISMATCH! Your private key does NOT match the timelock address."
    );
    console.log(
      "\n⚠️ PROBLEM: You deployed the contract with one address but are trying to"
    );
    console.log("configure it with a different address.");
  }

  // Check balance
  const balance = await ethers.provider.getBalance(signer.address);
  console.log("\nYour balance:", ethers.formatEther(balance), "ETH");

  if (balance === 0n) {
    console.log("⚠️ Warning: Your wallet has no ETH for gas fees!");
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
