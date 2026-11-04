require 'rails_helper'

RSpec.describe Ingredient, type: :model do
  describe 'associations' do
    it { should belong_to(:shop) }
    it { should have_many(:catalog_items_ingredients).dependent(:destroy) }
    it { should have_many(:catalog_items).through(:catalog_items_ingredients) }
  end

  describe 'validations' do
    subject { build(:ingredient) }

    it { should validate_presence_of(:name) }
    it { should validate_uniqueness_of(:name).scoped_to(:shop_id).case_insensitive }
  end

  describe 'scopes' do
    let(:shop) { create(:shop) }
    let!(:in_stock_ingredient) { create(:ingredient, shop: shop, in_stock: true) }
    let!(:out_of_stock_ingredient) { create(:ingredient, shop: shop, in_stock: false) }

    describe '.in_stock_only' do
      it 'returns only in-stock ingredients' do
        expect(Ingredient.in_stock_only).to include(in_stock_ingredient)
        expect(Ingredient.in_stock_only).not_to include(out_of_stock_ingredient)
      end
    end

    describe '.out_of_stock' do
      it 'returns only out-of-stock ingredients' do
        expect(Ingredient.out_of_stock).to include(out_of_stock_ingredient)
        expect(Ingredient.out_of_stock).not_to include(in_stock_ingredient)
      end
    end
  end

  describe 'name uniqueness' do
    it 'ignores case within the same shop' do
      shop = create(:shop)
      create(:ingredient, shop: shop, name: 'Tomate')

      expect(build(:ingredient, shop: shop, name: 'tomate')).not_to be_valid
      expect(build(:ingredient, shop: create(:shop), name: 'tomate')).to be_valid
    end
  end
end
