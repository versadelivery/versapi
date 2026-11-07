require "rails_helper"

RSpec.describe Customer, type: :model do
  describe "cellphone" do
    it "is stored with digits only, whatever the form that registered it" do
      customer = create(:customer, cellphone: "(85) 99200-4377")

      expect(customer.reload.cellphone).to eq("85992004377")
    end

    it "treats the masked and the digits-only phone as the same one (no second registration)" do
      create(:customer, cellphone: "85 99200-4377")

      other = build(:customer, cellphone: "85992004377")

      expect(other).not_to be_valid
      expect(other.errors[:cellphone]).to be_present
    end

    it "keeps the presence rule when the phone has no digits" do
      expect(build(:customer, cellphone: "abc")).not_to be_valid
    end
  end

  describe "#temp_email?" do
    it "flags customers created only from the phone" do
      expect(build(:customer, email: "85992004377@temp.com")).to be_temp_email
      expect(build(:customer, email: "maria@example.com")).not_to be_temp_email
    end
  end
end
