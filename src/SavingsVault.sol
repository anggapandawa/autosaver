// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

interface ISaveToken {
    function transfer(address to_, uint256 amount_) external returns (bool);
}

/// @title SavingsVault — holds auto-saved tokens per user on Base Sepolia.
/// @notice Only the AutoSaver callback contract (the "router") may credit savings.
/// Each user can withdraw their own savings at any time. No yield, no lockup:
//  this is a piggy bank, not an investment product.
contract SavingsVault {
    ISaveToken public immutable token;
    address public immutable router;

    mapping(address => uint256) public savedBalance;
    uint256 public totalSaved;

    event Saved(address indexed user, uint256 amount, uint256 userTotal);
    event Withdrawn(address indexed user, uint256 amount, uint256 userTotal);

    error OnlyRouter();

    modifier onlyRouter() {
        if (msg.sender != router) revert OnlyRouter();
        _;
    }

    constructor(address token_, address router_) {
        token = ISaveToken(token_);
        router = router_;
    }

    /// @notice Credit `amount_` of tokens (already transferred to this vault by
    /// the router) to `user_`'s savings balance. Called only by the router.
    function credit(address user_, uint256 amount_) external onlyRouter {
        savedBalance[user_] += amount_;
        totalSaved += amount_;
        emit Saved(user_, amount_, savedBalance[user_]);
    }

    /// @notice Withdraw `amount_` of your own savings back to your wallet.
    function withdraw(uint256 amount_) external {
        require(savedBalance[msg.sender] >= amount_, "SavingsVault: insufficient savings");
        savedBalance[msg.sender] -= amount_;
        totalSaved -= amount_;
        require(token.transfer(msg.sender, amount_), "SavingsVault: transfer failed");
        emit Withdrawn(msg.sender, amount_, savedBalance[msg.sender]);
    }
}
