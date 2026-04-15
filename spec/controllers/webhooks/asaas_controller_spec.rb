require "rails_helper"

RSpec.describe Webhooks::AsaasController, type: :controller do
  describe "POST #receive" do
    let(:valid_token) { "test-webhook-token" }
    let(:payment_params) do
      {
        event: "PAYMENT_CONFIRMED",
        payment: { id: "pay_123abc" }
      }
    end

    before do
      stub_const("ENV", ENV.to_h.merge("ASAAS_WEBHOOK_TOKEN" => valid_token))
      allow(Billing::ProcessWebhookJob).to receive(:perform_later)
    end

    context "when token is valid" do
      before { request.headers["asaas-access-token"] = valid_token }

      it "returns 200 ok" do
        post :receive, params: payment_params
        expect(response).to have_http_status(:ok)
      end

      it "creates an AsaasWebhookLog" do
        expect {
          post :receive, params: payment_params
        }.to change(AsaasWebhookLog, :count).by(1)
      end

      it "enqueues Billing::ProcessWebhookJob" do
        post :receive, params: payment_params
        log = AsaasWebhookLog.last
        expect(Billing::ProcessWebhookJob).to have_received(:perform_later).with(log.id)
      end

      it "stores event_type and asaas_payment_id" do
        post :receive, params: payment_params
        log = AsaasWebhookLog.last
        expect(log.event_type).to eq("PAYMENT_CONFIRMED")
        expect(log.asaas_payment_id).to eq("pay_123abc")
      end

      it "handles different event types" do
        post :receive, params: { event: "PAYMENT_OVERDUE", payment: { id: "pay_456" } }
        log = AsaasWebhookLog.last
        expect(log.event_type).to eq("PAYMENT_OVERDUE")
      end
    end

    context "when token is invalid" do
      before { request.headers["asaas-access-token"] = "wrong-token" }

      it "returns 401 unauthorized" do
        post :receive, params: payment_params
        expect(response).to have_http_status(:unauthorized)
      end

      it "does not create an AsaasWebhookLog" do
        expect {
          post :receive, params: payment_params
        }.not_to change(AsaasWebhookLog, :count)
      end
    end

    context "when no token is configured in ENV" do
      before do
        stub_const("ENV", ENV.to_h.merge("ASAAS_WEBHOOK_TOKEN" => nil))
        request.headers["asaas-access-token"] = nil
      end

      it "allows the request through (no expected token)" do
        post :receive, params: payment_params
        expect(response).to have_http_status(:ok)
      end
    end

    context "when an error occurs during processing" do
      before do
        request.headers["asaas-access-token"] = valid_token
        allow(AsaasWebhookLog).to receive(:create!).and_raise(StandardError, "DB error")
      end

      it "returns 422 unprocessable_entity" do
        post :receive, params: payment_params
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe "POST #receive_order" do
    let(:shop) { create(:shop) }
    let(:payment_config) do
      shop.create_shop_payment_config!(
        asaas_webhook_token: "shop-token-123",
        cash_adjustment_value: 0,
        debit_adjustment_value: 0,
        credit_adjustment_value: 0,
        manual_pix_adjustment_value: 0,
        asaas_pix_adjustment_value: 0,
        service_fee_percentage: 0,
        asaas_pix_expiration_minutes: 30
      )
    end

    let(:order_params) do
      {
        shop_id: shop.id,
        event: "PAYMENT_CONFIRMED",
        payment: { id: "pay_order_abc" }
      }
    end

    before do
      payment_config
      allow(Orders::ProcessAsaasWebhookJob).to receive(:perform_later)
    end

    context "when shop exists and token matches" do
      before { request.headers["asaas-access-token"] = "shop-token-123" }

      it "returns 200 ok" do
        post :receive_order, params: order_params
        expect(response).to have_http_status(:ok)
      end

      it "enqueues Orders::ProcessAsaasWebhookJob" do
        post :receive_order, params: order_params
        expect(Orders::ProcessAsaasWebhookJob).to have_received(:perform_later).with(
          shop.id.to_s,
          "PAYMENT_CONFIRMED",
          "pay_order_abc",
          anything
        )
      end
    end

    context "when shop does not exist" do
      it "returns 404 not_found" do
        request.headers["asaas-access-token"] = "shop-token-123"
        post :receive_order, params: { shop_id: 99999, event: "PAYMENT_CONFIRMED", payment: { id: "pay_x" } }
        expect(response).to have_http_status(:not_found)
      end
    end

    context "when shop has no webhook token configured" do
      let(:shop_no_token) { create(:shop) }

      before do
        shop_no_token.create_shop_payment_config!(
          asaas_webhook_token: nil,
          cash_adjustment_value: 0,
          debit_adjustment_value: 0,
          credit_adjustment_value: 0,
          manual_pix_adjustment_value: 0,
          asaas_pix_adjustment_value: 0,
          service_fee_percentage: 0,
          asaas_pix_expiration_minutes: 30
        )
        request.headers["asaas-access-token"] = "any-token"
      end

      it "returns 401 unauthorized" do
        post :receive_order, params: { shop_id: shop_no_token.id, event: "PAYMENT_CONFIRMED", payment: { id: "pay_x" } }
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "when token does not match" do
      before { request.headers["asaas-access-token"] = "wrong-token" }

      it "returns 401 unauthorized" do
        post :receive_order, params: order_params
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "when an error occurs" do
      before do
        request.headers["asaas-access-token"] = "shop-token-123"
        allow(Orders::ProcessAsaasWebhookJob).to receive(:perform_later).and_raise(StandardError, "Job error")
      end

      it "returns 422 unprocessable_entity" do
        post :receive_order, params: order_params
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end
end
