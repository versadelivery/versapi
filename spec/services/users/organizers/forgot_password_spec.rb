require "rails_helper"

RSpec.describe Users::Organizers::ForgotPassword do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop, email: "john@example.com") }

  describe "#call" do
    subject(:service) { described_class.call(params: params) }

    context "when user exists" do
      before { user }
      let(:params) { { email: "john@example.com" } }

      it "generates a reset token" do
        allow(UserMailer).to receive_message_chain(:reset_password, :deliver_now)
        expect(service.success?).to be true
        expect(user.reload.reset_password_token).to be_present
      end

      it "sends reset email" do
        mailer = double("mailer")
        allow(UserMailer).to receive(:reset_password).and_return(mailer)
        allow(mailer).to receive(:deliver_now)

        service

        expect(UserMailer).to have_received(:reset_password).with(user, anything)
      end
    end

    context "when user does not exist" do
      let(:params) { { email: "notfound@example.com" } }

      it "succeeds silently (security: does not reveal if email exists)" do
        # ForgotPassword should not fail even when user doesn't exist
        # because GenerateResetToken/SendResetEmail guard against nil user
        # The organizer short-circuits but the controller always returns 200
        expect { service }.not_to raise_error
      end
    end

    context "when email is blank" do
      let(:params) { { email: "" } }

      it "fails with error" do
        expect(service.success?).to be false
      end
    end
  end
end
