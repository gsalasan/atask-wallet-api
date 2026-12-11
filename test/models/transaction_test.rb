require "test_helper"

class TransactionTest < ActiveSupport::TestCase
  setup do
    @alice = create_user.wallet
    @bob = create_user.wallet
    fund!(@alice, 10_000)
  end

  # --- Credit ----------------------------------------------------------
  test "credit: target present, source nil" do
    credit = Credit.new(target_wallet: @bob, amount_cents: 500)

    assert credit.valid?
  end

  test "credit with a source wallet is invalid" do
    credit = Credit.new(source_wallet: @alice, target_wallet: @bob, amount_cents: 500)

    assert_not credit.valid?
    assert credit.errors[:source_wallet].any?
  end

  test "credit without a target wallet is invalid" do
    credit = Credit.new(amount_cents: 500)

    assert_not credit.valid?
    assert_includes credit.errors[:target_wallet], "can't be blank"
  end

  # --- Debit -----------------------------------------------------------
  test "debit: source present, target nil" do
    assert Debit.new(source_wallet: @alice, amount_cents: 500).valid?
  end

  test "debit with a target wallet is invalid" do
    debit = Debit.new(source_wallet: @alice, target_wallet: @bob, amount_cents: 500)

    assert_not debit.valid?
    assert debit.errors[:target_wallet].any?
  end

  test "debit without a source wallet is invalid" do
    debit = Debit.new(amount_cents: 500)

    assert_not debit.valid?
    assert_includes debit.errors[:source_wallet], "can't be blank"
  end

  test "debit cannot exceed the available balance" do
    assert Debit.new(source_wallet: @alice, amount_cents: 10_000).valid?

    debit = Debit.new(source_wallet: @alice, amount_cents: 10_001)

    assert_not debit.valid?
    assert_includes debit.errors[:amount_cents], "exceeds available balance (10000)"
  end

  # --- Transfer --------------------------------------------------------
  test "transfer needs both wallets" do
    assert Transfer.new(source_wallet: @alice, target_wallet: @bob, amount_cents: 1).valid?
    assert_not Transfer.new(source_wallet: @alice, amount_cents: 1).valid?
    assert_not Transfer.new(target_wallet: @bob, amount_cents: 1).valid?
  end

  test "transfer to the same wallet is invalid" do
    transfer = Transfer.new(source_wallet: @alice, target_wallet: @alice, amount_cents: 1)

    assert_not transfer.valid?
    assert_includes transfer.errors[:target_wallet], "must be different from the source wallet"
  end

  test "transfer cannot exceed the source balance" do
    assert_not Transfer.new(source_wallet: @alice, target_wallet: @bob, amount_cents: 10_001).valid?
  end

  # --- Amount ----------------------------------------------------------
  test "amount must be a positive integer" do
    [ 0, -5, "abc", "10.5", 10.5, nil ].each do |bad|
      credit = Credit.new(target_wallet: @bob, amount_cents: bad)

      assert_not credit.valid?, "#{bad.inspect} should be rejected"
      assert credit.errors[:amount_cents].any?
    end

    assert Credit.new(target_wallet: @bob, amount_cents: "1500").valid?,
           "numeric strings from JSON/forms are fine"
  end

  test "amount has an upper bound so it can never overflow bigint" do
    assert_not Credit.new(target_wallet: @bob, amount_cents: Transaction::MAX_AMOUNT_CENTS + 1).valid?
    assert_not Credit.new(target_wallet: @bob, amount_cents: 2**70).valid?
  end

  # --- Base class ------------------------------------------------------
  test "the abstract base class cannot be saved directly" do
    tx = Transaction.new(target_wallet: @bob, amount_cents: 1)

    assert_not tx.valid?
    assert tx.errors[:type].any?
  end

  # --- Immutability ----------------------------------------------------
  test "persisted ledger rows are read-only" do
    credit = fund!(@bob, 100)

    assert_raises(ActiveRecord::ReadOnlyRecord) { credit.update!(amount_cents: 999_999) }
    assert_raises(ActiveRecord::ReadOnlyRecord) { credit.destroy }
    assert_equal 100, credit.reload.amount_cents
  end

  # --- Database constraints (defense in depth) -------------------------
  test "database rejects rows that violate the type/wallet rules even when validations are bypassed" do
    now = Time.current
    bad_rows = [
      { type: "Credit", source_wallet_id: @alice.id, target_wallet_id: @bob.id, amount_cents: 1 },
      { type: "Debit", source_wallet_id: @alice.id, target_wallet_id: @bob.id, amount_cents: 1 },
      { type: "Transfer", source_wallet_id: @alice.id, target_wallet_id: @alice.id, amount_cents: 1 },
      { type: "Transfer", source_wallet_id: nil, target_wallet_id: @bob.id, amount_cents: 1 },
      { type: "Credit", source_wallet_id: nil, target_wallet_id: @bob.id, amount_cents: 0 },
      { type: "Bogus", source_wallet_id: nil, target_wallet_id: @bob.id, amount_cents: 1 }
    ]

    bad_rows.each do |row|
      assert_raises(ActiveRecord::CheckViolation, "expected DB to reject #{row.inspect}") do
        Transaction.transaction(requires_new: true) do
          Transaction.insert!(row.merge(created_at: now))
        end
      end
    end
  end

  # --- Balance = sum of records ---------------------------------------
  test "a new wallet starts at zero" do
    assert_equal 0, create_user.wallet.balance_cents
  end

  test "balance is the sum of incoming minus outgoing records" do
    assert_not_includes Wallet.column_names.join, "balance", "no stored balance column"

    Transfer.create!(source_wallet: @alice, target_wallet: @bob, amount_cents: 2_500)
    Debit.create!(source_wallet: @alice, amount_cents: 1_000)
    Credit.create!(target_wallet: @bob, amount_cents: 700)

    assert_equal 10_000 - 2_500 - 1_000, @alice.balance_cents
    assert_equal 2_500 + 700, @bob.balance_cents
  end

  test "history lists every row touching the wallet, in both directions" do
    Transfer.create!(source_wallet: @alice, target_wallet: @bob, amount_cents: 100)
    Credit.create!(target_wallet: @alice, amount_cents: 50)

    types = @alice.transactions.newest_first.map do |transaction|
      [ transaction.type, transaction.direction_for(@alice) ]
    end

    assert_equal [ [ "Credit", "in" ], [ "Transfer", "out" ], [ "Credit", "in" ] ], types
  end
end
