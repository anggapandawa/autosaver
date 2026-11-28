// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @dev Minimal token interface the callback needs (transferFrom + balanceOf).
interface IAutoSaveToken {
    function transferFrom(address from_, address to_, uint256 amount_) external returns (bool);
}

interface IAutoSaveVault {
    function credit(address user_, uint256 amount_) external;
    function savedBalance(address user_) external view returns (uint256);
}

/// @title AutoSaverCallback — destination contract on Base Sepolia.
/// @notice Receives callbacks from the AutoSaver reactive contract on Lasna and
/// moves the configured percentage of a detected deposit into the SavingsVault.
///
/// Authentication (exactly as specified in the Reactive docs, "Callback Contracts"):
///  - `onlyServiceProvider`: msg.sender must be the Base Sepolia callback proxy.
///  - `onlyCallbackSender`: the first payload argument (overwritten by the proxy
///    with the requesting reactive contract's address) must equal the authorized
///    reactive contract deployed on Lasna.
///
/// Payment: callbacks are billed to THIS contract in the destination chain's
/// native token (Base Sepolia ETH) by the callback proxy via `pay(uint256)`.
/// Keep it funded (see `depositTo` on the proxy); a contract in debt receives
/// no callbacks. This contract re-implements the documented `IPayer` behaviour
/// in a minimal, dependency-free form (pay + debt settlement) instead of
/// importing the reactive library, so the repo builds with zero external deps.
contract AutoSaverCallback {
    /// @notice Base Sepolia callback proxy (Reactive docs, "Origins & Destinations").
    address public immutable callbackProxy;
    /// @notice The AutoSaver reactive contract on Lasna allowed to trigger saves.
    address public immutable callbackSender;
    /// @notice The token being auto-saved (SAVE on Base Sepolia).
    IAutoSaveToken public immutable token;
    /// @notice The vault that receives the saved funds.
    IAutoSaveVault public immutable vault;

    event AutoSaved(
        address indexed user,
        uint256 indexed depositAmount,
        uint256 savedAmount,
        uint256 userVaultTotal
    );
    event DebtCovered(uint256 amount);

    error NotAuthorized(address sender, address expected);
    error CallbackNotAuthorized(address sender, address expected);
    error TransferFailed();

    modifier onlyServiceProvider() {
        if (msg.sender != callbackProxy) revert NotAuthorized(msg.sender, callbackProxy);
        _;
    }

    modifier onlyCallbackSender(address sender_) {
        if (sender_ != callbackSender) revert CallbackNotAuthorized(sender_, callbackSender);
        _;
    }

    constructor(address callbackProxy_, address callbackSender_, address token_, address vault_)
        payable
    {
        callbackProxy = callbackProxy_;
        callbackSender = callbackSender_;
        token = IAutoSaveToken(token_);
        vault = IAutoSaveVault(vault_);
    }

    /// @notice Accepts native-token funding (pays for callback execution).
    receive() external payable {}

    /// @notice Called by the callback proxy to collect payment for a callback.
    /// @dev Mirrors the documented `IPayer.pay` behaviour: only the service
    /// provider (the proxy) may call it. Kept minimal: the proxy caps this
    /// call's gas (`_maxChargeGas`), so no extra logic lives here.
    function pay(uint256 amount_) external {
        if (msg.sender != callbackProxy) revert NotAuthorized(msg.sender, callbackProxy);
        (bool ok, ) = payable(msg.sender).call{ value: amount_ }("");
        if (!ok) revert TransferFailed();
    }

    /// @notice Settle any outstanding debt to the proxy from this contract's balance.
    /// @dev Mirrors the documented `_coverDebt()`: read `debt(address)` from the
    /// provider and pay it directly. Prefer funding via the proxy's
    /// `depositTo(address)` (settles debt first, then adds reserves).
    function coverDebt() external {
        (bool ok, bytes memory ret) = callbackProxy.staticcall(
            abi.encodeWithSignature("debt(address)", address(this))
        );
        require(ok, "AutoSaverCallback: debt query failed");
        uint256 amount = abi.decode(ret, (uint256));
        if (amount > 0) {
            (bool paid, ) = payable(callbackProxy).call{ value: amount }("");
            require(paid, "AutoSaverCallback: debt payment failed");
            emit DebtCovered(amount);
        }
    }

    /// @notice Execute one auto-save.
    /// @param reactive_ First payload slot: overwritten by the callback proxy with
    ///        the requesting reactive contract's address. Must be `callbackSender`.
    /// @param user_ The user whose deposit was detected on the origin chain.
    /// @param depositAmount_ The full deposit amount seen in the Transfer event.
    /// @param saveBps_ Basis points of the deposit to save (e.g. 1000 = 10%).
    /// @dev The user must have approved this contract to spend their SAVE once
    /// (the "set it" step). Each callback then moves saveBps of that one deposit.
    function save(address reactive_, address user_, uint256 depositAmount_, uint256 saveBps_)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
    {
        uint256 savedAmount = (depositAmount_ * saveBps_) / 10_000;
        require(savedAmount > 0, "AutoSaverCallback: nothing to save");
        require(
            token.transferFrom(user_, address(vault), savedAmount),
            "AutoSaverCallback: pull failed"
        );
        vault.credit(user_, savedAmount);
        emit AutoSaved(user_, depositAmount_, savedAmount, vault.savedBalance(user_));
    }
}
