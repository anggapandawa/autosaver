// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @title SaveToken — mock ERC-20 used to demonstrate AutoSaver on Base Sepolia.
/// @notice Minimal, dependency-free ERC-20. TEST TOKEN ONLY: the deployer (owner)
/// can mint. It stands in for any real token a user gets paid in (salary, payouts).
contract SaveToken {
    string public name = "AutoSaver Test Token";
    string public symbol = "SAVE";
    uint8 public decimals = 18;

    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    address public owner;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    modifier onlyOwner() {
        require(msg.sender == owner, "SaveToken: not owner");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    /// @notice Mint test tokens (owner only). In the demo the owner plays the employer.
    function mint(address to_, uint256 amount_) external onlyOwner {
        totalSupply += amount_;
        balanceOf[to_] += amount_;
        emit Transfer(address(0), to_, amount_);
    }

    function transfer(address to_, uint256 amount_) external returns (bool) {
        _transfer(msg.sender, to_, amount_);
        return true;
    }

    function approve(address spender_, uint256 amount_) external returns (bool) {
        allowance[msg.sender][spender_] = amount_;
        emit Approval(msg.sender, spender_, amount_);
        return true;
    }

    function transferFrom(address from_, address to_, uint256 amount_) external returns (bool) {
        uint256 allowed = allowance[from_][msg.sender];
        require(allowed >= amount_, "SaveToken: allowance too low");
        if (allowed != type(uint256).max) {
            allowance[from_][msg.sender] = allowed - amount_;
        }
        _transfer(from_, to_, amount_);
        return true;
    }

    function _transfer(address from_, address to_, uint256 amount_) internal {
        require(to_ != address(0), "SaveToken: zero address");
        require(balanceOf[from_] >= amount_, "SaveToken: balance too low");
        balanceOf[from_] -= amount_;
        balanceOf[to_] += amount_;
        emit Transfer(from_, to_, amount_);
    }
}
