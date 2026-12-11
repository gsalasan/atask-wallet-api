module WalletSerializer
  def self.call(wallet, with_balance: true)
    json = {
      id: wallet.id,
      owner: { type: wallet.owner_type, id: wallet.owner_id, name: wallet.owner.name }
    }

    json[:balance_cents] = wallet.balance_cents if with_balance
    json
  end
end
