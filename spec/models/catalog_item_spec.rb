require 'rails_helper'

RSpec.describe CatalogItem, type: :model do
  describe 'associations' do
    it { should belong_to(:catalog_group) }
    it { should have_many(:catalog_item_extras).dependent(:destroy) }
    it { should have_many(:catalog_item_prepare_methods).dependent(:destroy) }
    it { should have_many(:catalog_item_steps).dependent(:destroy) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name) }
    it { should validate_presence_of(:item_type) }
    it { should validate_presence_of(:price) }
    it { should validate_numericality_of(:price).is_greater_than_or_equal_to(0) }
    it { should validate_numericality_of(:price_with_discount).is_greater_than_or_equal_to(0).allow_nil }
    it { should validate_numericality_of(:measure_interval).is_greater_than(0).allow_nil }
    it { should validate_numericality_of(:min_weight).is_greater_than_or_equal_to(0).allow_nil }
    it { should validate_numericality_of(:max_weight).is_greater_than(0).allow_nil }
    it { should validate_numericality_of(:priority).only_integer }

    context 'when item_type is weight' do
      before { subject.item_type = 'weight' }
      it { should validate_presence_of(:unit_of_measurement) }
    end

    context 'when item_type is unit' do
      before { subject.item_type = 'unit' }
      it { should_not validate_presence_of(:unit_of_measurement) }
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
