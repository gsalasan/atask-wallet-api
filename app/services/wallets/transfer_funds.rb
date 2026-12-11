module Wallets
  # Moves money between two wallets: records ONE Transfer row.
  class TransferFunds
    def self.call(...) = new(...).call

    def initialize(source:, target:, amount_cents:, description: nil)
      @source = source
      @target = target
      @amount_cents = amount_cents
      @description = description
    end

    # Returns the Transfer; raises ActiveRecord::RecordInvalid when invalid.
    def call
      ActiveRecord::Base.transaction do
        # Only the wallet that LOSES money needs locking. The target's balance can
        # only grow, and the lock mode (FOR NO KEY UPDATE) does not conflict with the
        # FK check on the target, so A->B and B->A in parallel cannot deadlock.
        @source.lock_for_spending!

        ::Transfer.create!(
          source_wallet: @source,
          target_wallet: @target,
          amount_cents: @amount_cents,
          description: @description
        )
      end
    end
  end
end
