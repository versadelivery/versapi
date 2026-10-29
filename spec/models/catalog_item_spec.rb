require 'rails_helper'

RSpec.describe CatalogItem, type: :model do
  describe 'associations' do
    it { should belong_to(:catalog_group) }
    it { should have_many(:catalog_item_extras).dependent(:destroy) }
    it { should have_many(:catalog_item_prepare_methods).dependent(:destroy) }
    it { should have_many(:catalog_item_steps).dependent(:destroy) }
    it { should have_many(:catalog_items_ingredients).dependent(:destroy) }
    it { should have_many(:ingredients).through(:catalog_items_ingredients) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name) }
    it { should validate_presence_of(:item_type) }
    it { expect(build(:catalog_item, active: true, price: nil, price_with_discount: nil)).not_to be_valid }
    it { should validate_numericality_of(:price).is_greater_than_or_equal_to(0).allow_nil }
    it { should validate_numericality_of(:price_with_discount).is_greater_than_or_equal_to(0).allow_nil }
    it { should validate_numericality_of(:measure_interval).is_greater_than(0).allow_nil }
    it { should validate_numericality_of(:min_weight).is_greater_than_or_equal_to(0).allow_nil }
    it { should validate_numericality_of(:max_weight).is_greater_than(0).allow_nil }
    it { should validate_numericality_of(:priority).only_integer }
    it { should validate_numericality_of(:prepare_methods_limit).only_integer.is_greater_than(0).allow_nil }

    context 'when item_type is weight_per_kg' do
      before { subject.item_type = 'weight_per_kg' }
      it { should validate_presence_of(:measure_interval) }
      it { should validate_presence_of(:min_weight) }
      it { should validate_presence_of(:max_weight) }
    end

    context 'when item_type is unit' do
      before { subject.item_type = 'unit' }
      it { should_not validate_presence_of(:measure_interval) }
    end
  end

  describe 'has_out_of_stock_ingredient' do
    let(:shop) { create(:shop) }
    let(:catalog_group) { create(:catalog_group, shop: shop) }
    let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group) }

    context 'when all ingredients are in stock' do
      before do
        create(:ingredient, shop: shop, in_stock: true).catalog_items << catalog_item
      end

      it 'returns false' do
        expect(catalog_item.ingredients.exists?(in_stock: false)).to be false
      end
    end

    context 'when an ingredient is out of stock' do
      before do
        create(:ingredient, shop: shop, in_stock: false).catalog_items << catalog_item
      end

      it 'returns true' do
        expect(catalog_item.ingredients.exists?(in_stock: false)).to be true
      end
    end

    context 'when item has no ingredients' do
      it 'returns false' do
        expect(catalog_item.ingredients.exists?(in_stock: false)).to be false
      end
    end
  end

  describe 'custom validations' do
    context 'when max_weight is less than or equal to min_weight' do
      let(:catalog_item) { build(:catalog_item, min_weight: 10, max_weight: 10) }

      it 'is invalid' do
        expect(catalog_item).not_to be_valid
        expect(catalog_item.errors[:max_weight]).to include('deve ser maior que o peso mínimo')
      end
    end

    context 'when max_weight is greater than min_weight' do
      let(:catalog_item) { build(:catalog_item, min_weight: 10, max_weight: 20) }

      it 'is valid' do
        expect(catalog_item).to be_valid
      end
    end
  end
end
