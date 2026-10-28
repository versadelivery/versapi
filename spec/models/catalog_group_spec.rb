require "rails_helper"

RSpec.describe CatalogGroup, type: :model do
  describe "validations" do
    subject { build(:catalog_group) }

    it { should validate_presence_of(:name) }
    it { should validate_uniqueness_of(:name).scoped_to(:shop_id) }
    it { should validate_numericality_of(:priority).only_integer.is_greater_than_or_equal_to(0) }
  end

  describe "associations" do
    it { should belong_to(:shop) }
  end

  describe "factory" do
    it "has a valid factory" do
      catalog_group = build(:catalog_group)
      expect(catalog_group).to be_valid
    end
  end
end
