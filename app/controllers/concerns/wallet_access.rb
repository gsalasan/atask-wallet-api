# Which wallets may the signed-in user act on? Own wallet + wallets of their teams.
# Anything else behaves as "not found" so wallet ids cannot be probed.
module WalletAccess
  extend ActiveSupport::Concern

  private

  def accessible_wallets
    Wallet.where(owner_type: "User", owner_id: current_user.id)
          .or(Wallet.where(owner_type: "Team", owner_id: current_user.team_ids))
  end

  def find_accessible_wallet!(id)
    accessible_wallets.find(id)
  end
end
