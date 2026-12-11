require "test_helper"

class PasswordHasherTest < ActiveSupport::TestCase
  test "digest verifies the right password and rejects a wrong one" do
    digest = PasswordHasher.digest("s3cret-pass")

    assert PasswordHasher.verify?("s3cret-pass", digest)
    assert_not PasswordHasher.verify?("s3cret-pasS", digest)
  end

  test "digest is salted and self-describing" do
    a = PasswordHasher.digest("same")
    b = PasswordHasher.digest("same")

    assert_not_equal a, b
    assert_match(/\Apbkdf2_sha256\$\d+\$\h{32}\$\h{64}\z/, a)
  end

  test "malformed digests never verify" do
    [ nil, "", "plain", "bcrypt$1$aa$bb", "pbkdf2_sha256$0$aa$bb" ].each do |bad|
      assert_not PasswordHasher.verify?("x", bad), "expected #{bad.inspect} to fail"
    end
  end

  test "uses the iteration count stored in the digest" do
    PasswordHasher.iterations = 2_000
    digest = PasswordHasher.digest("pw")
    PasswordHasher.iterations = 1_000

    assert PasswordHasher.verify?("pw", digest)
  end
end
