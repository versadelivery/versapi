require "rails_helper"

RSpec.describe UserMailer, type: :mailer do
  describe "#reset_password" do
    let(:shop) { create(:shop) }
    let(:user) { create(:user, shop: shop, email: "user@example.com") }
    let(:token) { "reset_token_abc123" }
    let(:mail) { described_class.reset_password(user, token) }

    it "renders the subject" do
      expect(mail.subject).to eq("Recuperação de senha - Versa Delivery")
    end

    it "sends to the user's email" do
      expect(mail.to).to eq([ "user@example.com" ])
    end

    it "sends from the default address" do
      expect(mail.from).to eq([ "fgversadelivery@gmail.com" ])
    end

    it "includes the reset token in the body" do
      expect(mail.body.encoded).to include(token)
    end

    it "includes a reset URL in the body" do
      expect(mail.body.encoded).to include("reset-password")
    end
  end
end
