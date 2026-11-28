// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @dev Minimal interface of the Reactive system contract (dev.reactive.network,
/// "Reactive Contracts"). Only the methods AutoSaver uses.
interface ISystemContract {
    enum CallbackVersion {
        V_1_0
    }

    struct CallbackConfiguration_V_1_0 {
        uint256 chainId; // destination network
        address recipient; // target contract on the destination chain
        uint64 gasLimit; // execution gas limit
        bytes payload; // ABI-encoded function call
    }

    function subscribe(
        uint256 chainId_,
        address contract_,
        uint256 topic0_,
        uint256 topic1_,
        uint256 topic2_,
        uint256 topic3_
    ) external;

    function unsubscribe(
        uint256 chainId_,
        address contract_,
        uint256 topic0_,
        uint256 topic1_,
        uint256 topic2_,
        uint256 topic3_
    ) external;

    function requestCallbackV_1_0(CallbackConfiguration_V_1_0 memory config_) external;

    function debt(address account_) external view returns (uint256);
}

/// @dev Normalized log record delivered to `react()` (docs, "Reacting To Events").
struct LogRecord {
    uint256 chainId;
    address contractAddress;
    uint256 topic0;
    uint256 topic1;
    uint256 topic2;
    uint256 topic3;
    bytes data;
    uint256 blockNumber;
    uint256 opCode;
    uint256 blockHash;
    uint256 txHash;
    uint256 logIndex;
}

