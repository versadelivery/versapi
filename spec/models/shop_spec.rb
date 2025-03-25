require "rails_helper"

RSpec.describe Shop, type: :model do
  describe "validations" do
    subject { build(:shop) }

    it { should validate_presence_of(:name) }
    it { should validate_uniqueness_of(:name) }
    it { should validate_presence_of(:cellphone) }
    it { should validate_uniqueness_of(:cellphone).case_insensitive }
  end

  describe "associations" do
    it { should have_many(:shop_users).dependent(:destroy) }
  end

  describe "factory" do
    it "has a valid factory" do
      shop = build(:shop)
      expect(shop).to be_valid
    end
  end
end
