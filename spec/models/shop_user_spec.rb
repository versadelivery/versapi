require "rails_helper"

RSpec.describe ShopUser, type: :model do
  describe "validations" do
    subject { build(:shop_user) }

    it { should validate_presence_of(:name) }
    it { should validate_presence_of(:email) }
    it { should validate_uniqueness_of(:email) }
    it { should validate_presence_of(:role) }
    it { should validate_presence_of(:password).on(:create) }
    it { should validate_length_of(:password).is_at_least(6).on(:create) }
  end

  describe "associations" do
    it { should belong_to(:shop) }
  end

  describe "enums" do
    it { should define_enum_for(:role).with_values(admin: 0, manager: 1, employee: 2) }
  end

  describe "password" do
    let(:shop_user) { create(:shop_user, password: "senha123") }

    it "encrypts the password" do
      expect(shop_user.password_digest).to be_present
      expect(shop_user.password_digest).not_to eq("senha123")
    end

    it "authenticates with correct password" do
      expect(shop_user.authenticate("senha123")).to be_truthy
    end

    it "does not authenticate with wrong password" do
      expect(shop_user.authenticate("senha_errada")).to be_falsey
    end
  end

  describe "factory" do
    it "has a valid factory" do
      shop_user = build(:shop_user)
      expect(shop_user).to be_valid
    end
  end
end
