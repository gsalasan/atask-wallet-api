class Wallet < ApplicationRecord
  belongs_to :owner, polymorphic: true

  has_many :incoming_transactions,
           class_name: "Transaction",
           foreign_key: :target_wallet_id,
           inverse_of: :target_wallet,
           dependent: :restrict_with_exception

  has_many :outgoing_transactions,
           class_name: "Transaction",
           foreign_key: :source_wallet_id,
           inverse_of: :source_wallet,
           dependent: :restrict_with_exception

  validates :owner_id, uniqueness: { scope: :owner_type }

  # There is deliberately NO stored balance column:
  # balance = everything that came in - everything that went out.
  def balance_cents
    incoming_transactions.sum(:amount_cents) - outgoing_transactions.sum(:amount_cents)
  end

  # Every ledger row that touches this wallet, in either direction.
  def transactions
    Transaction.involving(self)
  end

  # Row lock held until the surrounding DB transaction ends. Call it before
  # checking the balance and inserting a debit, so two requests cannot both
  # spend the same money. FOR NO KEY UPDATE (not FOR UPDATE) because inserting
  # a transaction takes FOR KEY SHARE on the referenced wallets; plain FOR UPDATE
  # would deadlock opposite transfers (A->B vs B->A).
  def lock_for_spending!
    lock!("FOR NO KEY UPDATE")
  end
end
