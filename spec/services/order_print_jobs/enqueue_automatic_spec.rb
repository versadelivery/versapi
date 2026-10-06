require "rails_helper"

RSpec.describe OrderPrintJobs::EnqueueAutomatic do
  let(:shop) { create(:shop) }
  let(:order) { create(:order, shop: shop) }

  it "queues only enabled automatic receipt modes" do
    create(:shop_printer_config, shop: shop, summary_automation: "automatic", complete_automation: "manual")

    expect { described_class.call(order) }.to change(PrintJob, :count).by(1)
    expect(PrintJob.last).to have_attributes(receipt_mode: "summary", source: "automatic", order: order)
  end

  it "does not duplicate an automatic receipt" do
    create(:shop_printer_config, shop: shop, summary_automation: "automatic", complete_enabled: false)
    2.times { described_class.call(order) }

    expect(PrintJob.where(order: order, receipt_mode: "summary").count).to eq(1)
  end

  it "queues a receipt only when the configured status trigger is reached" do
    create(:shop_printer_config, shop: shop, summary_automation: "automatic", summary_trigger: "in_preparation", complete_enabled: false)

    expect { described_class.call(order, trigger: "accepted") }.not_to change(PrintJob, :count)
    expect { described_class.call(order, trigger: "in_preparation") }.to change(PrintJob, :count).by(1)
  end
end
