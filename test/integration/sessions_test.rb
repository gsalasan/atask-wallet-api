require "test_helper"

class SessionsTest < ActionDispatch::IntegrationTest
  setup { @user = create_user(email: "alice@example.com", password: "password123") }

  test "sign in returns a bearer token that works" do
    post "/api/v1/session",
         params: { email: "ALICE@example.com", password: "password123" },
         as: :json

    assert_response :created

    token = response.parsed_body["token"]
    assert_equal "Bearer", response.parsed_body["token_type"]
    assert_equal @user.id, response.parsed_body.dig("user", "id")

    get "/api/v1/wallets", headers: { "Authorization" => "Bearer #{token}" }
    assert_response :success
  end

  test "wrong password and unknown email both give the same 401" do
    post "/api/v1/session",
         params: { email: "alice@example.com", password: "nope-nope" },
         as: :json

    assert_response :unauthorized
    first = response.parsed_body

    post "/api/v1/session",
         params: { email: "ghost@example.com", password: "nope-nope" },
         as: :json

    assert_response :unauthorized
    assert_equal first, response.parsed_body
    assert_equal "invalid_credentials", first.dig("error", "code")
  end

  test "malformed credentials do not crash" do
    post "/api/v1/session",
         params: { email: { "$ne" => "" }, password: [ "x" ] },
         as: :json

    assert_response :unauthorized
  end

  test "requests without a valid token are rejected" do
    get "/api/v1/wallets"
    assert_response :unauthorized
    assert_match(/Bearer/, response.headers["WWW-Authenticate"])

    get "/api/v1/wallets", headers: { "Authorization" => "Bearer garbage" }
    assert_response :unauthorized

    get "/api/v1/wallets", headers: { "Authorization" => "Basic abc" }
    assert_response :unauthorized
  end

  test "sign out kills the token" do
    headers = auth_headers(@user)

    delete "/api/v1/session", headers: headers
    assert_response :no_content

    get "/api/v1/wallets", headers: headers
    assert_response :unauthorized
  end

  test "expired sessions are rejected" do
    headers = auth_headers(@user)
    Session.update_all(expires_at: 1.minute.ago)

    get "/api/v1/wallets", headers: headers
    assert_response :unauthorized
  end

  test "the database only stores a digest of the token" do
    post "/api/v1/session",
         params: { email: "alice@example.com", password: "password123" },
         as: :json

    token = response.parsed_body["token"]

    assert_nil Session.find_by(token_digest: token)
    assert Session.find_by(token_digest: Session.digest(token))
  end
end
