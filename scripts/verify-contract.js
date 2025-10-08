const hre = require("hardhat");

async function main() {
  const contractAddress = process.env.CONTRACT_ADDRESS;

  if (!contractAddress) {
    throw new Error("CONTRACT_ADDRESS not set in .env");
  }

  console.log("Verifying contract on Etherscan...");
  console.log("Contract Address:", contractAddress);

  const constructorArguments = [
    "0xd01ab689f6ad0411c1c8bca60cd06315a72bd054", // investmentWallet
    "0xca7b012fb1b4b672fb4095f9ac5adbf4553512b3", // marketingWallet
    "0x085e2e9262d4ca8c090fb47f9e76551b7ddc0163", // developmentWallet
    "0x73dfae94d81787882dd9ef052aa22afaf7f3f8d9", // treasuryWallet
    "0xC532a74256D3Db42D0Bf7a0400fEFDbad7694008", // router
    "0xE8E4004F9A8CFa0B0F9E0883E010c9f948BFD7C9", // timelock
    [], // initialPairs (empty array)
  ];

  try {
    await hre.run("verify:verify", {
      address: contractAddress,
      constructorArguments: constructorArguments,
    });

    console.log("✅ Contract verified successfully!");
    console.log(
      `View on Etherscan: https://sepolia.etherscan.io/address/${contractAddress}#code`
    );
  } catch (error) {
    if (error.message.includes("Already Verified")) {
      console.log("✅ Contract is already verified!");
      console.log(
        `View on Etherscan: https://sepolia.etherscan.io/address/${contractAddress}#code`
      );
    } else {
      console.error("❌ Verification failed:", error.message);
      throw error;
    }
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
