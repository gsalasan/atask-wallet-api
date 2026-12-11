module Api
  module V1
    class TransactionsController < ApplicationController
      include WalletAccess

      DEFAULT_LIMIT = 25
      MAX_LIMIT = 100

      # GET /api/v1/wallets/:wallet_id/transactions?limit=25&before_id=123
      def index
        wallet = find_accessible_wallet!(params[:wallet_id])
        limit = params.fetch(:limit, DEFAULT_LIMIT).to_i.clamp(1, MAX_LIMIT)
        scope = wallet.transactions.newest_first

        if params[:before_id].present?
          scope = scope.where(
            Transaction.arel_table[:id].lt(params[:before_id].to_i)
          )
        end

        records = scope.limit(limit).to_a

        render json: {
          wallet_id: wallet.id,
          transactions: records.map { |transaction| TransactionSerializer.call(transaction, viewer: wallet) },
          next_before_id: records.size == limit ? records.last.id : nil
        }
      end
    end
  end
end
