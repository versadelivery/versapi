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

  describe 'barcode' do
    let(:shop) { create(:shop) }
    let(:group) { create(:catalog_group, shop: shop) }

    it 'rejects a barcode with letters' do
      item = build(:catalog_item, catalog_group: group, barcode: '7908412abc920')
      expect(item).not_to be_valid
      expect(item.errors[:barcode]).to be_present
    end

    it 'rejects a barcode with fewer than 8 digits' do
      item = build(:catalog_item, catalog_group: group, barcode: '1234567')
      expect(item).not_to be_valid
    end

    it 'accepts a 13-digit barcode' do
      expect(build(:catalog_item, catalog_group: group, barcode: '7908412514920')).to be_valid
    end

    it 'stores a blank barcode as nil' do
      item = create(:catalog_item, catalog_group: group, barcode: '  ')
      expect(item.reload.barcode).to be_nil
    end

    it 'rejects a barcode already used by another item of the same shop' do
      other_group = create(:catalog_group, shop: shop)
      create(:catalog_item, catalog_group: other_group, barcode: '7908412514920')
      item = build(:catalog_item, catalog_group: group, barcode: '7908412514920')

      expect(item).not_to be_valid
      expect(item.errors[:barcode]).to include('já está em uso por outro item')
    end

    it 'accepts the same barcode in a different shop' do
      create(:catalog_item, barcode: '7908412514920')
      expect(build(:catalog_item, catalog_group: group, barcode: '7908412514920')).to be_valid
    end
  end

  describe 'scale_code' do
    let(:shop) { create(:shop) }
    let(:group) { create(:catalog_group, shop: shop) }

    it 'keeps the scale_code when a weight item becomes a unit item' do
      item = create(:catalog_item, catalog_group: group, item_type: :weight_per_kg, measure_interval: 0.1, min_weight: 0.1,
                                   max_weight: 10, scale_code: 45)

      expect(item.update(item_type: :unit)).to be true
      expect(item.reload.scale_code).to eq(45)
    end

    it 'accepts scale_code on a unit item' do
      expect(build(:catalog_item, catalog_group: group, item_type: :unit, scale_code: 70)).to be_valid
    end

    it 'allows the same scale_code on items that both share the code on different days' do
      create(:catalog_item, catalog_group: group, item_type: :unit, scale_code: 66, shared_code: true, monday_active: false)
      other = build(:catalog_item, catalog_group: group, item_type: :unit, scale_code: 66, shared_code: true)
      CatalogItem::WEEKDAY_COLUMNS.each { |col| other[col] = col == "monday_active" }

      expect(other).to be_valid
    end

    it 'rejects a shared code when both items sell on the same day (shared calendar)' do
      create(:catalog_item, catalog_group: group, item_type: :unit, scale_code: 66, shared_code: true)
      other = build(:catalog_item, catalog_group: group, item_type: :unit, scale_code: 66, shared_code: true)

      expect(other).not_to be_valid
      expect(other.errors[:base].first).to include("já está em uso pelo item")
    end

    it 'reports the days taken by items that share the code' do
      first = create(:catalog_item, catalog_group: group, item_type: :unit, barcode: "7891234567895", shared_code: true)
      first.update!(CatalogItem::WEEKDAY_COLUMNS.index_with { |col| col == "friday_active" })
      other = build(:catalog_item, catalog_group: group, item_type: :unit, barcode: "7891234567895", shared_code: true)

      expect(other.shared_code_taken_days).to eq("friday_active" => first.name)
    end

    it 'does not block unrelated edits of items whose old calendars already overlap' do
      a = create(:catalog_item, catalog_group: group, item_type: :unit, name: "A", scale_code: 66, shared_code: true, **CatalogItem::WEEKDAY_COLUMNS.index_with { true }.symbolize_keys.merge(monday_active: false))
      b = create(:catalog_item, catalog_group: group, item_type: :unit, name: "B", scale_code: 66, shared_code: true, **CatalogItem::WEEKDAY_COLUMNS.index_with { false }.symbolize_keys.merge(monday_active: true))
      a.update_columns(CatalogItem::WEEKDAY_COLUMNS.index_with { true })

      expect(b.reload.update(highlight: true)).to be true
      expect(a.reload.update(highlight: true)).to be true
    end

    it 'rejects a shared scale_code when the other item did not share it' do
      create(:catalog_item, catalog_group: group, item_type: :unit, scale_code: 66)

      expect(build(:catalog_item, catalog_group: group, item_type: :unit, scale_code: 66, shared_code: true)).not_to be_valid
    end

    it 'accepts scale_code on a weight_per_kg item' do
      expect(build(:catalog_item, catalog_group: group, item_type: :weight_per_kg, scale_code: 45)).to be_valid
    end

    it 'rejects scale_code outside 1..999999' do
      [ 0, 1_000_000 ].each do |code|
        item = build(:catalog_item, catalog_group: group, item_type: :weight_per_kg, scale_code: code)
        expect(item).not_to be_valid
      end
    end

    it 'rejects a scale_code already used in the same shop' do
      create(:catalog_item, catalog_group: group, item_type: :weight_per_kg, scale_code: 45)
      item = build(:catalog_item, catalog_group: group, item_type: :weight_per_g, scale_code: 45)

      expect(item).not_to be_valid
      expect(item.errors[:scale_code]).to include('já está em uso por outro item')
    end

    it 'accepts the same scale_code in a different shop' do
      create(:catalog_item, item_type: :weight_per_kg, scale_code: 45)
      expect(build(:catalog_item, catalog_group: group, item_type: :weight_per_kg, scale_code: 45)).to be_valid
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
