require "rails_helper"

RSpec.describe "Sentry registration regressions" do
  before { allow(Sentry).to receive(:capture_exception) }

  it "rejects a duplicate group without recording an application exception" do
    group = create(:catalog_group)
    result = CatalogGroups::Interactors::Create.call(shop: group.shop, params: { name: group.name })
    expect(result).to be_failure
    expect(result.error).to include("already been taken")
    expect(group.shop.catalog_groups.count).to eq(1)
    expect(Sentry).not_to have_received(:capture_exception)
  end

  it "rolls back a new shop when the owner's email is already registered" do
    owner = create(:user)
    result = nil
    expect do
      result = Shops::Organizers::Create.call(
        shop_params: { name: "Rollback test shop", cellphone: "(85) 99999-4321", address_street: "Rua A", address_number: "1", address_neighborhood: "Centro", address_city: "Itapajé", address_state: "CE" },
        user_params: { name: "Owner", email: owner.email, password: "password123" }
      )
    end.not_to change(Shop, :count)
    expect(result).to be_failure
    expect(result.code).to eq("OWNER_EMAIL_TAKEN")
    expect(Sentry).not_to have_received(:capture_exception)
  end

  it "rejects duplicate shop details without recording an application exception" do
    shop = create(:shop)
    result = Shops::Interactors::Create.call(shop_params: { name: shop.name, cellphone: shop.cellphone })
    expect(result).to be_failure
    expect(Sentry).not_to have_received(:capture_exception)
  end

  it "still reports unexpected database failures" do
    allow(Shop).to receive(:create!).and_raise(ActiveRecord::ConnectionNotEstablished, "unavailable")
    expect(Shops::Interactors::Create.call(shop_params: {})).to be_failure
    expect(Sentry).to have_received(:capture_exception).with(instance_of(ActiveRecord::ConnectionNotEstablished))
  end

  it "loads and serializes complement groups and their options" do
    shop = create(:shop)
    group = shop.catalog_complement_groups.create!(name: "Extras")
    group.catalog_complement_options.create!(name: "Cheese", price: 3.5)
    result = CatalogComplementGroupSerializer.new(shop.catalog_complement_groups).serializable_hash
    expect(result[:data].first[:attributes][:options].first).to include(name: "Cheese", price: 3.5)
  end
end
