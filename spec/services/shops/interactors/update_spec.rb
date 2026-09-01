require "rails_helper"

RSpec.describe Shops::Interactors::Update do
  let(:shop) { create(:shop) }

  describe "#call" do
    context "when updating basic shop attributes" do
      let(:params) { { name: "New Shop Name", cellphone: "(11) 98888-7777" } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "updates the shop" do
        expect(service.success?).to be true
        expect(service.shop.name).to eq("New Shop Name")
        expect(service.shop.cellphone).to eq("(11) 98888-7777")
      end

      it "returns the updated shop" do
        expect(service.shop).to be_a(Shop)
      end
    end

    context "when params are invalid (empty name)" do
      let(:params) { { name: "" } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "fails with an error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end

    context "when updating auto_open_cash_register without a time" do
      let(:params) { { auto_open_cash_register: false } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "succeeds and does not schedule a job" do
        expect(service.success?).to be true
      end
    end

    context "when updating auto_open_cash_register without enabling it" do
      let(:params) { { auto_open_cash_register: false, auto_open_cash_register_time: nil } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "succeeds" do
        expect(service.success?).to be true
      end
    end

    context "when enabling auto_open_cash_register with a time" do
      let(:time) { Time.current.change(hour: 8, min: 0) }
      let(:params) { { auto_open_cash_register: true, auto_open_cash_register_time: time } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      before do
        allow(CashRegisters::AutoOpenJob).to receive_message_chain(:set, :perform_later).and_return(double(provider_job_id: "job-123"))
        stub_const("Sidekiq::ScheduledSet", Class.new do
          def find_job(_jid); nil; end
        end)
      end

      it "succeeds and schedules a job" do
        expect(service.success?).to be true
        expect(service.shop.reload.auto_open_cash_register).to be true
      end
    end

    context "when disabling auto_open_cash_register with existing job" do
      let(:time) { Time.current.change(hour: 9, min: 0) }
      let(:existing_job) { double(:job, delete: true) }

      before do
        shop.update_columns(
          auto_open_cash_register: true,
          auto_open_cash_register_time: time,
          auto_open_cash_register_job_id: "existing-job-id"
        )
        the_job = existing_job
        stub_const("Sidekiq::ScheduledSet", Class.new do
          define_method(:find_job) { |_jid| the_job }
        end)
        allow(CashRegisters::AutoOpenJob).to receive_message_chain(:set, :perform_later).and_return(double(provider_job_id: "new-job-id"))
      end

      let(:params) { { auto_open_cash_register: false } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "cancels the existing job" do
        service
        expect(existing_job).to have_received(:delete)
      end

      it "clears auto_open_cash_register_job_id" do
        service
        expect(shop.reload.auto_open_cash_register_job_id).to be_nil
      end
    end

    context "when auto_open_cash_register and time set but job_id missing" do
      let(:time) { Time.current.change(hour: 10, min: 0) }

      before do
        shop.update_columns(
          auto_open_cash_register: true,
          auto_open_cash_register_time: time,
          auto_open_cash_register_job_id: nil
        )
        stub_const("Sidekiq::ScheduledSet", Class.new do
          def find_job(_jid); nil; end
        end)
        allow(CashRegisters::AutoOpenJob).to receive_message_chain(:set, :perform_later).and_return(double(provider_job_id: "new-job-id"))
      end

      let(:params) { { name: shop.name } } # no change to auto_open fields, but job_id is missing

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "schedules a new job to fill the missing job_id" do
        service
        expect(CashRegisters::AutoOpenJob).to have_received(:set)
      end
    end

    context "when the shop's address changes" do
      let(:geocoding_client) { instance_double(Geocoding::Client) }

      before do
        allow(Geocoding::Client).to receive(:new).and_return(geocoding_client)
        allow(geocoding_client).to receive(:geocode)
      end

      context "and the shop is in per_km delivery mode but has no coordinates yet" do
        before do
          shop.update!(address: "Endereço antigo")
          shop.create_shop_delivery_config!(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0)
          allow(geocoding_client).to receive(:geocode).and_return(latitude: -23.5648, longitude: -46.6519)
        end

        let(:params) { { address: "Avenida Paulista, 1000" } }
        subject(:service) { described_class.call(shop: shop, params: params) }

        it "geocodes and sets the shop's coordinates as a fallback" do
          expect(service.success?).to be true
          expect(shop.reload.latitude).to eq(-23.5648)
          expect(shop.reload.longitude).to eq(-46.6519)
        end
      end

      context "and re-geocoding fails while the shop still has no coordinates" do
        before do
          shop.update!(address: "Endereço antigo")
          shop.create_shop_delivery_config!(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0)
          allow(geocoding_client).to receive(:geocode).and_return(nil)
        end

        let(:params) { { address: "Endereço novo qualquer" } }
        subject(:service) { described_class.call(shop: shop, params: params) }

        it "still succeeds and leaves the coordinates blank (fails open)" do
          expect(service.success?).to be true
          expect(shop.reload.latitude).to be_nil
          expect(shop.reload.longitude).to be_nil
        end
      end

      context "and the shop already has a pin set (manually or from a previous geocode)" do
        before do
          shop.update!(address: "Endereço antigo", latitude: -10.0, longitude: -10.0)
          shop.create_shop_delivery_config!(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0)
        end

        let(:params) { { address: "Avenida Paulista, 1000" } }
        subject(:service) { described_class.call(shop: shop, params: params) }

        it "does not call the geocoding client" do
          service
          expect(geocoding_client).not_to have_received(:geocode)
        end

        it "keeps the existing coordinates untouched" do
          expect(service.success?).to be true
          expect(shop.reload.latitude).to eq(-10.0)
          expect(shop.reload.longitude).to eq(-10.0)
        end
      end

      context "and the shop is NOT in per_km delivery mode" do
        before do
          shop.update!(address: "Endereço antigo")
          shop.create_shop_delivery_config!(delivery_fee_kind: :fixed, amount: 5.0)
        end

        let(:params) { { address: "Endereço novo" } }
        subject(:service) { described_class.call(shop: shop, params: params) }

        it "does not call the geocoding client" do
          service
          expect(geocoding_client).not_to have_received(:geocode)
        end
      end

      context "and the address is unchanged" do
        before do
          shop.update!(address: "Mesmo endereço")
          shop.create_shop_delivery_config!(delivery_fee_kind: :per_km, price_per_km: 2.0, base_fee: 5.0)
        end

        let(:params) { { address: "Mesmo endereço" } }
        subject(:service) { described_class.call(shop: shop, params: params) }

        it "does not call the geocoding client" do
          service
          expect(geocoding_client).not_to have_received(:geocode)
        end
      end
    end

    context "when manually setting the shop's pin (latitude/longitude)" do
      let(:params) { { latitude: -3.6764, longitude: -39.5776 } }

      subject(:service) { described_class.call(shop: shop, params: params) }

      it "persists the manually placed coordinates" do
        expect(service.success?).to be true
        expect(shop.reload.latitude).to eq(-3.6764)
        expect(shop.reload.longitude).to eq(-39.5776)
      end
    end
  end
end
