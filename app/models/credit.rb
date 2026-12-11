# Money enters the system: no source wallet, only a target wallet.
class Credit < Transaction
  validates :target_wallet, presence: true
  validate :source_wallet_must_be_absent

  private

  def source_wallet_must_be_absent
    errors.add(:source_wallet, "must be blank") if source_wallet_id || source_wallet
  end
end
