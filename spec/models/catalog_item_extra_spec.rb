require 'rails_helper'

RSpec.describe CatalogItemExtra, type: :model do
  describe 'associations' do
    it { should belong_to(:catalog_item) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name) }
    it { should validate_presence_of(:price) }
    it { should validate_numericality_of(:price).is_greater_than_or_equal_to(0) }
  end
end
