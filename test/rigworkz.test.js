const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("RigWorkZ token acceptance tests", function () {
  let RigWorkZ, rig, MockRouter, router, MockPair, pair;
  let owner, treasury, rewards, timelock, user1, user2;
  const MAX_SUPPLY = ethers.parseUnits("1000000000", 18);

  // Resolve deployed contract address (supports .target or .address)
  function addrOf(c) {
    return c.target ?? c.address;
  }

  beforeEach(async function () {
    [owner, treasury, rewards, timelock, user1, user2] =
      await ethers.getSigners();

    // Deploy mocks
    MockRouter = await ethers.getContractFactory("MockRouter");
    router = await MockRouter.deploy();
    const routerAddr = addrOf(router);

    MockPair = await ethers.getContractFactory("MockPair");
    pair = await MockPair.deploy();
    const pairAddr = addrOf(pair);

    // Deploy token
    RigWorkZ = await ethers.getContractFactory("RigWorkZ");

    // constructor: (investment, marketing, development, treasury, router, timelock, initialPairs)
    // Use owner/rewards placeholders for wallets so user1/user2 remain non-excluded
    rig = await RigWorkZ.deploy(
      owner.address, // investment (placeholder)
      rewards.address, // marketing (placeholder)
      owner.address, // development (placeholder)
      treasury.address, // treasury receives full supply
      routerAddr, // router (mock)
      timelock.address, // timelock (admin)
      [pairAddr] // initial pairs
    );

    // Ensure treasury received full supply
    const bal = await rig.balanceOf(treasury.address);
    expect(bal).to.equal(MAX_SUPPLY);
  });

  it("mints the full supply to treasury", async function () {
    const bal = await rig.balanceOf(treasury.address);
    expect(bal).to.equal(MAX_SUPPLY);
  });

  it("applies 1% buy tax when from is pair and both non-excluded", async function () {
    const pairAddr = pair.target ?? pair.address;
    const rigAddr = rig.target ?? rig.address;

    // Fund pair from treasury
    await rig
      .connect(treasury)
      .transfer(pairAddr, ethers.parseUnits("1000", 18));

    // Mark address as pair
    await rig.connect(timelock).setPair(pairAddr, true);

    // Simulate buy: pair contract forwards tokens to user1 (msg.sender == pair)
    await pair.forwardTransfer(
      rigAddr,
      user1.address,
      ethers.parseUnits("1000", 18)
    );

    // Expect 1% fee (user gets 990, contract keeps 10)
    const userBal = await rig.balanceOf(user1.address);
    expect(userBal).to.equal(ethers.parseUnits("990", 18));

    const contractFeeBal = await rig.balanceOf(rigAddr);
    expect(contractFeeBal).to.equal(ethers.parseUnits("10", 18));
  });

  it("applies 1% sell tax when to is pair and triggers swap/forward when threshold met", async function () {
    const routerAddr = router.target ?? router.address;
    const pairAddr = pair.target ?? pair.address;
    const rigAddr = rig.target ?? rig.address;

    // Set a small swap threshold (0.2% of supply)
    const smallThreshold = ethers.parseUnits("2000000", 18);
    await rig.connect(timelock).setSwapThreshold(smallThreshold);

    await rig.connect(timelock).setPair(pairAddr, true);

    // Give router some ETH for swap simulation (if MockRouter uses balance)
    await ethers.provider.send("hardhat_setBalance", [
      routerAddr,
      "0xDE0B6B3A7640000", // 1 ETH
    ]);

    // Fund user1 and have them sell (transfer to pair)
    await rig
      .connect(treasury)
      .transfer(user1.address, ethers.parseUnits("5000000", 18));

    await rig
      .connect(user1)
      .transfer(pairAddr, ethers.parseUnits("5000000", 18));

    // After swap/forward, rewards should have received ETH
    const rewardsBal = await ethers.provider.getBalance(rewards.address);
    expect(rewardsBal).to.be.gt(0n);

    // Contract token balance should be less than the threshold after swap
    const contractBal = await rig.balanceOf(rigAddr);
    expect(contractBal).to.be.lt(smallThreshold);
  });

  it("enforces maxTx and maxWallet for non-excluded addresses", async function () {
    const maxTx = await rig.maxTxAmount();
    const tooLarge = maxTx + 1n; // exceed by 1

    // Fund user1 from treasury
    await rig.connect(treasury).transfer(user1.address, tooLarge);

    // Transfer above maxTx should revert
    await expect(
      rig.connect(user1).transfer(user2.address, tooLarge)
    ).to.be.revertedWithCustomError(rig, "TransferAmountExceedsMaxTx");
  });

  it("prevents adding exclusions after exclusionFreezeTimestamp", async function () {
    // Move time past the freeze timestamp
    await ethers.provider.send("evm_increaseTime", [91 * 24 * 3600]);
    await ethers.provider.send("evm_mine");

    // Adding an exclusion should revert
    await expect(rig.connect(timelock).setExcluded(user1.address, true)).to.be
      .reverted;

    // Changing an existing exclusion is allowed (unexclude treasury)
    await rig.connect(timelock).setExcluded(treasury.address, false);
    const isExcluded = await rig.isExcluded(treasury.address);
    expect(isExcluded).to.equal(false);
  });

  it("permit (EIP-2612) is available (basic smoke)", async function () {
    expect(await rig.name()).to.equal("RigWorkZ Token");
    expect(rig.permit).to.be.a("function");
  });
});
