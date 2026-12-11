class Team < ApplicationRecord
  include Walletable

  has_many :memberships, dependent: :destroy
  has_many :users, through: :memberships

  validates :name, presence: true, uniqueness: true

  # Every member may use the team wallet.
  def controlled_by?(user)
    users.exists?(user.id)
  end
end
