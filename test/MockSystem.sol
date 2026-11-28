// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @notice TEST-ONLY mock of the Reactive system contract (0x8888...).
/// @dev Used solely by test/local-loop.sh. On Anvil the real system contract
/// has no code, and Solidity high-level calls to a code-less address revert —
/// so the mock is deployed normally and its runtime code is placed at
/// 0x8888888888888888888888888888888888888888 via `anvil_setCode`. After that,
/// the reactive contract's subscribe() / requestCallbackV_1_0() calls behave
/// as they do on Lasna (where SYSTEM has code): subscriptions and callback
/// requests are recorded as events the test asserts on.
/// NEVER deploy this to any real network — it is not part of the submission.
contract MockSystem {
    struct CallbackConfiguration_V_1_0 {
        uint256 chainId;
        address recipient;
        uint64 gasLimit;
        bytes payload;
    }

    event Subscribed(
        uint256 chainId,
        address contractAddr,
        uint256 topic0,
        uint256 topic1,
        uint256 topic2,
        uint256 topic3
    );
    event Unsubscribed(
        uint256 chainId,
        address contractAddr,
        uint256 topic0,
        uint256 topic1,
        uint256 topic2,
        uint256 topic3
    );
    event CallbackRequestedV1(uint256 chainId, address recipient, uint64 gasLimit, bytes payload);

    receive() external payable {}

    function subscribe(
        uint256 chainId_,
        address contract_,
        uint256 topic0_,
        uint256 topic1_,
        uint256 topic2_,
        uint256 topic3_
    ) external {
        emit Subscribed(chainId_, contract_, topic0_, topic1_, topic2_, topic3_);
    }

    function unsubscribe(
        uint256 chainId_,
        address contract_,
        uint256 topic0_,
        uint256 topic1_,
        uint256 topic2_,
        uint256 topic3_
    ) external {
        emit Unsubscribed(chainId_, contract_, topic0_, topic1_, topic2_, topic3_);
    }

    function requestCallbackV_1_0(CallbackConfiguration_V_1_0 memory config_) external {
        emit CallbackRequestedV1(config_.chainId, config_.recipient, config_.gasLimit, config_.payload);
    }

    function debt(address) external pure returns (uint256) {
        return 0;
    }

    function reserves(address) external pure returns (uint256) {
        return 0;
    }

    function depositTo(address) external payable {}
}
