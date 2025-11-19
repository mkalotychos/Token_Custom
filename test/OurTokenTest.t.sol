// SPDX-License-Identifier: MIT

pragma solidity ^0.8.19;

import {DeployOurToken} from "../script/DeployOurToken.s.sol";
import {OurToken} from "../src/OurToken.sol";
import {Test, console} from "forge-std/Test.sol";
import {StdCheats} from "forge-std/StdCheats.sol";

interface MintableToken {
    function mint(address, uint256) external;
}

contract OurTokenTest is StdCheats, Test {
    OurToken public ourToken;
    DeployOurToken public deployer;

    address bob;
    address alice;

    uint256 public constant STARTING_BALANCE = 100 ether;

    /**
     * @notice Sets up the test environment before each test
     * @dev Deploys the token contract and initializes test users with balances
     */
    function setUp() public {
        deployer = new DeployOurToken();
        ourToken = deployer.run();

        bob = makeAddr("bob");
        alice = makeAddr("alice");

        // Transfer tokens from deployer (this contract) to bob for testing
        vm.prank(msg.sender);
        ourToken.transfer(bob, STARTING_BALANCE);
    }

    /*//////////////////////////////////////////////////////////////
                            DEPLOYMENT TESTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Verifies that the token was deployed with the correct initial supply
     * @dev Checks that totalSupply matches the INITIAL_SUPPLY constant from deployer
     */
    function testInitialSupply() public {
        assertEq(ourToken.totalSupply(), deployer.INITIAL_SUPPLY());
    }

    /**
     * @notice Ensures that users cannot mint new tokens after deployment
     * @dev Attempts to call a non-existent mint function and expects it to revert
     */
    function testUsersCantMint() public {
        vm.expectRevert();
        MintableToken(address(ourToken)).mint(address(this), 1);
    }

    /**
     * @notice Validates the token's metadata (name, symbol, decimals)
     * @dev Ensures the ERC20 token has correct human-readable information
     */
    function testTokenMetadata() public {
        assertEq(ourToken.name(), "OurToken");
        assertEq(ourToken.symbol(), "OT");
        assertEq(ourToken.decimals(), 18);
    }

    /*//////////////////////////////////////////////////////////////
                            BALANCE TESTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Checks that initial balances are correctly set after deployment
     * @dev Bob should have STARTING_BALANCE, alice should have 0, deployer has the rest
     */
    function testInitialBalances() public {
        assertEq(ourToken.balanceOf(bob), STARTING_BALANCE);
        assertEq(ourToken.balanceOf(alice), 0);
        assertEq(
            ourToken.balanceOf(msg.sender),
            deployer.INITIAL_SUPPLY() - STARTING_BALANCE
        );
    }

    /**
     * @notice Verifies that balances update correctly after a single transfer
     * @dev Tests sender balance decreases and receiver balance increases by transfer amount
     */
    function testBalanceAfterSingleTransfer() public {
        uint256 transferAmount = 25 ether;
        uint256 bobInitialBalance = ourToken.balanceOf(bob);
        uint256 aliceInitialBalance = ourToken.balanceOf(alice);

        vm.prank(bob);
        ourToken.transfer(alice, transferAmount);

        assertEq(ourToken.balanceOf(bob), bobInitialBalance - transferAmount);
        assertEq(
            ourToken.balanceOf(alice),
            aliceInitialBalance + transferAmount
        );
    }

    /**
     * @notice Tests balance tracking through multiple sequential transfers
     * @dev Performs 3 transfers and verifies balances after each transaction
     */
    function testBalanceAfterMultipleTransfers() public {
        uint256 firstTransfer = 20 ether;
        uint256 secondTransfer = 15 ether;
        uint256 thirdTransfer = 10 ether;

        // Bob transfers to Alice
        vm.prank(bob);
        ourToken.transfer(alice, firstTransfer);

        assertEq(ourToken.balanceOf(bob), STARTING_BALANCE - firstTransfer);
        assertEq(ourToken.balanceOf(alice), firstTransfer);

        // Bob transfers to Alice again
        vm.prank(bob);
        ourToken.transfer(alice, secondTransfer);

        assertEq(
            ourToken.balanceOf(bob),
            STARTING_BALANCE - firstTransfer - secondTransfer
        );
        assertEq(ourToken.balanceOf(alice), firstTransfer + secondTransfer);

        // Alice transfers back to Bob
        vm.prank(alice);
        ourToken.transfer(bob, thirdTransfer);

        assertEq(
            ourToken.balanceOf(bob),
            STARTING_BALANCE - firstTransfer - secondTransfer + thirdTransfer
        );
        assertEq(
            ourToken.balanceOf(alice),
            firstTransfer + secondTransfer - thirdTransfer
        );
    }

    /**
     * @notice Verifies balance updates when using transferFrom with approval
     * @dev Bob approves Alice, then Alice uses transferFrom to move tokens to herself
     */
    function testBalanceAfterTransferFrom() public {
        uint256 approvalAmount = 50 ether;
        uint256 transferAmount = 30 ether;

        // Bob approves Alice
        vm.prank(bob);
        ourToken.approve(alice, approvalAmount);

        uint256 bobInitialBalance = ourToken.balanceOf(bob);
        uint256 aliceInitialBalance = ourToken.balanceOf(alice);

        // Alice transfers from Bob to herself
        vm.prank(alice);
        ourToken.transferFrom(bob, alice, transferAmount);

        assertEq(ourToken.balanceOf(bob), bobInitialBalance - transferAmount);
        assertEq(
            ourToken.balanceOf(alice),
            aliceInitialBalance + transferAmount
        );
    }

    /**
     * @notice Tests transferFrom when moving tokens to a third party
     * @dev Alice moves Bob's tokens to Charlie after receiving approval
     */
    function testBalanceAfterTransferFromToThirdParty() public {
        address charlie = makeAddr("charlie");
        uint256 approvalAmount = 50 ether;
        uint256 transferAmount = 30 ether;

        // Bob approves Alice
        vm.prank(bob);
        ourToken.approve(alice, approvalAmount);

        uint256 bobInitialBalance = ourToken.balanceOf(bob);
        uint256 charlieInitialBalance = ourToken.balanceOf(charlie);

        // Alice transfers from Bob to Charlie
        vm.prank(alice);
        ourToken.transferFrom(bob, charlie, transferAmount);

        assertEq(ourToken.balanceOf(bob), bobInitialBalance - transferAmount);
        assertEq(ourToken.balanceOf(alice), 0); // Alice balance unchanged
        assertEq(
            ourToken.balanceOf(charlie),
            charlieInitialBalance + transferAmount
        );
    }

    /**
     * @notice Ensures balances remain unchanged when a transfer fails
     * @dev Attempts to transfer more than available balance and checks no state change occurs
     */
    function testBalanceRemainsUnchangedOnFailedTransfer() public {
        uint256 tooMuch = STARTING_BALANCE + 1;
        uint256 bobInitialBalance = ourToken.balanceOf(bob);
        uint256 aliceInitialBalance = ourToken.balanceOf(alice);

        vm.prank(bob);
        vm.expectRevert();
        ourToken.transfer(alice, tooMuch);

        // Balances should remain unchanged
        assertEq(ourToken.balanceOf(bob), bobInitialBalance);
        assertEq(ourToken.balanceOf(alice), aliceInitialBalance);
    }

    /**
     * @notice Verifies that the zero address has a balance of 0
     * @dev Edge case test for querying balance of address(0)
     */
    function testBalanceOfZeroAddress() public {
        assertEq(ourToken.balanceOf(address(0)), 0);
    }

    /**
     * @notice Tests that accounts with no tokens report 0 balance
     * @dev Creates a new address and checks it starts with zero balance
     */
    function testBalanceOfNonExistentAccount() public {
        address randomAccount = makeAddr("random");
        assertEq(ourToken.balanceOf(randomAccount), 0);
    }

    /**
     * @notice Validates balance consistency across multiple users
     * @dev Distributes tokens to 3 users and verifies all balances sum to total supply
     */
    function testBalanceConsistencyAcrossMultipleUsers() public {
        address charlie = makeAddr("charlie");
        address david = makeAddr("david");

        // Bob transfers to multiple users
        vm.startPrank(bob);
        ourToken.transfer(alice, 20 ether);
        ourToken.transfer(charlie, 15 ether);
        ourToken.transfer(david, 10 ether);
        vm.stopPrank();

        assertEq(ourToken.balanceOf(bob), STARTING_BALANCE - 45 ether);
        assertEq(ourToken.balanceOf(alice), 20 ether);
        assertEq(ourToken.balanceOf(charlie), 15 ether);
        assertEq(ourToken.balanceOf(david), 10 ether);

        // Verify total still matches
        uint256 totalBalances = ourToken.balanceOf(msg.sender) +
            ourToken.balanceOf(bob) +
            ourToken.balanceOf(alice) +
            ourToken.balanceOf(charlie) +
            ourToken.balanceOf(david);

        assertEq(totalBalances, ourToken.totalSupply());
    }

    /**
     * @notice Tests balance accuracy through circular transfers between three users
     * @dev Performs Bob->Alice->Charlie->Bob and verifies final balances are correct
     */
    function testBalanceAfterCircularTransfers() public {
        address charlie = makeAddr("charlie");

        // Give Charlie some tokens first
        vm.prank(bob);
        ourToken.transfer(charlie, 30 ether);

        uint256 transferAmount = 10 ether;

        // Circular transfer: Bob -> Alice -> Charlie -> Bob
        vm.prank(bob);
        ourToken.transfer(alice, transferAmount);

        vm.prank(alice);
        ourToken.transfer(charlie, transferAmount);

        vm.prank(charlie);
        ourToken.transfer(bob, transferAmount);

        // Bob should have: STARTING_BALANCE - 30 (to charlie) - 10 (to alice) + 10 (from charlie) = STARTING_BALANCE - 30
        assertEq(ourToken.balanceOf(bob), STARTING_BALANCE - 30 ether);
        assertEq(ourToken.balanceOf(alice), 0);
        assertEq(ourToken.balanceOf(charlie), 30 ether);
    }

    /*//////////////////////////////////////////////////////////////
                            TRANSFER TESTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Tests basic transfer functionality
     * @dev Bob transfers tokens to Alice and verifies success and balance updates
     */
    function testTransfer() public {
        uint256 amount = 10 ether;

        vm.prank(bob);
        bool success = ourToken.transfer(alice, amount);

        assertTrue(success);
        assertEq(ourToken.balanceOf(alice), amount);
        assertEq(ourToken.balanceOf(bob), STARTING_BALANCE - amount);
    }

    /**
     * @notice Tests transferFrom after approval is granted
     * @dev Bob approves Alice, then Alice transfers tokens from Bob to herself
     */
    function testTransferFrom() public {
        uint256 amount = 10 ether;

        // Bob approves alice to spend tokens
        vm.prank(bob);
        ourToken.approve(alice, amount);

        // Alice transfers from Bob to herself
        vm.prank(alice);
        bool success = ourToken.transferFrom(bob, alice, amount);

        assertTrue(success);
        assertEq(ourToken.balanceOf(alice), amount);
        assertEq(ourToken.balanceOf(bob), STARTING_BALANCE - amount);
    }

    /**
     * @notice Verifies that transfer fails when sender has insufficient balance
     * @dev Attempts to transfer more tokens than Bob owns and expects revert
     */
    function testTransferFailsInsufficientBalance() public {
        uint256 tooMuch = STARTING_BALANCE + 1;

        vm.prank(bob);
        vm.expectRevert();
        ourToken.transfer(alice, tooMuch);
    }

    /**
     * @notice Ensures transfer to zero address reverts
     * @dev Critical security check - tokens should not be burnable via zero address
     */
    function testTransferToZeroAddress() public {
        vm.prank(bob);
        vm.expectRevert();
        ourToken.transfer(address(0), 1 ether);
    }

    /**
     * @notice Tests that transferring zero tokens succeeds without state changes
     * @dev Edge case - zero value transfers should be allowed per ERC20 standard
     */
    function testTransferZeroAmount() public {
        vm.prank(bob);
        bool success = ourToken.transfer(alice, 0);

        assertTrue(success);
        assertEq(ourToken.balanceOf(bob), STARTING_BALANCE);
        assertEq(ourToken.balanceOf(alice), 0);
    }

    /*//////////////////////////////////////////////////////////////
                            ALLOWANCE TESTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Tests basic approve functionality
     * @dev Bob approves Alice to spend tokens and verifies allowance is set correctly
     */
    function testApprove() public {
        uint256 amount = 50 ether;

        vm.prank(bob);
        bool success = ourToken.approve(alice, amount);

        assertTrue(success);
        assertEq(ourToken.allowance(bob, alice), amount);
    }

    /**
     * @notice Tests the complete allowance workflow: approve then transferFrom
     * @dev Verifies that approved spender can transfer tokens and balances update correctly
     */
    function testAllowancesWorks() public {
        uint256 initialAllowance = 1000;
        vm.prank(bob);
        ourToken.approve(alice, initialAllowance);

        uint256 transferAmount = 500;

        vm.prank(alice);
        ourToken.transferFrom(bob, alice, transferAmount);

        assertEq(ourToken.balanceOf(alice), transferAmount);
        assertEq(ourToken.balanceOf(bob), STARTING_BALANCE - transferAmount);
    }

    /**
     * @notice Verifies that subsequent approvals overwrite previous allowances
     * @dev Tests that approve can be used to update an existing allowance
     */
    function testApproveUpdatesAllowance() public {
        vm.startPrank(bob);

        ourToken.approve(alice, 100 ether);
        assertEq(ourToken.allowance(bob, alice), 100 ether);

        // Update allowance
        ourToken.approve(alice, 50 ether);
        assertEq(ourToken.allowance(bob, alice), 50 ether);

        vm.stopPrank();
    }

    /**
     * @notice Ensures transferFrom fails when trying to spend more than allowed
     * @dev Alice tries to transfer 51 ether but only has 50 ether allowance
     */
    function testTransferFromFailsInsufficientAllowance() public {
        uint256 allowance = 50 ether;
        uint256 transferAmount = 51 ether;

        vm.prank(bob);
        ourToken.approve(alice, allowance);

        vm.prank(alice);
        vm.expectRevert();
        ourToken.transferFrom(bob, alice, transferAmount);
    }

    /**
     * @notice Verifies transferFrom fails when owner has insufficient balance
     * @dev Even with sufficient allowance, transfer should fail if owner doesn't have tokens
     */
    function testTransferFromFailsInsufficientBalance() public {
        uint256 allowance = STARTING_BALANCE + 1;

        vm.prank(bob);
        ourToken.approve(alice, allowance);

        vm.prank(alice);
        vm.expectRevert();
        ourToken.transferFrom(bob, alice, allowance);
    }

    /**
     * @notice Tests that transferFrom correctly reduces the allowance
     * @dev After a partial spend, remaining allowance should be updated
     */
    function testTransferFromReducesAllowance() public {
        uint256 allowance = 100 ether;
        uint256 transferAmount = 30 ether;

        vm.prank(bob);
        ourToken.approve(alice, allowance);

        vm.prank(alice);
        ourToken.transferFrom(bob, alice, transferAmount);

        assertEq(ourToken.allowance(bob, alice), allowance - transferAmount);
    }

    /**
     * @notice Tests decreasing an allowance by setting a lower approval
     * @dev Verifies that approve can be used to reduce an existing allowance
     */
    function testDecreaseAllowance() public {
        uint256 initialAllowance = 50 ether;
        uint256 decreaseAmount = 25 ether;

        vm.startPrank(bob);
        ourToken.approve(alice, initialAllowance);
        ourToken.approve(alice, decreaseAmount);
        vm.stopPrank();

        assertEq(
            ourToken.allowance(bob, alice),
            initialAllowance - decreaseAmount
        );
    }

    /*//////////////////////////////////////////////////////////////
                            INVARIANT TESTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Verifies that total supply remains constant after transfers
     * @dev Critical invariant - transfers should never change totalSupply (no minting/burning)
     */
    function testTotalSupplyNeverChanges() public {
        uint256 initialSupply = ourToken.totalSupply();

        // Transfer tokens around
        vm.prank(bob);
        ourToken.transfer(alice, 10 ether);

        assertEq(ourToken.totalSupply(), initialSupply);

        // Transfer back
        vm.prank(alice);
        ourToken.transfer(bob, 5 ether);

        assertEq(ourToken.totalSupply(), initialSupply);
    }

    /**
     * @notice Ensures all individual balances sum to total supply
     * @dev Critical invariant check - no tokens should be lost or created
     */
    function testBalancesSumToTotalSupply() public {
        uint256 totalSupply = ourToken.totalSupply();

        // Get deployer balance (msg.sender in setUp)
        uint256 deployerBalance = ourToken.balanceOf(msg.sender);
        uint256 bobBalance = ourToken.balanceOf(bob);
        uint256 aliceBalance = ourToken.balanceOf(alice);

        assertEq(deployerBalance + bobBalance + aliceBalance, totalSupply);

        // Transfer some tokens
        vm.prank(bob);
        ourToken.transfer(alice, 10 ether);

        deployerBalance = ourToken.balanceOf(msg.sender);
        bobBalance = ourToken.balanceOf(bob);
        aliceBalance = ourToken.balanceOf(alice);

        assertEq(deployerBalance + bobBalance + aliceBalance, totalSupply);
    }

    /*//////////////////////////////////////////////////////////////
                            EDGE CASE TESTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Tests transferring tokens to oneself
     * @dev Edge case - self-transfers should succeed and leave balance unchanged
     */
    function testSelfTransfer() public {
        uint256 amount = 10 ether;
        uint256 initialBalance = ourToken.balanceOf(bob);

        vm.prank(bob);
        ourToken.transfer(bob, amount);

        assertEq(ourToken.balanceOf(bob), initialBalance);
    }

    /**
     * @notice Tests that one account can approve multiple spenders
     * @dev Bob approves both Alice and Charlie with different allowances
     */
    function testMultipleApprovals() public {
        address charlie = makeAddr("charlie");

        vm.startPrank(bob);
        ourToken.approve(alice, 50 ether);
        ourToken.approve(charlie, 30 ether);
        vm.stopPrank();

        assertEq(ourToken.allowance(bob, alice), 50 ether);
        assertEq(ourToken.allowance(bob, charlie), 30 ether);
    }

    /**
     * @notice Tests resetting an allowance to zero
     * @dev Important for security - should be able to revoke approvals
     */
    function testApproveZeroAllowance() public {
        vm.startPrank(bob);
        ourToken.approve(alice, 100 ether);
        ourToken.approve(alice, 0);
        vm.stopPrank();

        assertEq(ourToken.allowance(bob, alice), 0);
    }

    /*//////////////////////////////////////////////////////////////
                            FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Fuzz test for transfer with random amounts
     * @dev Tests transfer functionality with any valid amount (0 to STARTING_BALANCE)
     * @param amount Random amount to transfer (will be bounded to valid range)
     */
    function testFuzzTransfer(uint256 amount) public {
        // Bound amount to valid range
        amount = bound(amount, 0, STARTING_BALANCE);

        vm.prank(bob);
        ourToken.transfer(alice, amount);

        assertEq(ourToken.balanceOf(alice), amount);
        assertEq(ourToken.balanceOf(bob), STARTING_BALANCE - amount);
    }

    /**
     * @notice Fuzz test for approve with random amounts
     * @dev Tests that any uint256 value can be approved (including very large numbers)
     * @param amount Random amount to approve
     */
    function testFuzzApprove(uint256 amount) public {
        vm.prank(bob);
        ourToken.approve(alice, amount);

        assertEq(ourToken.allowance(bob, alice), amount);
    }

    /**
     * @notice Fuzz test for transferFrom with random amounts
     * @dev Tests transferFrom with any valid amount after approval
     * @param amount Random amount to transfer (will be bounded to valid range)
     */
    function testFuzzTransferFrom(uint256 amount) public {
        amount = bound(amount, 0, STARTING_BALANCE);

        vm.prank(bob);
        ourToken.approve(alice, amount);

        vm.prank(alice);
        ourToken.transferFrom(bob, alice, amount);

        assertEq(ourToken.balanceOf(alice), amount);
        assertEq(ourToken.balanceOf(bob), STARTING_BALANCE - amount);
    }
}
