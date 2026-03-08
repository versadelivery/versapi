require 'rails_helper'

RSpec.describe CatalogItemsIngredient, type: :model do
  describe 'associations' do
    it { should belong_to(:catalog_item) }
    it { should belong_to(:ingredient) }
  end
end
