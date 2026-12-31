require "rails_helper"
require Rails.root.join("db/migrate/20261107000000_normalize_customer_cellphones")

RSpec.describe NormalizeCustomerCellphones do
  let(:shop) { create(:shop, approved: true) }

  # insere direto, como estava no banco antes da regra de normalização existir
  def raw_customer(attrs)
    now = Time.current
    id = Customer.insert_all!([ { name: "Cliente", password_digest: "x", group_id: shop.group_id, created_at: now, updated_at: now, blocked: false }.merge(attrs) ], returning: %w[id]).rows.first.first
    Customer.find(id)
  end

  def migrate
    migration = described_class.new
    migration.verbose = false if migration.respond_to?(:verbose=)
    migration.up
  end

  it "turns masked phones into digits" do
    customer = raw_customer(email: "a@example.com", cellphone: "(85) 99200-4377")

    migrate

    expect(customer.reload.cellphone).to eq("85992004377")
  end

  it "merges the site registration (masked) with the phone-only one into a single customer" do
    account = raw_customer(email: "almeida@example.com", cellphone: "85 99200-4377", name: "Almeida", created_at: 2.days.ago)
    phone_only = raw_customer(email: "85992004377@temp.com", cellphone: "85992004377", name: "Almeida G.", created_at: 1.day.ago)
    order = create(:order, shop: shop, customer: phone_only)
    address = CustomerAddress.create!(customer: phone_only, shop: shop, address: "Rua A", number: "10", is_default: true)

    expect { migrate }.to change(Customer, :count).by(-1)

    expect(Customer.find_by(id: phone_only.id)).to be_nil
    expect(account.reload).to have_attributes(cellphone: "85992004377", email: "almeida@example.com")
    expect(order.reload.customer_id).to eq(account.id)
    expect(address.reload).to have_attributes(customer_id: account.id, is_default: false)
  end

  it "keeps the customer blocked when any duplicate was blocked" do
    keeper = raw_customer(email: "a@example.com", cellphone: "85 99200-4377", created_at: 2.days.ago)
    raw_customer(email: "85992004377@temp.com", cellphone: "85992004377", blocked: true)

    migrate

    expect(keeper.reload.blocked).to be true
  end

  it "does not touch customers whose phones are already clean and different" do
    one = raw_customer(email: "a@example.com", cellphone: "85992004377")
    two = raw_customer(email: "b@example.com", cellphone: "11999990001")

    expect { migrate }.not_to change(Customer, :count)

    expect([ one.reload.cellphone, two.reload.cellphone ]).to eq(%w[85992004377 11999990001])
  end
end
