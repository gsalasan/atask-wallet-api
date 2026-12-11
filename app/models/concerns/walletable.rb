# Mix into any model that should own a wallet (User, Team, Stock, ...).
#
# class Merchant < ApplicationRecord
# include Walletable
# end
module Walletable
  extend ActiveSupport::Concern

  included do
    # Owners that already have a wallet cannot be deleted: money must not vanish.
    has_one :wallet, as: :owner, dependent: :restrict_with_exception
    after_create :create_wallet! # same DB transaction as the owner's INSERT
  end

  def balance_cents
    wallet.balance_cents
  end

  # Who may spend from / inspect this owner's wallet through the API?
  # Default: nobody. Override in the model (User: itself, Team: its members).
  def controlled_by?(_user)
    false
  end
end
