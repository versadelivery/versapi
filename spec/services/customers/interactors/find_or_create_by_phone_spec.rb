require "rails_helper"

RSpec.describe Customers::Interactors::FindOrCreateByPhone do
  let(:shop) { create(:shop, approved: true) }

  def call(**args)
    described_class.call(**args).customer
  end

  it "creates the customer from phone and name with digits only" do
    customer = call(phone: "(85) 99200-4377", name: "Almeida Guerra", shop: shop)

    expect(customer).to have_attributes(cellphone: "85992004377", name: "Almeida Guerra", created_by_shop_id: shop.id)
    expect(customer).to be_temp_email
  end

  it "finds the same registration whatever the phone format (site mask, PDV digits)" do
    created = call(phone: "85992004377", name: "Maria")

    expect(call(phone: "85 99200-4377", name: "Maria")).to eq(created)
    expect(call(phone: "(85) 99200-4377", name: nil)).to eq(created)
    expect(Customer.count).to eq(1)
  end

  it "reuses a registered account instead of creating another" do
    account = create(:customer, cellphone: "85992004377", email: "maria@example.com")

    expect(call(phone: "(85) 99200-4377", name: "Outro Nome")).to eq(account)
    expect(account.reload.name).not_to eq("Outro Nome")
  end

  it "returns nothing when there is no customer and no name to create one" do
    expect(call(phone: "85992004377", name: nil)).to be_nil
    expect(Customer.count).to eq(0)
  end

  it "ignores a blank phone" do
    expect(call(phone: "", name: "Maria")).to be_nil
  end

  it "fills in the name of a customer that had none" do
    account = create(:customer, cellphone: "85992004377")
    account.update_column(:name, "")

    call(phone: "85992004377", name: "Maria")

    expect(account.reload.name).to eq("Maria")
  end
end
