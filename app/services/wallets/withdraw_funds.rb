module Wallets
  # Money leaves a wallet to outside the system: records a Debit.
  class WithdrawFunds
    def self.call(...) = new(...).call

    def initialize(wallet:, amount_cents:, description: nil)
      @wallet = wallet
      @amount_cents = amount_cents
      @description = description
    end

    # Returns the Debit; raises ActiveRecord::RecordInvalid (e.g. insufficient funds).
    def call
      ActiveRecord::Base.transaction do
        @wallet.lock_for_spending! # serialise concurrent spends of this wallet
        Debit.create!(
          source_wallet: @wallet,
          amount_cents: @amount_cents,
          description: @description
        )
      end
    end
  end
end
