# Server-side session. The bearer token is shown to the client once;
# only its SHA-256 digest is stored.

class Session < ApplicationRecord
  TTL = 24.hours

  belongs_to :user

  scope :active, -> { where("expires_at > ?", Time.current) }

  def self.digest(token)
    OpenSSL::Digest::SHA256.hexdigest(token.to_s)
  end

  # Returns [session, plaintext_token].
  def self.start!(user, ip_address: nil, user_agent: nil)
    token = SecureRandom.urlsafe_base64(32)
    session = create!(
      user: user,
      token_digest: digest(token),
      expires_at: TTL.from_now,
      ip_address: ip_address,
      user_agent: user_agent&.truncate(255)
    )

    [ session, token ]
  end

  def self.find_by_token(token)
    return nil if token.blank?

    active.includes(:user).find_by(token_digest: digest(token))
  end
end
