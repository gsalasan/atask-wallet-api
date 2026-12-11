require "test_helper"

class SessionTest < ActiveSupport::TestCase
  test "start! returns a token and stores only its digest" do
    user = create_user
    session, token = Session.start!(user, ip_address: "127.0.0.1", user_agent: "test")

    assert_operator token.length, :>=, 40
    assert_not_equal token, session.token_digest
    assert_equal Session.digest(token), session.token_digest
    assert_in_delta Session::TTL.from_now, session.expires_at, 5.seconds
  end

  test "find_by_token finds active sessions only" do
    user = create_user
    session, token = Session.start!(user)

    assert_equal session, Session.find_by_token(token)
    assert_nil Session.find_by_token("not-a-token")
    assert_nil Session.find_by_token(nil)

    session.update!(expires_at: 1.second.ago)
    assert_nil Session.find_by_token(token)
  end
end
