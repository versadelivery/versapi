require "rails_helper"

RSpec.describe ShopResellerConfig, type: :model do
  describe "associations" do
    it { should belong_to(:group).class_name("ShopGroup") }
    it { should belong_to(:shop).optional }
  end

  describe "validations" do
    it { should validate_inclusion_of(:pix_key_type).in_array(ShopResellerConfig::PIX_KEY_TYPES).allow_blank }
  end
end
