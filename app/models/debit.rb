# Money leaves the system: only a source wallet, no target wallet.
class Debit < Transaction
  include SourceFundsValidation

  validates :source_wallet, presence: true
  validate :target_wallet_must_be_absent

  private

  def target_wallet_must_be_absent
    errors.add(:target_wallet, "must be blank") if target_wallet_id || target_wallet
  end
end
