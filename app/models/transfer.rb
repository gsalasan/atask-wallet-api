# Money moves between two different wallets, as ONE row (so a transfer can never be half-recorded).
class Transfer < Transaction
  include SourceFundsValidation

  validates :source_wallet, :target_wallet, presence: true
  validate :source_and_target_must_differ

  private

  def source_and_target_must_differ
    return unless source_wallet_id && source_wallet_id == target_wallet_id

    errors.add(:target_wallet, "must be different from the source wallet")
  end
end
