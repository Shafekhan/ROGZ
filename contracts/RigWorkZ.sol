// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-ERC20Permit.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/Address.sol";

interface IUniswapV2Router {
    function swapExactTokensForETHSupportingFeeOnTransferTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external;
}

error ZeroAddress();
error ExceedsTaxCap(uint256 bps);
error SwapPaused();
error ExcludedAddProhibited();
error TransferAmountExceedsMaxTx(uint256 amount, uint256 maxTx);
error WalletExceedsMax(uint256 balance, uint256 maxWallet);
error InvalidAllocation();

contract RigWorkZ is ERC20, ERC20Permit, AccessControl {
    using Address for address payable;

    // Maximum token supply and tax limits
    uint256 public constant MAX_SUPPLY = 1_000_000_000 * 10 ** 18;
    uint16 public constant TAX_CAP_BPS = 500; // 5% max tax
    uint16 public constant BPS_DENOM = 10000; // Basis points denominator

    // Role for administrative control
    bytes32 public constant TIMELOCK_ROLE = DEFAULT_ADMIN_ROLE;

    // Buy and sell tax rates in basis points
    uint16 public buyTaxBps;
    uint16 public sellTaxBps;

    // Structure for tax distribution wallets
    struct TaxBeneficiary {
        address wallet;
        uint16 percentage; // Percentage out of 100
    }
    
    TaxBeneficiary public investmentWallet;
    TaxBeneficiary public marketingWallet;
    TaxBeneficiary public developmentWallet;
    TaxBeneficiary public treasuryWallet;

    // Token swap settings
    uint256 public swapThreshold;
    IUniswapV2Router public immutable router;
    address[] private pathToWETH;

    // Tracking for trading pairs and excluded accounts
    mapping(address => bool) public pairs;
    mapping(address => bool) public excluded;

    // Transaction and wallet limits
    bool public limitsDisabled;
    uint256 public maxTxAmount;
    uint256 public maxWalletAmount;

    // State variables for swap operations
    bool private swapping;
    bool public swapsPaused;
    uint256 public exclusionFreezeTimestamp;

    // Events for tracking contract changes
    event TaxesUpdated(uint16 buyBps, uint16 sellBps);
    event SwapThresholdUpdated(uint256 threshold);
    event PairSet(address pair, bool isPair);
    event ExcludedSet(address account, bool isExcluded);
    event LimitsUpdated(uint256 maxTx, uint256 maxWallet);
    event LimitsDisabled();
    event TaxDistributed(address indexed wallet, uint256 ethAmount);
    event SwapsPaused(bool paused);
    event SwapFailed(uint256 tokenAmount);
    event TaxBeneficiariesUpdated();

    // Modifier to prevent reentrancy during swaps
    modifier lockTheSwap() {
        swapping = true;
        _;
        swapping = false;
    }

    // Modifier to restrict access to timelock role
    modifier onlyTimelock() {
        require(hasRole(TIMELOCK_ROLE, msg.sender), "Not timelock");
        _;
    }

    constructor(
        address _investmentWallet,
        address _marketingWallet,
        address _developmentWallet,
        address _treasuryWallet,
        address _router,
        address _timelock,
        address[] memory _initialPairs
    ) ERC20("RigWorkZ Token", "ROGZ") ERC20Permit("RigWorkZ Token") {
        // Validate input addresses
        if (
            _investmentWallet == address(0) ||
            _marketingWallet == address(0) ||
            _developmentWallet == address(0) ||
            _treasuryWallet == address(0) ||
            _router == address(0) ||
            _timelock == address(0)
        ) {
            revert ZeroAddress();
        }

        // Set up timelock role
        _setupRole(TIMELOCK_ROLE, _timelock);

        // Initialize tax distribution wallets
        investmentWallet = TaxBeneficiary(_investmentWallet, 50); // 50%
        marketingWallet = TaxBeneficiary(_marketingWallet, 25);   // 25%
        developmentWallet = TaxBeneficiary(_developmentWallet, 15); // 15%
        treasuryWallet = TaxBeneficiary(_treasuryWallet, 10);     // 10%

        router = IUniswapV2Router(_router);

        // Set up token swap path
        pathToWETH = new address[](2);
        pathToWETH[0] = address(this);
        pathToWETH[1] = address(0); // Placeholder for WETH address

        // Set initial tax and swap parameters
        buyTaxBps = 500; // 5% buy tax 
        sellTaxBps = 500; // 5% sell tax
        swapThreshold = (MAX_SUPPLY * 1) / 10000; // 0.01% of total supply
        exclusionFreezeTimestamp = block.timestamp + 90 days;

        // Set transaction and wallet limits
        maxTxAmount = MAX_SUPPLY / 100; // 1% of supply
        maxWalletAmount = (MAX_SUPPLY * 2) / 100; // 2% of supply
        limitsDisabled = false;
        swapsPaused = false;

        // Mint total supply to treasury wallet
        _mint(_treasuryWallet, MAX_SUPPLY);

        // Register initial trading pairs
        for (uint256 i = 0; i < _initialPairs.length; ++i) {
            address p = _initialPairs[i];
            pairs[p] = true;
            emit PairSet(p, true);
        }

        // Exclude operational addresses from taxes and limits
        excluded[address(this)] = true;
        excluded[_treasuryWallet] = true;
        excluded[_investmentWallet] = true;
        excluded[_marketingWallet] = true;
        excluded[_developmentWallet] = true;
        excluded[_timelock] = true;
        excluded[_router] = true;

        // Approve router for token swaps
        _approve(address(this), _router, type(uint256).max);
    }

    // Update tax distribution wallets and percentages
    function updateTaxBeneficiaries(
        address _investment,
        uint16 _investmentPct,
        address _marketing,
        uint16 _marketingPct,
        address _development,
        uint16 _developmentPct,
        address _treasury,
        uint16 _treasuryPct
    ) external onlyTimelock {
        // Validate addresses and percentage sum
        if (
            _investment == address(0) ||
            _marketing == address(0) ||
            _development == address(0) ||
            _treasury == address(0)
        ) revert ZeroAddress();
        
        if (_investmentPct + _marketingPct + _developmentPct + _treasuryPct != 100) {
            revert InvalidAllocation();
        }

        // Update tax beneficiaries
        investmentWallet = TaxBeneficiary(_investment, _investmentPct);
        marketingWallet = TaxBeneficiary(_marketing, _marketingPct);
        developmentWallet = TaxBeneficiary(_development, _developmentPct);
        treasuryWallet = TaxBeneficiary(_treasury, _treasuryPct);

        emit TaxBeneficiariesUpdated();
    }

    // Update buy and sell tax rates
    function setTaxes(uint16 _buyBps, uint16 _sellBps) external onlyTimelock {
        if (_buyBps > TAX_CAP_BPS || _sellBps > TAX_CAP_BPS) revert ExceedsTaxCap(TAX_CAP_BPS);
        buyTaxBps = _buyBps;
        sellTaxBps = _sellBps;
        emit TaxesUpdated(_buyBps, _sellBps);
    }

    // Update token swap threshold
    function setSwapThreshold(uint256 _threshold) external onlyTimelock {
        uint256 min = (MAX_SUPPLY * 1) / 10000; // 0.01%
        uint256 max = (MAX_SUPPLY * 20) / 10000; // 0.2%
        require(_threshold >= min && _threshold <= max, "swapThreshold out of range");
        swapThreshold = _threshold;
        emit SwapThresholdUpdated(_threshold);
    }

    // Set trading pair status
    function setPair(address _pair, bool _isPair) external onlyTimelock {
        pairs[_pair] = _isPair;
        emit PairSet(_pair, _isPair);
    }

    // Set exclusion status for an account
    function setExcluded(address _who, bool _isExcluded) external onlyTimelock {
        if (_isExcluded && block.timestamp > exclusionFreezeTimestamp) revert ExcludedAddProhibited();
        excluded[_who] = _isExcluded;
        emit ExcludedSet(_who, _isExcluded);
    }

    // Disable transaction and wallet limits
    function disableLimits() external onlyTimelock {
        limitsDisabled = true;
        emit LimitsDisabled();
    }

    // Update maximum transaction amount
    function setMaxTx(uint256 _maxTx) external onlyTimelock {
        maxTxAmount = _maxTx;
        emit LimitsUpdated(maxTxAmount, maxWalletAmount);
    }

    // Update maximum wallet amount
    function setMaxWallet(uint256 _maxWallet) external onlyTimelock {
        maxWalletAmount = _maxWallet;
        emit LimitsUpdated(maxTxAmount, maxWalletAmount);
    }

    // Pause or unpause token swaps
    function pauseSwaps(bool _paused) external onlyTimelock {
        swapsPaused = _paused;
        emit SwapsPaused(_paused);
    }

    // Update WETH address for swap path
    function updateWETHPath(address _weth) external onlyTimelock {
        if (_weth == address(0)) revert ZeroAddress();
        pathToWETH[1] = _weth;
    }

    // Handle token transfers with tax and limit logic
    function _transfer(address from, address to, uint256 amount) internal override {
        require(from != address(0) && to != address(0), "zero address");

        // Enforce transaction and wallet limits if not disabled
        if (!limitsDisabled) {
            if (!excluded[from] && !excluded[to]) {
                if (amount > maxTxAmount) revert TransferAmountExceedsMaxTx(amount, maxTxAmount);

                if (!pairs[to]) {
                    uint256 newBalance = balanceOf(to) + amount;
                    if (newBalance > maxWalletAmount) revert WalletExceedsMax(newBalance, maxWalletAmount);
                }
            }
        }

        // Apply taxes for buy or sell transactions
        uint256 feeAmount = 0;
        bool takeFee = true;
        bool isBuy = pairs[from];
        bool isSell = pairs[to];

        if (excluded[from] || excluded[to]) {
            takeFee = false;
        }

        if (takeFee && (isBuy || isSell)) {
            uint16 taxBps = isBuy ? buyTaxBps : sellTaxBps;
            feeAmount = (amount * taxBps) / BPS_DENOM;
            if (feeAmount > 0) {
                super._transfer(from, address(this), feeAmount);
            }
        }

        // Transfer tokens after applying tax
        uint256 sendAmount = amount - feeAmount;
        super._transfer(from, to, sendAmount);

        // Perform token swap and tax distribution on sell
        if (isSell && !swapping && !swapsPaused) {
            uint256 contractTokenBalance = balanceOf(address(this));
            if (contractTokenBalance >= swapThreshold) {
                _swapAndDistribute(swapThreshold);
            }
        }
    }

    // Swap tokens for ETH and distribute taxes
    function _swapAndDistribute(uint256 tokenAmount) internal lockTheSwap {
        try
            router.swapExactTokensForETHSupportingFeeOnTransferTokens(
                tokenAmount,
                0,
                pathToWETH,
                address(this),
                block.timestamp
            )
        {
            uint256 ethBal = address(this).balance;
            if (ethBal > 0) {
                _distributeTaxes(ethBal);
            } else {
                emit SwapFailed(tokenAmount);
            }
        } catch {
            emit SwapFailed(tokenAmount);
        }
    }

    // Distribute ETH to tax beneficiary wallets
    function _distributeTaxes(uint256 totalETH) internal {
        uint256 investmentAmount = (totalETH * investmentWallet.percentage) / 100;
        uint256 marketingAmount = (totalETH * marketingWallet.percentage) / 100;
        uint256 developmentAmount = (totalETH * developmentWallet.percentage) / 100;
        uint256 treasuryAmount = (totalETH * treasuryWallet.percentage) / 100;

        // Send ETH to each beneficiary wallet
        if (investmentAmount > 0) {
            (bool success, ) = payable(investmentWallet.wallet).call{value: investmentAmount}("");
            if (success) emit TaxDistributed(investmentWallet.wallet, investmentAmount);
        }

        if (marketingAmount > 0) {
            (bool success, ) = payable(marketingWallet.wallet).call{value: marketingAmount}("");
            if (success) emit TaxDistributed(marketingWallet.wallet, marketingAmount);
        }

        if (developmentAmount > 0) {
            (bool success, ) = payable(developmentWallet.wallet).call{value: developmentAmount}("");
            if (success) emit TaxDistributed(developmentWallet.wallet, developmentAmount);
        }

        if (treasuryAmount > 0) {
            (bool success, ) = payable(treasuryWallet.wallet).call{value: treasuryAmount}("");
            if (success) emit TaxDistributed(treasuryWallet.wallet, treasuryAmount);
        }
    }

    // Allow contract to receive ETH
    receive() external payable {}

    // Check if an address is excluded from taxes and limits
    function isExcluded(address who) external view returns (bool) {
        return excluded[who];
    }

    // Get tax beneficiary details
    function getTaxBeneficiaries() external view returns (
        address investment, uint16 investmentPct,
        address marketing, uint16 marketingPct,
        address development, uint16 developmentPct,
        address treasury, uint16 treasuryPct
    ) {
        return (
            investmentWallet.wallet, investmentWallet.percentage,
            marketingWallet.wallet, marketingWallet.percentage,
            developmentWallet.wallet, developmentWallet.percentage,
            treasuryWallet.wallet, treasuryWallet.percentage
        );
    }

    // Recover stuck ERC20 tokens (except ROGZ tokens)
    function rescueERC20(address token, address to) external onlyTimelock {
        require(token != address(this), "cannot rescue ROGZ");
        uint256 bal = IERC20(token).balanceOf(address(this));
        require(bal > 0, "no balance");
        IERC20(token).transfer(to, bal);
    }
}