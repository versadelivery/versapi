require "rails_helper"

RSpec.describe Webhooks::NfeIoController, type: :controller do
  include ActiveJob::TestHelper

  before { ActiveJob::Base.queue_adapter = :test }
  after  { ActiveJob::Base.queue_adapter = :sidekiq }

  let(:shop)  { create(:shop) }
  let(:order) { create(:order, shop: shop) }
  let(:note)  { create(:fiscal_note, :processing, shop: shop, order: order) }

  describe "POST #receive" do
    context "when NFEIO_WEBHOOK_SECRET is not set (default in test)" do
      it "returns 200 when note is found" do
        post :receive, params: { id: note.provider_id }, as: :json
        expect(response).to have_http_status(:ok)
      end

      it "enqueues SyncFiscalNoteJob when note exists" do
        expect {
          post :receive, params: { id: note.provider_id }, as: :json
        }.to have_enqueued_job(Fiscal::SyncFiscalNoteJob).with(note.id)
      end

      it "returns 200 and does nothing when note not found" do
        expect {
          post :receive, params: { id: "unknown_id" }, as: :json
        }.not_to have_enqueued_job(Fiscal::SyncFiscalNoteJob)
        expect(response).to have_http_status(:ok)
      end
    end

    context "when NFEIO_WEBHOOK_SECRET is set" do
      let(:secret) { "my_hmac_secret" }

      around do |example|
        original = ENV["NFEIO_WEBHOOK_SECRET"]
        ENV["NFEIO_WEBHOOK_SECRET"] = secret
        example.run
      ensure
        ENV["NFEIO_WEBHOOK_SECRET"] = original
      end

      def signature_for(body)
        "sha256=#{OpenSSL::HMAC.hexdigest('sha256', secret, body)}"
      end

      it "returns 401 with invalid signature" do
        request.headers["X-Hub-Signature"] = "sha256=invalidsig"
        post :receive, params: { id: note.provider_id }, as: :json
        expect(response).to have_http_status(:unauthorized)
      end

      it "returns 401 with missing signature" do
        post :receive, params: { id: note.provider_id }, as: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
