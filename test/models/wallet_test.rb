require "test_helper"

class WalletTest < ActiveSupport::TestCase
  test "every owner type gets exactly one wallet on creation" do
    user = create_user
    team = create_team
    stock = create_stock

    [ user, team, stock ].each do |owner|
      assert_not_nil owner.wallet, "#{owner.class} should have a wallet"
      assert_equal owner, owner.wallet.owner
    end

    assert_equal %w[Stock Team User], [ user, team, stock ].map { |owner| owner.wallet.owner_type }.sort
  end

  test "a second wallet for the same owner is rejected (validation and unique index)" do
    user = create_user
    dup = Wallet.new(owner: user)

    assert_not dup.valid?

    assert_raises(ActiveRecord::RecordNotUnique) do
      Wallet.insert!(
        {
          owner_type: "User",
          owner_id: user.id,
          created_at: Time.current,
          updated_at: Time.current
        }
      )
    end
  end

  test "owner and wallet are created in one DB transaction" do
    team = Team.new(name: "Atomic team")

    # Simulate a failure while creating the wallet (after the team row was INSERTed).
    team.define_singleton_method(:create_wallet!) { raise ActiveRecord::RecordInvalid }

    assert_raises(ActiveRecord::RecordInvalid) { team.save! }
    assert_nil Team.find_by(name: "Atomic team"),
               "team INSERT must be rolled back together with the wallet"
  end

  test "owners with a wallet cannot be deleted" do
    user = create_user

    assert_raises(ActiveRecord::DeleteRestrictionError) { user.destroy }
  end

  test "control rules: user = self, team = members, stock = nobody" do
    alice = create_user
    bob = create_user
    team = create_team(members: [ alice ])
    stock = create_stock

    assert team.controlled_by?(alice)
    assert_not team.controlled_by?(bob)
    assert_not stock.controlled_by?(alice)
  end
end
