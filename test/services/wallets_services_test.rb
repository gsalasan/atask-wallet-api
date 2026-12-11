require "test_helper"

class WalletsServicesTest < ActiveSupport::TestCase
  setup do
    @alice = create_user.wallet
    @bob = create_user.wallet
  end

  test "deposit records a Credit and raises the balance" do
    credit = Wallets::DepositFunds.call(
      wallet: @alice,
      amount_cents: 5_000,
      description: "salary"
    )

    assert_instance_of Credit, credit
    assert_nil credit.source_wallet_id
    assert_equal @alice.id, credit.target_wallet_id
    assert_equal "salary", credit.description
    assert_equal 5_000, @alice.balance_cents
  end

  test "withdraw records a Debit and lowers the balance" do
    fund!(@alice, 5_000)

    debit = Wallets::WithdrawFunds.call(wallet: @alice, amount_cents: 1_200)

    assert_instance_of Debit, debit
    assert_nil debit.target_wallet_id
    assert_equal 3_800, @alice.balance_cents
  end

  test "withdraw more than the balance is rejected and records nothing" do
    fund!(@alice, 1_000)

    assert_no_difference -> { Transaction.count } do
      error = assert_raises(ActiveRecord::RecordInvalid) do
        Wallets::WithdrawFunds.call(wallet: @alice, amount_cents: 1_001)
      end

      assert_match(/exceeds available balance/, error.message)
    end

    assert_equal 1_000, @alice.balance_cents
  end

  test "transfer moves money with a single ledger row" do
    fund!(@alice, 10_000)

    assert_difference -> { Transaction.count }, 1 do
      Wallets::TransferFunds.call(
        source: @alice,
        target: @bob,
        amount_cents: 4_000,
        description: "lunch"
      )
    end

    assert_equal 6_000, @alice.balance_cents
    assert_equal 4_000, @bob.balance_cents
    assert_equal 10_000, @alice.balance_cents + @bob.balance_cents, "money is conserved"
  end

  test "transfer without enough money fails atomically" do
    fund!(@alice, 100)

    assert_no_difference -> { Transaction.count } do
      assert_raises(ActiveRecord::RecordInvalid) do
        Wallets::TransferFunds.call(source: @alice, target: @bob, amount_cents: 101)
      end
    end

    assert_equal 100, @alice.balance_cents
    assert_equal 0, @bob.balance_cents
  end

  test "transfer to the same wallet is rejected" do
    fund!(@alice, 100)

    assert_raises(ActiveRecord::RecordInvalid) do
      Wallets::TransferFunds.call(source: @alice, target: @alice, amount_cents: 10)
    end
  end

  test "invalid amounts are rejected by every service" do
    fund!(@alice, 100)

    [ 0, -1, "1.5", nil ].each do |bad|
      assert_raises(ActiveRecord::RecordInvalid) do
        Wallets::DepositFunds.call(wallet: @alice, amount_cents: bad)
      end

      assert_raises(ActiveRecord::RecordInvalid) do
        Wallets::WithdrawFunds.call(wallet: @alice, amount_cents: bad)
      end

      assert_raises(ActiveRecord::RecordInvalid) do
        Wallets::TransferFunds.call(source: @alice, target: @bob, amount_cents: bad)
      end
    end
  end
end