/// @title AutoSaverReactive — reactive contract on Reactive Lasna testnet.
/// @notice Watches for ERC-20 Transfer events that pay the user on Base Sepolia.
/// Every deposit at or above `threshold` triggers a cross-chain callback to the
/// AutoSaverCallback contract on Base Sepolia, which moves `saveBps` of that
/// deposit into the user's SavingsVault. No bot, no keeper: set the rule once,
/// every payday saves itself.
///
/// Pattern follows the official docs exactly:
///  - inherits the documented behaviour via the system contract at
///    0x8888888888888888888888888888888888888888 (no external library import;
///    this repo is dependency-free, the interface above mirrors the docs);
///  - `react()` guarded by `onlySystem` (msg.sender == SYSTEM);
///  - subscription filters Transfer topic0 + topic2 == user address, so only
///    deposits TO the user arrive here;
///  - callback payload's first argument is address(0) as a placeholder — the
///    proxy overwrites it with this contract's address for authentication;
///  - non-matching / below-threshold logs fall through WITHOUT reverting
///    (a revert would still be billed — see docs, "Reacting To Events").
contract AutoSaverReactive {
    /// @notice System contract on Reactive (Lasna + mainnet share this address).
    ISystemContract internal constant SYSTEM =
        ISystemContract(payable(0x8888888888888888888888888888888888888888));
    /// @notice Wildcard topic value from the Reactive docs / reactive-lib-omni.
    uint256 internal constant REACTIVE_IGNORE =
        0xa65f96fc951c35ead38878e0f0b7a3c744a6f5ccc1476b313353ce31712313ad;
    /// @notice keccak256("Transfer(address,address,uint256)").
    uint256 internal constant TRANSFER_TOPIC0 =
        0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef;

    /// @notice Origin chain: Base Sepolia (84532).
    uint256 public constant ORIGIN_CHAIN_ID = 84532;
    /// @notice Destination chain for callbacks: Base Sepolia (84532).
    uint256 public constant DEST_CHAIN_ID = 84532;

    /// @notice Callback gas limit. Docs example uses 1,000,000; the minimum is
    /// 100,000 and the proxy withholds overhead, so 1,000,000 leaves ample room
    /// for the vault transfer (~150k gas of work).
    uint64 public constant CALLBACK_GAS_LIMIT = 1_000_000;

    address public owner;
    /// @notice Token contract watched on Base Sepolia (SAVE).
    address public token;
    /// @notice User whose incoming deposits trigger auto-saves.
    address public user;
    /// @notice Minimum deposit that triggers a save (in token base units).
    uint256 public threshold;
    /// @notice Basis points of each qualifying deposit to save (1000 = 10%).
    uint256 public saveBps;
    /// @notice Callback contract on Base Sepolia (set after it is deployed).
    address public callbackRecipient;

    event DepositSeen(address indexed user, uint256 amount, uint256 originTxHash, uint256 originBlock);
    event CallbackRequested(address indexed user, uint256 amount, uint256 savedBps, address recipient);
    event RuleUpdated(uint256 threshold, uint256 saveBps);
    event RecipientUpdated(address recipient);
    event UserUpdated(address oldUser, address newUser);

    error NotAuthorized(address sender, address expected);
    error NotOwner(address sender);

    modifier onlySystem() {
        if (msg.sender != address(SYSTEM)) revert NotAuthorized(msg.sender, address(SYSTEM));
        _;
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner(msg.sender);
        _;
    }

    /// @param token_ SAVE token address on Base Sepolia.
    /// @param user_ Wallet whose incoming deposits are watched.
    /// @param threshold_ Minimum deposit to trigger a save.
    /// @param saveBps_ Basis points of each deposit to save (0..10000).
    constructor(address token_, address user_, uint256 threshold_, uint256 saveBps_) payable {
        require(saveBps_ <= 10_000, "AutoSaverReactive: bps > 100%");
        owner = msg.sender;
        token = token_;
        user = user_;
        threshold = threshold_;
        saveBps = saveBps_;
        _subscribe(user_);
    }

    /// @notice Accepts REACT funding (pays for reactive transactions).
    receive() external payable {}

    /// @notice Called by the system contract to collect payment for a reaction.
    /// @dev Mirrors the documented `IPayer.pay` behaviour.
    function pay(uint256 amount_) external {
        if (msg.sender != address(SYSTEM)) revert NotAuthorized(msg.sender, address(SYSTEM));
        (bool ok, ) = payable(msg.sender).call{ value: amount_ }("");
        require(ok, "AutoSaverReactive: pay failed");
    }

    /// @notice Settle outstanding debt to the system contract from this balance.
    function coverDebt() external {
        uint256 amount = SYSTEM.debt(address(this));
        if (amount > 0) {
            (bool ok, ) = payable(address(SYSTEM)).call{ value: amount }("");
            require(ok, "AutoSaverReactive: coverDebt failed");
        }
    }

    /// @notice The reactive entry point. Called by SYSTEM for each matching log.
    function react(LogRecord memory log_) external onlySystem {
        // Route on topic0 first; Transfer has 3 topics (LOG3).
        if (log_.topic0 != TRANSFER_TOPIC0 || log_.opCode != 3) return;
        // topic1 = from, topic2 = to. Subscription already filters topic2 == user.
        address to = address(uint160(log_.topic2));
        if (to != user) return;
        uint256 amount = abi.decode(log_.data, (uint256));
        emit DepositSeen(user, amount, log_.txHash, log_.blockNumber);
        // Below-threshold deposits cost nothing extra: fall through quietly.
        if (amount < threshold) return;
        if (callbackRecipient == address(0)) return;
        _requestCallback(amount);
    }

    /// @notice Set the callback contract (deploy order: reactive first, then the
    /// callback with this contract's address, then point this contract at it).
    function setCallbackRecipient(address recipient_) external onlyOwner {
        callbackRecipient = recipient_;
        emit RecipientUpdated(recipient_);
    }

    /// @notice Change the rule (threshold / percentage). Takes effect immediately.
    function setRule(uint256 threshold_, uint256 saveBps_) external onlyOwner {
        require(saveBps_ <= 10_000, "AutoSaverReactive: bps > 100%");
        threshold = threshold_;
        saveBps = saveBps_;
        emit RuleUpdated(threshold_, saveBps_);
    }

    /// @notice Watch a different user: drop the old subscription, add the new one.
    function updateUser(address newUser_) external onlyOwner {
        _unsubscribe(user);
        address oldUser = user;
        user = newUser_;
        _subscribe(newUser_);
        emit UserUpdated(oldUser, newUser_);
    }

    function _subscribe(address user_) internal {
        SYSTEM.subscribe(
            ORIGIN_CHAIN_ID,
            token,
            TRANSFER_TOPIC0,
            REACTIVE_IGNORE,
            uint256(uint160(user_)),
            REACTIVE_IGNORE
        );
    }

    function _unsubscribe(address user_) internal {
        SYSTEM.unsubscribe(
            ORIGIN_CHAIN_ID,
            token,
            TRANSFER_TOPIC0,
            REACTIVE_IGNORE,
            uint256(uint160(user_)),
            REACTIVE_IGNORE
        );
    }

    function _requestCallback(uint256 depositAmount_) internal {
        // First payload argument is address(0): the proxy overwrites it with
        // this contract's address so the callback contract can authenticate us.
        bytes memory payload = abi.encodeWithSignature(
            "save(address,address,uint256,uint256)",
            address(0),
            user,
            depositAmount_,
            saveBps
        );
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: DEST_CHAIN_ID,
                recipient: callbackRecipient,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );
        emit CallbackRequested(user, depositAmount_, saveBps, callbackRecipient);
    }
}
