require "test_helper"

# These tests use real threads and real commits, so they cannot run inside the
# usual rolled-back test transaction. They clean up after themselves.
class ConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup { Thread.report_on_exception = false }

  teardown do
    Thread.report_on_exception = true
    [ Transaction, Wallet, Membership, Session, User, Team, Stock ].each(&:delete_all)
  end

  def in_threads(count)
    Array.new(count) do |i|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection { yield i }
      end
    end.map(&:value)
  end

  test "parallel withdrawals can never overdraw a wallet" do
    wallet = create_user.wallet
    fund!(wallet, 10_000)

    results = in_threads(8) do
      Wallets::WithdrawFunds.call(wallet: Wallet.find(wallet.id), amount_cents: 3_000)
      :ok
    rescue ActiveRecord::RecordInvalid
      :rejected
    end

    assert_equal 3, results.count(:ok), "only 3 x 3000 fit into 10000"
    assert_equal 5, results.count(:rejected)
    assert_equal 1_000, wallet.balance_cents
  end

  test "parallel transfers out of one wallet never overspend it" do
    source = create_user.wallet
    targets = Array.new(3) { create_user.wallet }
    fund!(source, 5_000)

    results = in_threads(10) do |i|
      Wallets::TransferFunds.call(
        source: Wallet.find(source.id),
        target: targets[i % 3],
        amount_cents: 1_000
      )
      :ok
    rescue ActiveRecord::RecordInvalid
      :rejected
    end

    assert_equal 5, results.count(:ok)
    assert_equal 0, source.balance_cents
    assert_equal 5_000, targets.sum(&:balance_cents), "no money created or lost"
  end

  test "opposite transfers (A->B and B->A) at the same time do not deadlock" do
    a = create_user.wallet
    b = create_user.wallet
    fund!(a, 100_000)
    fund!(b, 100_000)

    results = in_threads(8) do |i|
      src, dst = i.even? ? [ a, b ] : [ b, a ]

      10.times do
        Wallets::TransferFunds.call(
          source: Wallet.find(src.id),
          target: Wallet.find(dst.id),
          amount_cents: 100
        )
      end

      :ok
    rescue ActiveRecord::Deadlocked => error
      error.class
    end

    assert_equal [ :ok ], results.uniq, "no deadlocks or other errors"
    assert_equal 200_000, a.balance_cents + b.balance_cents
  end
end
