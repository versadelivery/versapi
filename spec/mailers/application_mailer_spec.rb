require "rails_helper"

RSpec.describe ApplicationMailer, type: :mailer do
  describe "configuration" do
    it "inherits from ActionMailer::Base" do
      expect(described_class).to be < ActionMailer::Base
    end

    it "has default from email configured" do
      expect(described_class.default[:from]).to eq("Versa Delivery <fgversadelivery@gmail.com>")
    end
  end
end
