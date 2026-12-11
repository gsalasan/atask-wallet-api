module Wallets
  # Money enters a wallet from outside the system: records a Credit.
  class DepositFunds
    def self.call(...) = new(...).call

    def initialize(wallet:, amount_cents:, description: nil)
      @wallet = wallet
      @amount_cents = amount_cents
      @description = description
    end

    # Returns the Credit; raises ActiveRecord::RecordInvalid when invalid.
    def call
      ActiveRecord::Base.transaction do
        # A credit can only increase the balance, so no lock is needed.
        Credit.create!(
          target_wallet: @wallet,
          amount_cents: @amount_cents,
          description: @description
        )
      end
    end
  end
end
