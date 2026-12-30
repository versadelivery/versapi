require "rails_helper"

RSpec.describe CatalogItems::Interactors::Duplicate do
  include ActiveJob::TestHelper

  let(:shop) { create(:shop) }
  let(:catalog_group) { create(:catalog_group, shop: shop) }
  let(:catalog_item) { create(:catalog_item, catalog_group: catalog_group, name: "Original Item") }

  describe "#call" do
    subject(:service) { described_class.call(catalog_item: catalog_item) }

    it "creates a new catalog item" do
      catalog_item # ensure created
      expect { service }.to change(CatalogItem, :count).by(1)
      expect(service.success?).to be true
    end

    it "names the duplicate with (Cópia) suffix" do
      expect(service.duplicated_item.name).to eq("Original Item (Cópia)")
    end

    it "sets the duplicate as inactive" do
      expect(service.duplicated_item.active).to be false
    end

    it "keeps barcode and scale_code and marks both items as shared_code" do
      catalog_item.update!(item_type: :weight_per_kg, barcode: "7908412514920", scale_code: 45)

      expect(service.success?).to be true
      expect(service.duplicated_item.barcode).to eq("7908412514920")
      expect(service.duplicated_item.scale_code).to eq(45)
      expect(service.duplicated_item.shared_code).to be true
      expect(catalog_item.reload.shared_code).to be true
    end

    it "starts the shared-code copy with no weekdays so the calendar stays disjoint" do
      catalog_item.update!(item_type: :weight_per_kg, min_weight: 1, max_weight: 5, measure_interval: 0.5, barcode: "7908412514920")

      copy = service.duplicated_item
      expect(CatalogItem::WEEKDAY_COLUMNS.map { |col| copy[col] }).to all(be false)
      expect(catalog_item.reload.sunday_active).to be true
    end

    it "creates a second copy with numbered suffix" do
      described_class.call(catalog_item: catalog_item) # first copy
      second_service = described_class.call(catalog_item: catalog_item)
      expect(second_service.duplicated_item.name).to eq("Original Item (Cópia 2)")
    end

    context "when catalog_item has extras" do
      let!(:extra) { CatalogItemExtra.create!(catalog_item: catalog_item, name: "Extra Bacon", price: 3.0) }

      it "duplicates the extras" do
        service
        duplicated = service.duplicated_item
        expect(duplicated.catalog_item_extras.count).to eq(1)
        expect(duplicated.catalog_item_extras.first.name).to eq("Extra Bacon")
      end
    end

    context "when catalog_item has prepare methods" do
      let!(:method) { CatalogItemPrepareMethod.create!(catalog_item: catalog_item, name: "Bem passado") }

      it "duplicates the prepare methods" do
        service
        duplicated = service.duplicated_item
        expect(duplicated.catalog_item_prepare_methods.count).to eq(1)
        expect(duplicated.catalog_item_prepare_methods.first.name).to eq("Bem passado")
      end
    end

    context "when catalog_item has steps with options" do
      let!(:step) { create(:catalog_item_step, catalog_item: catalog_item, name: "Tamanho") }
      let!(:option) { create(:catalog_item_step_option, catalog_item_step: step, name: "Grande") }

      it "duplicates the steps" do
        service
        duplicated = service.duplicated_item
        expect(duplicated.catalog_item_steps.count).to eq(1)
      end

      it "duplicates the step options" do
        service
        duplicated = service.duplicated_item
        new_step = duplicated.catalog_item_steps.first
        expect(new_step.catalog_item_step_options.count).to eq(1)
        expect(new_step.catalog_item_step_options.first.name).to eq("Grande")
      end

      it "keeps the option photo and the flag, even after the original is destroyed" do
        catalog_item.update!(step_images_enabled: true)
        option.image.attach(io: File.open(Rails.root.join("spec/fixtures/files/test_image.jpg")), filename: "foto.jpg", content_type: "image/jpeg")

        copy = service.duplicated_item
        perform_enqueued_jobs { CatalogItem.find(catalog_item.id).destroy! }

        expect(copy.reload.step_images_enabled).to be true
        blob = copy.catalog_item_steps.first.catalog_item_step_options.first.image.blob
        expect(blob.service.exist?(blob.key)).to be true
      end
    end

    context "when catalog_item has linked shared complement groups" do
      let!(:complement_group) { shop.catalog_complement_groups.create!(name: "Bordas") }

      before do
        catalog_item.catalog_complement_groups << complement_group
      end

      it "keeps the linked complement groups on the duplicated item" do
        expect(service).to be_success
        expect(service.duplicated_item.catalog_complement_group_ids).to eq([ complement_group.id ])
      end
    end

    context "when catalog_item has free delivery for selected neighborhoods" do
      let!(:config) { shop.create_shop_delivery_config!(delivery_fee_kind: :per_neighborhood, amount: 5.0) }
      let!(:centro) { config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 3.0) }

      before do
        catalog_item.update!(
          free_delivery_enabled: true,
          free_delivery_scope: :selected_neighborhoods,
          free_delivery_neighborhood_ids: [ centro.id ]
        )
      end

      it "copies the selected neighborhoods to the duplicate" do
        expect(service).to be_success
        duplicated = service.duplicated_item
        expect(duplicated.free_delivery_enabled).to be true
        expect(duplicated.free_delivery_scope).to eq("selected_neighborhoods")
        expect(duplicated.free_delivery_neighborhood_ids).to eq([ centro.id ])
      end
    end

    context "when duplication fails due to validation error" do
      before do
        allow_any_instance_of(CatalogItem).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(catalog_item))
      end

      it "fails with error" do
        expect(service.success?).to be false
        expect(service.error).to be_present
      end
    end
  end
end
