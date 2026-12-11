# Shared by Debit and Transfer: the source wallet must be able to afford the amount.
#
# This validation is only race-free when the caller holds a row lock on the source
# wallet (Wallet#lock_for_spending!), which the Wallets::* services always do.
module SourceFundsValidation
  extend ActiveSupport::Concern

  included do
    validate :source_wallet_has_sufficient_funds, on: :create
  end

  private

  def source_wallet_has_sufficient_funds
    return unless source_wallet && amount_cents.to_i.positive?

    available = source_wallet.balance_cents
    return if available >= amount_cents

    errors.add(:amount_cents, "exceeds available balance (#{available})")
  end
end
