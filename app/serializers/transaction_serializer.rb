module TransactionSerializer
  def self.call(transaction, viewer: nil)
    json = {
      id: transaction.id,
      type: transaction.type,
      amount_cents: transaction.amount_cents,
      source_wallet_id: transaction.source_wallet_id,
      target_wallet_id: transaction.target_wallet_id,
      description: transaction.description,
      created_at: transaction.created_at.iso8601(3)
    }

    json[:direction] = transaction.direction_for(viewer) if viewer
    json
  end
end
