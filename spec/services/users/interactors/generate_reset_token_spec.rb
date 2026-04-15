require "rails_helper"

RSpec.describe Users::Interactors::GenerateResetToken do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop) }

  describe "#call" do
    subject(:service) { described_class.call(user: user) }

    context "when user is present" do
      it "generates a reset token and saves it" do
        expect(service.success?).to be true
        expect(service.token).to be_present
        expect(user.reload.reset_password_token).to eq(service.token)
        expect(user.reload.reset_password_sent_at).to be_present
      end

      it "generates a url-safe token" do
        service
        expect(service.token).to match(/\A[A-Za-z0-9\-_]+\z/)
      end
    end

    context "when user is nil" do
      subject(:service) { described_class.call(user: nil) }

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
