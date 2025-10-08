RigWorkZ — setup.md
This is a compact setup and deployment guide for the RigWorkZ project. Focused on environment, .env, and deployment. Keep this file private and do not commit your .env.
Prerequisites

npm or yarn
Sepolia testnet funds in your deployer wallet (use a Sepolia faucet)
Etherscan API key (for contract verification)
Alchemy or Infura RPC endpoint for Sepolia (or any Sepolia RPC)

Install

# from project root

npm install

Environment file
Create your environment file from the example:
cp .env.example .env

Open .env and fill only the values below.

# Sepolia RPC endpoint (Alchemy / Infura / other)

SEPOLIA_RPC=https://sepolia.alchemyapi.io/v2/YOUR_KEY

# Deployer private key. keep this secret.

PRIVATE_KEY=your_private_key_here

# The address corresponding to PRIVATE_KEY. Must match.

TIMELOCK=0xYourDeployerAddress

# Beneficiary wallets (used by contract)

INVESTMENT_WALLET=0xd01ab689f6ad0411c1c8bca60cd06315a72bd054
MARKETING_WALLET=0xca7b012fb1b4b672fb4095f9ac5adbf4553512b3
DEVELOPMENT_WALLET=0x085e2e9262d4ca8c090fb47f9e76551b7ddc0163
TREASURY_WALLET=0x73dfae94d81787882dd9ef052aa22afaf7f3f8d9

# Router and WETH addresses on Sepolia

ROUTER=0xC532a74256D3Db42D0Bf7a0400fEFDbad7694008
WETH_SEPOLIA=0x7b79995e5f793A07Bc00c21412e50Ecae098E7f9

# After successful deploy, paste contract address here

CONTRACT_ADDRESS=

# For Etherscan verification

ETHERSCAN_API_KEY=your_etherscan_api_key

Notes

TIMELOCK must be the address for PRIVATE_KEY. If they do not match, contract calls that require timelock will fail.
Do not add extra variables unless needed by your scripts.

Quick commands
Compile:
npx hardhat compile

Check deployer address:
npx hardhat run scripts/check-address.js --network sepolia

# copy the printed address into TIMELOCK in .env if not already set

Deploy:
npx hardhat run scripts/deploy.js --network sepolia

Update WETH path used by the contract (if script exists):
npx hardhat run scripts/update-weth.js --network sepolia

Setup contract:
npx hardhat run scripts/setup-contract.js --network sepolia

Verify on Etherscan:
npx hardhat run scripts/verify-contract.js --network sepolia

Run tests:
npx hardhat test

Expected deploy flow (short)

Compile.
Deploy with deploy.js. The script prints deployed contract address.
Add the contract address to .env as CONTRACT_ADDRESS.
Run update-weth.js if your contract needs the WETH address set.
Run verify-contract.js to verify on Etherscan. After verification the deployment is complete.

Troubleshooting - common errors
Not timelockCause: TIMELOCK does not match the address for PRIVATE_KEY.Fix: Run npx hardhat run scripts/check-address.js --network sepolia, copy the address to TIMELOCK, then re-run necessary scripts.
Insufficient fundsCause: deployer wallet lacks Sepolia ETH for gas.Fix: top up from a Sepolia faucet.
Contract verification failedCause: Etherscan may need a moment to index. Wait a couple minutes and run the verification script again. Ensure ETHERSCAN_API_KEY is correct.
Project layout (short)
ROGZ/
├─ contracts/
├─ scripts/ # deploy, verify, check-address, update-weth, etc
├─ test/
├─ hardhat.config.js
├─ package.json
├─ .env.example
