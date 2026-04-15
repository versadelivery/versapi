require "rails_helper"

RSpec.describe PasswordsController, type: :controller do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop, email: "john@example.com", password: "password123") }

  describe "POST #forgot" do
    context "when user exists" do
      before { user }

      it "returns 200 always (security: does not reveal if email exists)" do
        allow(UserMailer).to receive_message_chain(:reset_password, :deliver_now)
        post :forgot, params: { email: "john@example.com" }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)["message"]).to be_present
      end

      it "generates reset token for the user" do
        allow(UserMailer).to receive_message_chain(:reset_password, :deliver_now)
        post :forgot, params: { email: "john@example.com" }
        expect(user.reload.reset_password_token).to be_present
      end
    end

    context "when user does not exist" do
      it "returns 200 regardless (security)" do
        post :forgot, params: { email: "notfound@example.com" }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)["message"]).to be_present
      end
    end
  end

  describe "POST #reset" do
    context "when token is valid and passwords match" do
      before do
        user.update!(
          reset_password_token: "valid_token",
          reset_password_sent_at: 30.minutes.ago
        )
      end

      it "resets the password and returns 200" do
        post :reset, params: {
          token: "valid_token",
          password: "newpassword",
          password_confirmation: "newpassword"
        }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)["message"]).to eq("Senha alterada com sucesso!")
      end
    end

    context "when token is invalid" do
      it "returns 422 with error" do
        post :reset, params: {
          token: "bad_token",
          password: "newpassword",
          password_confirmation: "newpassword"
        }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to be_present
      end
    end

    context "when passwords do not match" do
      before do
        user.update!(
          reset_password_token: "valid_token",
          reset_password_sent_at: 30.minutes.ago
        )
      end

      it "returns 422 with error" do
        post :reset, params: {
          token: "valid_token",
          password: "newpassword",
          password_confirmation: "different"
        }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)["error"]).to be_present
      end
    end
  end
end
