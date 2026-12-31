require "rails_helper"

RSpec.describe ApplicationMailer, type: :mailer do
  describe "configuration" do
    it "inherits from ActionMailer::Base" do
      expect(described_class).to be < ActionMailer::Base
    end

    it "has default from email configured" do
      from = described_class.default[:from]
      from = from.call if from.respond_to?(:call)
      expect(from).to eq("Versadelivery <fgversadelivery@gmail.com>")
    end
  end
end
