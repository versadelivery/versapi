require "rails_helper"

RSpec.describe CatalogCategory, type: :model do
  let(:category) { create(:catalog_category) }

  it "is available every day and active by default" do
    expect(category.active).to be true
    CatalogCategory::DAY_KEYS.each { |day| expect(category.public_send("#{day}_active")).to be true }
  end

  describe "#available_on?" do
    it "is available only on the enabled weekdays" do
      category.update!(sunday_active: false, monday_active: false, tuesday_active: false, wednesday_active: false,
                       thursday_active: false, friday_active: false, saturday_active: true)

      saturday = Time.zone.local(2026, 10, 3, 12)
      sunday = Time.zone.local(2026, 10, 4, 12)

      expect(category.available_on?(saturday)).to be true
      expect(category.available_on?(sunday)).to be false
    end

    it "is never available when inactive" do
      category.update!(active: false)
      expect(category.available_on?(Time.zone.local(2026, 10, 3, 12))).to be false
    end
  end

  describe "#available_days_label" do
    it "lists the enabled days in Portuguese" do
      category.update!(sunday_active: false, monday_active: false, tuesday_active: false, wednesday_active: false,
                       thursday_active: false, friday_active: false)
      expect(category.available_days_label).to eq("sábado")
    end

    it "joins several days" do
      category.update!(sunday_active: false, monday_active: false, tuesday_active: false, thursday_active: false, friday_active: false)
      expect(category.available_days_label).to eq("quarta-feira e sábado")
    end
  end

  it "validates that at least one weekday stays enabled" do
    category.assign_attributes(CatalogCategory::DAY_KEYS.to_h { |day| [ "#{day}_active", false ] })
    expect(category).not_to be_valid
    expect(category.errors[:base]).to include("Selecione pelo menos um dia da semana")
  end
end
