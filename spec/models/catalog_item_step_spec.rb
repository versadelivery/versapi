require 'rails_helper'

RSpec.describe CatalogItemStep, type: :model do
  describe 'associations' do
    it { should belong_to(:catalog_item) }
    it { should have_many(:catalog_item_step_options).dependent(:destroy) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name) }
  end
end
