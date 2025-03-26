require "rails_helper"

RSpec.describe ApplicationSerializer do
  it "includes JSONAPI::Serializer" do
    expect(described_class.included_modules).to include(JSONAPI::Serializer)
  end
end
