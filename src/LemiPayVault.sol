// SPDX-License-Identifier: AGPL-3.0-only
pragma solidity ^0.8.35;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract LemiPayVault is Ownable, Pausable {
    using SafeERC20 for IERC20;

    uint256 public constant BPS_DENOMINATOR = 10000;

    struct SupportedToken {
        bytes32 lemipayCurrencyId;
        bool enabled;
    }

    mapping(address => SupportedToken)
        public supportedTokens;

    address public feeWallet;

    // 10 = 0.1%
    uint256 public feeBps;

    event TokenAdded(
        address indexed token,
        bytes32 indexed currencyId
    );

    event TokenDisabled(
        address indexed token
    );

    event FeeWalletUpdated(
        address indexed oldWallet,
        address indexed newWallet
    );

    event FeeUpdated(
        uint256 oldFeeBps,
        uint256 newFeeBps
    );

    event Fund(
        address indexed sender,
        bytes32 indexed walletAddress,
        address indexed token,
        bytes32 currencyId,
        uint256 grossAmount,
        uint256 feeAmount,
        uint256 netAmount
    );

    event Withdraw(
        address indexed receiver,
        bytes32 indexed walletAddress,
        address indexed token,
        bytes32 currencyId,
        uint256 grossAmount,
        uint256 feeAmount,
        uint256 netAmount
    );

    constructor(address _feeWallet) Ownable(msg.sender) {
        feeWallet = _feeWallet;
        feeBps = 10;
    }

    // =====================================================
    // ADMIN
    // =====================================================

    function addSupportedToken(
        address token,
        bytes32 currencyId
    )
        external
        onlyOwner
    {
        require(
            token != address(0),
            "Invalid token"
        );

        supportedTokens[token] =
            SupportedToken({
                lemipayCurrencyId: currencyId,
                enabled: true
            });

        emit TokenAdded(
            token,
            currencyId
        );
    }

    function disableToken(
        address token
    )
        external
        onlyOwner
    {
        require(
            supportedTokens[token].enabled,
            "Token not enabled"
        );

        supportedTokens[token].enabled =
            false;

        emit TokenDisabled(token);
    }

    function setFeeWallet(
        address newWallet
    )
        external
        onlyOwner
    {
        require(
            newWallet != address(0),
            "Invalid wallet"
        );

        address oldWallet =
            feeWallet;

        feeWallet =
            newWallet;

        emit FeeWalletUpdated(
            oldWallet,
            newWallet
        );
    }

    function setFeeBps(
        uint256 newFeeBps
    )
        external
        onlyOwner
    {
        require(
            newFeeBps <= 1000,
            "Fee too high"
        );

        uint256 oldFee =
            feeBps;

        feeBps =
            newFeeBps;

        emit FeeUpdated(
            oldFee,
            newFeeBps
        );
    }

    function pause()
        external
        onlyOwner
    {
        _pause();
    }

    function unpause()
        external
        onlyOwner
    {
        _unpause();
    }

    // =====================================================
    // FUND
    // =====================================================

    function fund(
        bytes32 walletAddress,
        address token,
        uint256 amount
    )
        external
        whenNotPaused
    {
        SupportedToken memory currency =
            supportedTokens[token];

        require(
            currency.enabled,
            "Unsupported token"
        );

        require(
            amount > 0,
            "Invalid amount"
        );

        uint256 fee =
            (amount * feeBps)
                / BPS_DENOMINATOR;

        uint256 netAmount =
            amount - fee;

        IERC20(token)
            .safeTransferFrom(
                msg.sender,
                address(this),
                amount
            );

        if (fee > 0) {
            IERC20(token)
                .safeTransfer(
                    feeWallet,
                    fee
                );
        }

        emit Fund(
            msg.sender,
            walletAddress,
            token,
            currency
                .lemipayCurrencyId,
            amount,
            fee,
            netAmount
        );
    }

    // =====================================================
    // WITHDRAW
    // =====================================================

    function withdraw(
        address receiver,
        bytes32 walletAddress,
        address token,
        uint256 amount
    )
        external
        onlyOwner
        whenNotPaused
    {
        SupportedToken memory currency =
            supportedTokens[token];

        require(
            currency.enabled,
            "Unsupported token"
        );

        require(
            amount > 0,
            "Invalid amount"
        );

        uint256 fee =
            (amount * feeBps)
                / BPS_DENOMINATOR;

        uint256 netAmount =
            amount - fee;

        if (fee > 0) {
            IERC20(token)
                .safeTransfer(
                    feeWallet,
                    fee
                );
        }

        IERC20(token)
            .safeTransfer(
                receiver,
                netAmount
            );

        emit Withdraw(
            receiver,
            walletAddress,
            token,
            currency
                .lemipayCurrencyId,
            amount,
            fee,
            netAmount
        );
    }

    // =====================================================
    // EMERGENCY
    // =====================================================

    function rescueTokens(
        address token,
        uint256 amount,
        address receiver
    )
        external
        onlyOwner
    {
        IERC20(token)
            .safeTransfer(
                receiver,
                amount
            );
    }
}