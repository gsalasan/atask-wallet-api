# Append-only ledger entry. Concrete types (STI): Credit, Debit, Transfer.
# Amounts are integer minor units ("cents") in a single currency.
class Transaction < ApplicationRecord
  TYPES = %w[Credit Debit Transfer].freeze
  MAX_AMOUNT_CENTS = 10**13

  belongs_to :source_wallet, class_name: "Wallet", optional: true, inverse_of: :outgoing_transactions
  belongs_to :target_wallet, class_name: "Wallet", optional: true, inverse_of: :incoming_transactions

  validates :type, inclusion: { in: TYPES, message: "must be one of #{TYPES.to_sentence}" }
  validates :amount_cents,
            numericality: {
              only_integer: true,
              greater_than: 0,
              less_than_or_equal_to: MAX_AMOUNT_CENTS
            }
  validates :description, length: { maximum: 255 }

  scope :newest_first, -> { order(id: :desc) }
  scope :involving, ->(wallet) {
    where(source_wallet_id: wallet.id).or(where(target_wallet_id: wallet.id))
  }

  # Ledger rows are immutable once written. Corrections are new (reversing) rows.
  def readonly?
    persisted? || super
  end

  # "in" or "out" from the point of view of the given wallet.
  def direction_for(wallet)
    target_wallet_id == wallet.id ? "in" : "out"
  end
end
