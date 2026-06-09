// SPDX-License-Identifier: AGPL-3.0-only
pragma solidity ^0.8.35;

import "forge-std/Test.sol";

import "../src/LemiPayVault.sol";
import "./mocks/MockERC20.sol";

contract LemiPayVaultTest is Test {
    LemiPayVault vault;
    MockERC20 usdc;

    address owner = address(this);

    address user = makeAddr("user");

    address receiver =
        makeAddr("receiver");

    address feeWallet =
        makeAddr("feeWallet");

    bytes32 constant WALLET_ID =
        keccak256("wallet-1");

    bytes32 constant CURRENCY_ID =
        keccak256("USDC");

    function setUp() public {
        usdc = new MockERC20(
            "USD Coin",
            "USDC"
        );

        vault =
            new LemiPayVault(
                feeWallet
            );

        vault.addSupportedToken(
            address(usdc),
            CURRENCY_ID
        );

        usdc.mint(
            user,
            10_000e18
        );

        vm.prank(user);

        usdc.approve(
            address(vault),
            type(uint256).max
        );
    }

    // =====================================
    // Constructor
    // =====================================

    function testConstructor()
        public
    {
        assertEq(
            vault.feeWallet(),
            feeWallet
        );

        assertEq(
            vault.feeBps(),
            10
        );
    }

    // =====================================
    // Token Management
    // =====================================

    function testAddToken()
        public
    {
        (
            bytes32 currencyId,
            bool enabled
        ) = vault.supportedTokens(
            address(usdc)
        );

        assertEq(
            currencyId,
            CURRENCY_ID
        );

        assertTrue(enabled);
    }

    function testDisableToken()
        public
    {
        vault.disableToken(
            address(usdc)
        );

        (
            ,
            bool enabled
        ) = vault.supportedTokens(
            address(usdc)
        );

        assertFalse(enabled);
    }

    // =====================================
    // Fund
    // =====================================

    function testFund()
        public
    {
        uint256 amount =
            1000e18;

        vm.prank(user);

        vault.fund(
            WALLET_ID,
            address(usdc),
            amount
        );

        uint256 expectedFee =
            amount * 10 / 10000;

        uint256 expectedNet =
            amount -
            expectedFee;

        assertEq(
            usdc.balanceOf(
                feeWallet
            ),
            expectedFee
        );

        assertEq(
            usdc.balanceOf(
                address(vault)
            ),
            expectedNet
        );
    }

    function testFundUnsupportedToken()
        public
    {
        MockERC20 other =
            new MockERC20(
                "Other",
                "OTH"
            );

        other.mint(
            user,
            1000e18
        );

        vm.startPrank(user);

        other.approve(
            address(vault),
            type(uint256).max
        );

        vm.expectRevert(
            "Unsupported token"
        );

        vault.fund(
            WALLET_ID,
            address(other),
            100e18
        );

        vm.stopPrank();
    }

    function testFundZeroAmount()
        public
    {
        vm.prank(user);

        vm.expectRevert(
            "Invalid amount"
        );

        vault.fund(
            WALLET_ID,
            address(usdc),
            0
        );
    }

    // =====================================
    // Withdraw
    // =====================================

    function testWithdraw()
        public
    {
        uint256 depositAmount =
            1000e18;

        vm.prank(user);

        vault.fund(
            WALLET_ID,
            address(usdc),
            depositAmount
        );

        uint256 withdrawAmount =
            500e18;

        vault.withdraw(
            receiver,
            WALLET_ID,
            address(usdc),
            withdrawAmount
        );

        uint256 fee =
            withdrawAmount *
            10 /
            10000;

        uint256 net =
            withdrawAmount -
            fee;

        assertEq(
            usdc.balanceOf(
                receiver
            ),
            net
        );
    }

    function testWithdrawOnlyOwner()
        public
    {
        vm.prank(user);

        vm.expectRevert();

        vault.withdraw(
            receiver,
            WALLET_ID,
            address(usdc),
            100e18
        );
    }

    // =====================================
    // Fee
    // =====================================

    function testSetFeeBps()
        public
    {
        vault.setFeeBps(
            25
        );

        assertEq(
            vault.feeBps(),
            25
        );
    }

    function testSetFeeWallet()
        public
    {
        address newWallet =
            makeAddr("newFee");

        vault.setFeeWallet(
            newWallet
        );

        assertEq(
            vault.feeWallet(),
            newWallet
        );
    }

    // =====================================
    // Pause
    // =====================================

    function testPause()
        public
    {
        vault.pause();

        vm.prank(user);

        vm.expectRevert();

        vault.fund(
            WALLET_ID,
            address(usdc),
            100e18
        );
    }

    function testUnpause()
        public
    {
        vault.pause();

        vault.unpause();

        vm.prank(user);

        vault.fund(
            WALLET_ID,
            address(usdc),
            100e18
        );
    }

    // =====================================
    // Rescue
    // =====================================

    function testRescueTokens()
        public
    {
        uint256 amount =
            1000e18;

        usdc.mint(
            address(vault),
            amount
        );

        vault.rescueTokens(
            address(usdc),
            amount,
            receiver
        );

        assertEq(
            usdc.balanceOf(
                receiver
            ),
            amount
        );
    }
}
