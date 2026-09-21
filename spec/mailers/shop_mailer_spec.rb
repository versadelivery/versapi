require "rails_helper"

RSpec.describe ShopMailer, type: :mailer do
  describe "#new_registration" do
    let(:shop) { create(:shop, name: "Pizza Palace") }
    let(:owner) { create(:user, shop: shop, role: :owner, email: "owner@pizzapalace.com") }
    let(:super_admin) { create(:super_admin, email: "admin@versa.com") }
    let(:mail) { described_class.new_registration(shop, super_admin) }

    before { owner }

    it "notifies the super admin about the new shop" do
      expect(mail.to).to eq([ "admin@versa.com" ])
      expect(mail.subject).to eq("Nova loja cadastrada - Versadelivery")
      expect(mail.body.encoded).to include("Pizza Palace")
    end
  end

  describe "#approved" do
    let(:shop) { create(:shop, name: "Pizza Palace") }
    let(:owner) { create(:user, shop: shop, role: :owner, email: "owner@pizzapalace.com") }
    let(:mail) { described_class.approved(shop) }

    before { owner }

    it "renders the subject" do
      expect(mail.subject).to eq("Sua loja foi aprovada! - Versadelivery")
    end

    it "sends to the shop owner's email" do
      expect(mail.to).to eq([ "owner@pizzapalace.com" ])
    end

    it "sends from the default address" do
      expect(mail.from).to eq([ "fgversadelivery@gmail.com" ])
    end

    it "renders the body" do
      expect(mail.body.encoded).to be_present
    end
  end
end
