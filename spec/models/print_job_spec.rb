require "rails_helper"

RSpec.describe PrintJob, type: :model do
  subject(:print_job) { build(:print_job) }

  it { is_expected.to be_valid }

  it "rejects an unsupported receipt mode" do
    print_job.receipt_mode = "unknown"
    expect(print_job).not_to be_valid
  end
end
