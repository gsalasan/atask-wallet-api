require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "stores a digest, never the plain password" do
    user = create_user(password: "password123")

    assert_not_includes user.password_digest, "password123"
    assert user.password_digest.start_with?("pbkdf2_sha256$")
  end

  test "requires name, valid email and an 8+ character password" do
    user = User.new(name: "", email: "nope", password: "short")

    assert_not user.valid?
    assert_includes user.errors[:name], "can't be blank"
    assert user.errors[:email].any?
    assert user.errors[:password].any?
  end

  test "emails are normalised and unique case-insensitively" do
    create_user(email: " Mixed@Example.COM ")

    assert_equal "mixed@example.com", User.last.email

    dup = User.new(name: "Dup", email: "MIXED@example.com", password: "password123")
    assert_not dup.valid?
    assert dup.errors[:email].any?
  end

  test "authenticate returns the user for valid credentials only" do
    user = create_user(email: "a@example.com", password: "password123")

    assert_equal user, User.authenticate(email: "A@example.com", password: "password123")
    assert_nil User.authenticate(email: "a@example.com", password: "wrong-password")
    assert_nil User.authenticate(email: "ghost@example.com", password: "password123")
    assert_nil User.authenticate(email: nil, password: nil)
  end

  test "a user only controls itself" do
    a = create_user
    b = create_user

    assert a.controlled_by?(a)
    assert_not a.controlled_by?(b)
  end
end
