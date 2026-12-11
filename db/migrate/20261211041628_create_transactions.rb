class CreateTransactions < ActiveRecord::Migration[8.1]
  def change
    create_table :transactions do |t|
      t.string :type, null: false # STI: Credit | Debit | Transfer
      t.references :source_wallet, null: true, foreign_key: { to_table: :wallets }
      t.references :target_wallet, null: true, foreign_key: { to_table: :wallets }
      t.bigint :amount_cents, null: false
      t.string :description
      t.datetime :created_at, null: false # ledger rows are immutable, so no updated_at
    end

    add_check_constraint :transactions, "amount_cents > 0",
                         name: "transactions_amount_positive"

    add_check_constraint :transactions, <<~SQL.squish, name: "transactions_wallets_match_type"
      (type = 'Credit'   AND source_wallet_id IS NULL     AND target_wallet_id IS NOT NULL) OR
      (type = 'Debit'    AND source_wallet_id IS NOT NULL AND target_wallet_id IS NULL) OR
      (type = 'Transfer' AND source_wallet_id IS NOT NULL AND target_wallet_id IS NOT NULL
                         AND source_wallet_id <> target_wallet_id)
    SQL
  end
end