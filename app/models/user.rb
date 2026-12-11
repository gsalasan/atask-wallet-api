class User < ApplicationRecord
  include Walletable

  has_many :sessions, dependent: :destroy
  has_many :memberships, dependent: :destroy
  has_many :teams, through: :memberships

  normalizes :email, with: ->(email) { email.strip.downcase }

  attr_reader :password

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password_digest, presence: true
  validates :password, length: { minimum: 8 }, allow_nil: true

  # Plain-text password is only kept in memory long enough to be hashed.
  def password=(plain)
    @password = plain
    self.password_digest = plain.nil? ? nil : PasswordHasher.digest(plain)
  end

  # Returns the user when the credentials are valid, otherwise nil.
  def self.authenticate(email:, password:)
    user = find_by(email: email.to_s)

    if user
      user if PasswordHasher.verify?(password.to_s, user.password_digest)
    else
      PasswordHasher.verify?(password.to_s, PasswordHasher.dummy_digest) # equalise timing
      nil
    end
  end

  def controlled_by?(user)
    self == user
  end
end
