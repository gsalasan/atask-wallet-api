require "test_helper"

class WalletsTest < ActionDispatch::IntegrationTest
  setup do
    @alice = create_user
    @bob = create_user
    @team = create_team(members: [ @alice ])
    @stock = create_stock(symbol: "RELIANCE")
    @headers = auth_headers(@alice)
    fund!(@alice.wallet, 10_000)
  end

  def json = response.parsed_body

  test "index lists own and team wallets with balances, not other people's" do
    get "/api/v1/wallets", headers: @headers

    assert_response :success

    owners = json["wallets"].map do |wallet|
      [ wallet.dig("owner", "type"), wallet.dig("owner", "id") ]
    end

    assert_equal [ [ "User", @alice.id ], [ "Team", @team.id ] ].sort, owners.sort
    assert_equal 10_000, json["wallets"].find { |wallet| wallet.dig("owner", "type") == "User" }["balance_cents"]
  end

  test "show returns the balance; other people's wallets are 404" do
    get "/api/v1/wallets/#{@alice.wallet.id}", headers: @headers
    assert_response :success
    assert_equal 10_000, json.dig("wallet", "balance_cents")

    get "/api/v1/wallets/#{@bob.wallet.id}", headers: @headers
    assert_response :not_found

    get "/api/v1/wallets/#{@stock.wallet.id}", headers: @headers
    assert_response :not_found
  end

  test "directory lists all wallets without balances" do
    get "/api/v1/wallets/directory", headers: @headers

    assert_response :success
    assert_equal Wallet.count, json["wallets"].size
    assert json["wallets"].none? { |wallet| wallet.key?("balance_cents") }
  end

  test "deposit creates a Credit and returns the new balance" do
    post "/api/v1/wallets/#{@alice.wallet.id}/deposit",
         params: { amount_cents: 2_500, description: "top up" },
         headers: @headers,
         as: :json

    assert_response :created
    assert_equal "Credit", json.dig("transaction", "type")
    assert_nil json.dig("transaction", "source_wallet_id")
    assert_equal "in", json.dig("transaction", "direction")
    assert_equal 12_500, json.dig("wallet", "balance_cents")
  end

  test "withdraw creates a Debit; overdrawing is a 422 and changes nothing" do
    post "/api/v1/wallets/#{@alice.wallet.id}/withdraw",
         params: { amount_cents: 4_000 },
         headers: @headers,
         as: :json

    assert_response :created
    assert_equal "Debit", json.dig("transaction", "type")
    assert_nil json.dig("transaction", "target_wallet_id")
    assert_equal 6_000, json.dig("wallet", "balance_cents")

    assert_no_difference -> { Transaction.count } do
      post "/api/v1/wallets/#{@alice.wallet.id}/withdraw",
           params: { amount_cents: 6_001 },
           headers: @headers,
           as: :json
    end

    assert_response :unprocessable_content
    assert_equal "validation_failed", json.dig("error", "code")
    assert json.dig("error", "details", "amount_cents").any?
  end

  test "transfer moves money from my wallet to a stock wallet" do
    post "/api/v1/wallets/#{@alice.wallet.id}/transfer",
         params: { target_wallet_id: @stock.wallet.id, amount_cents: 3_000, description: "buy" },
         headers: @headers,
         as: :json

    assert_response :created
    assert_equal "Transfer", json.dig("transaction", "type")
    assert_equal "out", json.dig("transaction", "direction")
    assert_equal 7_000, json.dig("wallet", "balance_cents")
    assert_equal 3_000, @stock.wallet.balance_cents
  end

  test "team members can spend from the team wallet" do
    fund!(@team.wallet, 1_000)

    post "/api/v1/wallets/#{@team.wallet.id}/transfer",
         params: { target_wallet_id: @alice.wallet.id, amount_cents: 400 },
         headers: @headers,
         as: :json

    assert_response :created
    assert_equal 600, @team.wallet.balance_cents
  end

  test "I cannot spend from wallets I do not control" do
    fund!(@bob.wallet, 5_000)
    fund!(@stock.wallet, 5_000)

    [ @bob.wallet, @stock.wallet ].each do |wallet|
      post "/api/v1/wallets/#{wallet.id}/withdraw",
           params: { amount_cents: 1 },
           headers: @headers,
           as: :json

      assert_response :not_found

      post "/api/v1/wallets/#{wallet.id}/transfer",
           params: { target_wallet_id: @alice.wallet.id, amount_cents: 1 },
           headers: @headers,
           as: :json

      assert_response :not_found
    end

    assert_equal 5_000, @bob.wallet.balance_cents
  end

  test "transfer validations: self, unknown target, missing target" do
    path = "/api/v1/wallets/#{@alice.wallet.id}/transfer"

    post path,
         params: { target_wallet_id: @alice.wallet.id, amount_cents: 1 },
         headers: @headers,
         as: :json
    assert_response :unprocessable_content

    post path,
         params: { target_wallet_id: 0, amount_cents: 1 },
         headers: @headers,
         as: :json
    assert_response :not_found

    post path,
         params: { amount_cents: 1 },
         headers: @headers,
         as: :json
    assert_response :bad_request
  end

  test "invalid amounts are 422" do
    path = "/api/v1/wallets/#{@alice.wallet.id}/deposit"

    [ 0, -10, "abc", 10.5, nil, { "a" => 1 }, [ 1 ] ].each do |bad|
      post path,
           params: { amount_cents: bad },
           headers: @headers,
           as: :json

      assert_response :unprocessable_content, "amount_cents=#{bad.inspect} should be rejected"
    end
  end

  test "history is newest first with direction, and pages with before_id" do
    fund!(@bob.wallet, 1_000)

    3.times do |i|
      Wallets::TransferFunds.call(
        source: @alice.wallet,
        target: @bob.wallet,
        amount_cents: 100 + i
      )
    end

    get "/api/v1/wallets/#{@alice.wallet.id}/transactions",
        params: { limit: 2 },
        headers: @headers

    assert_response :success

    first_page = json["transactions"]
    assert_equal [ 102, 101 ], first_page.map { |transaction| transaction["amount_cents"] }
    assert_equal [ "out", "out" ], first_page.map { |transaction| transaction["direction"] }
    assert_equal first_page.last["id"], json["next_before_id"]

    get "/api/v1/wallets/#{@alice.wallet.id}/transactions",
        params: { limit: 2, before_id: json["next_before_id"] },
        headers: @headers

    assert_equal [ 100, 10_000 ], json["transactions"].map { |transaction| transaction["amount_cents"] }
    assert_equal [ "out", "in" ], json["transactions"].map { |transaction| transaction["direction"] }
  end

  test "history of someone else's wallet is 404" do
    get "/api/v1/wallets/#{@bob.wallet.id}/transactions", headers: @headers

    assert_response :not_found
  end
end
