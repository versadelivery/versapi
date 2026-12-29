require "rails_helper"

RSpec.describe OrderChannel, type: :channel do
  let(:shop) { create(:shop, approved: true) }
  let(:customer) { create(:customer) }
  let(:order) { create(:order, shop: shop, customer: customer) }

  it "o cliente dono assina" do
    stub_connection current_actor: customer

    subscribe id: order.id

    expect(subscription).to be_confirmed
  end

  it "usuário da loja com o mesmo id numérico não assina" do
    user = create(:user, shop: shop)
    order.update_columns(customer_id: customer.id)
    allow(user).to receive(:id).and_return(customer.id)
    stub_connection current_actor: user

    subscribe id: order.id

    expect(subscription).to be_rejected
  end
end
