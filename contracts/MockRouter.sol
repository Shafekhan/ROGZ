// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20Minimal {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

contract MockRouter {
    event SwapCalled(address indexed token, uint256 amountIn, address to);

    function swapExactTokensForETHSupportingFeeOnTransferTokens(
        uint256 amountIn,
        uint256 /* amountOutMin */,
        address[] calldata /* path */,
        address to,
        uint256 /* deadline */
    ) external {
        IERC20Minimal token = IERC20Minimal(msg.sender);
        bool ok = token.transferFrom(msg.sender, address(this), amountIn);
        require(ok, "token transfer failed");

        uint256 balance = address(this).balance;
        if (balance > 0) {
            (bool sent, ) = payable(to).call{value: balance}("");
            require(sent, "eth send failed");
        }

        emit SwapCalled(msg.sender, amountIn, to);
    }

    receive() external payable {}
}