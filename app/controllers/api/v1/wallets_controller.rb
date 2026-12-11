module Api
  module V1
    class WalletsController < ApplicationController
      include WalletAccess

      # GET /api/v1/wallets
      def index
        wallets = accessible_wallets.includes(:owner).order(:id)
        render json: { wallets: wallets.map { |wallet| WalletSerializer.call(wallet) } }
      end

      # GET /api/v1/wallets/directory (every wallet, no balances)
      def directory
        wallets = Wallet.includes(:owner).order(:id)
        render json: {
          wallets: wallets.map do |wallet|
            WalletSerializer.call(wallet, with_balance: false)
          end
        }
      end

      # GET /api/v1/wallets/:id
      def show
        render json: { wallet: WalletSerializer.call(find_accessible_wallet!(params[:id])) }
      end

      # POST /api/v1/wallets/:id/deposit
      def deposit
        wallet = find_accessible_wallet!(params[:id])
        transaction = Wallets::DepositFunds.call(wallet: wallet, **operation_params)
        render_operation(transaction, wallet)
      end

      # POST /api/v1/wallets/:id/withdraw
      def withdraw
        wallet = find_accessible_wallet!(params[:id])
        transaction = Wallets::WithdrawFunds.call(wallet: wallet, **operation_params)
        render_operation(transaction, wallet)
      end

      # POST /api/v1/wallets/:id/transfer
      def transfer
        source = find_accessible_wallet!(params[:id])
        target = Wallet.find(params.require(:target_wallet_id)) # any wallet can receive money
        transaction = Wallets::TransferFunds.call(source: source, target: target, **operation_params)
        render_operation(transaction, source)
      end

      private

      # Only scalar values pass `permit`, so hashes/arrays in amount_cents are dropped
      # (and then fail validation) instead of raising.
      def operation_params
        permitted = params.permit(:amount_cents, :description)
        { amount_cents: permitted[:amount_cents], description: permitted[:description] }
      end

      def render_operation(transaction, wallet)
        render json: {
          transaction: TransactionSerializer.call(transaction, viewer: wallet),
          wallet: WalletSerializer.call(wallet.reload)
        }, status: :created
      end
    end
  end
end
