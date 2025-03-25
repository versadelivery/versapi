require "rails_helper"

RSpec.describe ApplicationController, type: :controller do
  describe "configuration" do
    it "inherits from ActionController::Base" do
      expect(described_class).to be < ActionController::API
    end
  end
end
