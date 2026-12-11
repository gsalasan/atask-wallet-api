# Tiny factory helpers (no fixtures, no factory gem).
module Factories
  def create_user(name: "User #{SecureRandom.hex(3)}", email: nil, password: "password123")
    User.create!(
      name: name,
      email: email || "user-#{SecureRandom.hex(4)}@example.com",
      password: password
    )
  end

  def create_team(name: "Team #{SecureRandom.hex(3)}", members: [])
    Team.create!(name: name).tap do |team|
      members.each { |user| Membership.create!(team: team, user: user) }
    end
  end

  def create_stock(symbol: "STK#{SecureRandom.hex(3).upcase}", name: "Stock #{symbol}")
    Stock.create!(symbol: symbol, name: name)
  end

  # Put money into a wallet by recording a Credit (never by setting a balance).
  def fund!(wallet, cents)
    Credit.create!(target_wallet: wallet, amount_cents: cents, description: "test funding")
  end

  def auth_headers(user)
    _session, token = Session.start!(user)
    { "Authorization" => "Bearer #{token}" }
  end
end
