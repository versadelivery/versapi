require 'rails_helper'

RSpec.describe CatalogItemPrepareMethod, type: :model do
  describe 'associations' do
    it { should belong_to(:catalog_item) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name) }
  end
end
