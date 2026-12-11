# Development seeds. Safe to run repeatedly.
# All seeded users share this password (development only!).
password = "password123"
users = {
"alice@example.com" => "Alice",
"bob@example.com" => "Bob",
"carol@example.com" => "Carol"
}.map do |email, name|
User.find_or_create_by!(email: email) { |user| user.name = name; user.password = password }
end
alice, bob, _carol = users
engineering = Team.find_or_create_by!(name: "Engineering")
[ alice, bob ].each { |user| Membership.find_or_create_by!(team: engineering, user: user) }
stocks = [ [ "RELIANCE", "Reliance Industries" ], [ "TCS", "Tata Consultancy Services" ], [ "INFY",
"Infosys" ] ].map do |symbol, name|
Stock.find_or_create_by!(symbol: symbol) { |stock| stock.name = name }
end
# Opening balances, recorded as ledger entries.
{ alice.wallet => 100_000, bob.wallet => 50_000, engineering.wallet => 250_000 }.each do |wallet, cents|
next if wallet.transactions.exists?
Wallets::DepositFunds.call(wallet: wallet, amount_cents: cents, description: "Opening balance")
end
puts "Seeded #{User.count} users, #{Team.count} team, #{Stock.count} stocks, #{Wallet.count} wallets,
#{Transaction.count} transactions."
