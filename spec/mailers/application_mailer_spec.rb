require "rails_helper"

RSpec.describe ApplicationMailer, type: :mailer do
  describe "configuration" do
    it "inherits from ActionMailer::Base" do
      expect(described_class).to be < ActionMailer::Base
    end

    it "has default from email configured" do
      stub_const("ENV", ENV.to_h.except("BREVO_FROM_NAME", "BREVO_FROM_EMAIL"))

      expect(described_class.default[:from].call).to eq("Versadelivery <fgversadelivery@gmail.com>")
    end
  end
end
