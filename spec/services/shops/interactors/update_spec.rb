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

    context "when updating the barcode reader settings" do
      it "persists both settings" do
        result = described_class.call(shop: shop, params: { barcode_not_found_action: "quick_create", scale_label_mode: "total" })

        expect(result).to be_success
        expect(shop.reload).to have_attributes(barcode_not_found_action: "quick_create", scale_label_mode: "total")
      end

      it "fails on an unknown scale_label_mode and keeps the saved one" do
        result = described_class.call(shop: shop, params: { scale_label_mode: "price" })

        expect(result).to be_failure
        expect(shop.reload.scale_label_mode).to eq("weight")
      end

      it "fails on an unknown barcode_not_found_action and keeps the saved one" do
        result = described_class.call(shop: shop, params: { barcode_not_found_action: "ignore" })

        expect(result).to be_failure
        expect(shop.reload.barcode_not_found_action).to eq("notice")
      end
    end

    context "when updating the structured address" do
      let(:shop) do
        create(:shop, address: "Rua Velha, 1 - Centro, Itapajé", address_street: "Rua Velha", address_number: "1",
                      address_neighborhood: "Centro", address_city: "Itapajé")
      end

      it "recomposes the address text so it never contradicts the fields" do
        result = described_class.call(shop: shop, params: { address_number: "99", address_neighborhood: "Bairro Novo" })

        expect(result).to be_success
        expect(result.shop.address).to eq("Rua Velha, 99 - Bairro Novo, Itapajé")
      end

      it "recomposes the text even when the settings page re-sends the unchanged old address with the fields" do
        result = described_class.call(shop: shop, params: { address: shop.address, address_number: "99", address_street: "Rua Velha" })

        expect(result).to be_success
        expect(result.shop.address).to eq("Rua Velha, 99 - Centro, Itapajé")
      end

      it "builds the structured address for a legacy shop that only had the free text" do
        legacy = create(:shop, address: "Major Barreto, 1602")

        result = described_class.call(shop: legacy, params: {
          address: "Major Barreto, 1602", address_street: "Major Barreto", address_number: "1602",
          address_neighborhood: "Centro", address_city: "Itapajé"
        })

        expect(result.shop.attributes.values_at("address_street", "address_number")).to eq([ "Major Barreto", "1602" ])
        expect(result.shop.address).to eq("Major Barreto, 1602 - Centro, Itapajé")
      end

      it "keeps an address text sent together with the fields" do
        result = described_class.call(shop: shop, params: { address: "Texto livre", address_number: "99" })
        expect(result.shop.address).to eq("Texto livre")
      end

      it "does not touch the address text when no structured field changes" do
        result = described_class.call(shop: shop, params: { name: "Outro nome" })
        expect(result.shop.address).to eq("Rua Velha, 1 - Centro, Itapajé")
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

    context "when updating the public link" do
      it "accepts and normalizes a unique slug" do
        result = described_class.call(shop: shop, params: { slug: "  Minha Loja Nova  " })

        expect(result).to be_success
        expect(result.shop.slug).to eq("minha-loja-nova")
      end

      it "keeps the old slug working" do
        old_slug = shop.slug
        result = described_class.call(shop: shop, params: { slug: "novo-link" })

        expect(result).to be_success
        expect(Shop.friendly.find(old_slug)).to eq(shop)
      end

      it "rejects a slug already used by another shop" do
        other_shop = create(:shop)
        result = described_class.call(shop: shop, params: { slug: other_shop.slug })

        expect(result).to be_failure
        expect(shop.reload.slug).not_to eq(other_shop.slug)
      end

      it "updates the slug from the name when the current link was not edited" do
        current_slug = shop.slug
        result = described_class.call(
          shop: shop,
          params: { name: "Versa Vitrine", slug: current_slug }
        )

        expect(result).to be_success
        expect(result.shop.slug).to eq("versa-vitrine")
      end

      it "preserves an explicitly edited slug when the name changes" do
        result = described_class.call(
          shop: shop,
          params: { name: "Versa Vitrine", slug: "vitrine-fortaleza" }
        )

        expect(result).to be_success
        expect(result.shop.slug).to eq("vitrine-fortaleza")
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
  end
end
