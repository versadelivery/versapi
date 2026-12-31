require "rails_helper"

module ChangeOrderTypeSetup
  extend ActiveSupport::Concern

  included do
    let(:shop) { create(:shop, approved: true) }
    let(:order) do
      create(:order, shop: shop, withdrawal: true, delivery_fee: 0, total_items_price: 50, total_price: 45,
                     pickup_adjustment_amount: -5)
    end
    let!(:line) { create(:order_item, order: order, quantity: 4, price: 10, total_price: 40) }
    let!(:other_line) { create(:order_item, order: order, quantity: 1, price: 10, total_price: 10) }
    let(:street) { { address: "Rua das Flores", number: "12", neighborhood: "Centro" } }
    let(:choose_neighborhood) { "Escolha o bairro de entrega do endereço antes de mudar para entrega" }
    let(:missing_street) { "Informe o endereço de entrega antes de mudar para entrega" }
  end

  def switch(withdrawal: false, **params)
    Orders::Organizers::Edit.call(order_id: order.id, shop_id: shop.id, params: { withdrawal: withdrawal, **params })
  end

  def delivery_config(kind, **attributes)
    create(:shop_delivery_config, kind, shop: shop, pickup_adjustment_type: :discount,
                                        pickup_value_type: :percentage, pickup_adjustment_value: 10, **attributes)
  end

  def expect_nothing_saved(result, message)
    expect(result).to be_failure
    expect(result.message).to eq(message)
    expect(order.reload).to have_attributes(withdrawal: true, delivery_fee: 0, total_price: 45)
    expect(OrderAddress.where(order_id: order.id)).to be_empty
    expect(order.order_items.count).to eq(2)
  end
end

RSpec.describe Orders::Interactors::ChangeOrderType do
  include ChangeOrderTypeSetup

  context "loja com taxa por bairro" do
    let!(:config) { delivery_config(:per_neighborhood) }
    let!(:district) { config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 7) }

    it "vira entrega com o endereço enviado, a taxa do bairro e sem ajuste de retirada (O1)" do
      result = switch(address: street.merge(complement: "Apto 2", reference: "Praça", shop_delivery_neighborhood_id: district.id))

      expect(result).to be_success
      expect(order.reload).to have_attributes(withdrawal: false, delivery_fee: 7, pickup_adjustment_amount: 0, total_price: 57)
      expect(order.order_address).to have_attributes(
        address: "Rua das Flores", number: "12", neighborhood: nil, complement: "Apto 2", reference: "Praça",
        shop_delivery_neighborhood_id: district.id, delivery_fee_kind: "per_neighborhood"
      )
    end

    it "recusa sem bairro, sem gravar nada (O2)" do
      expect_nothing_saved(switch(address: street), choose_neighborhood)
    end

    it "recusa bairro que não existe (O2)" do
      result = switch(address: street.merge(shop_delivery_neighborhood_id: 0))

      expect_nothing_saved(result, "Bairro não atendido pela loja")
    end

    it "recusa bairro de outra loja (O2)" do
      foreign = create(:shop_delivery_config, :per_neighborhood).shop_delivery_neighborhoods.create!(name: "Fora", amount: 1)

      result = switch(address: street.merge(shop_delivery_neighborhood_id: foreign.id))

      expect_nothing_saved(result, "Bairro não atendido pela loja")
    end

    it "recusa sem rua (O2)" do
      result = switch(address: { number: "12", shop_delivery_neighborhood_id: district.id })

      expect_nothing_saved(result, missing_street)
    end

    it "volta a ser entrega com o endereço gravado, mudando só o que veio (O5)" do
      order.update!(withdrawal: false, delivery_fee: 7, pickup_adjustment_amount: 0, total_price: 57)
      create(:order_address, order: order, address: "Rua A", number: "1", neighborhood: nil,
                             shop_delivery_neighborhood: district, delivery_fee_kind: :per_neighborhood)

      expect(switch(withdrawal: true)).to be_success
      expect(order.reload).to have_attributes(withdrawal: true, delivery_fee: 0, total_price: 45)

      expect(switch).to be_success
      expect(order.reload).to have_attributes(withdrawal: false, delivery_fee: 7, total_price: 57)

      expect(switch(withdrawal: true)).to be_success
      expect(switch(address: { number: "99", neighborhood: "Texto livre", reference: "" })).to be_success
      expect(order.reload.order_address).to have_attributes(
        address: "Rua A", number: "99", neighborhood: nil, shop_delivery_neighborhood_id: district.id
      )
    end

    it "desfaz a remoção quando a troca é recusada (O6)" do
      result = switch(removed_item_ids: [ other_line.id ], address: street)

      expect_nothing_saved(result, choose_neighborhood)
    end

    it "troca o tipo de um pedido pago e dividido, com as partes somando o total (O10)" do
      order.update!(paid_at: Time.current, payment_method: :cash)
      order.order_payments.create!(payment_method: :cash, amount: 20, adjustment_amount: 0)
      order.order_payments.create!(payment_method: :manual_pix, amount: 25, adjustment_amount: 0)

      result = switch(address: street.merge(shop_delivery_neighborhood_id: district.id))

      expect(result).to be_success
      expect(order.reload).to have_attributes(withdrawal: false, total_price: 57)
      expect(order.order_payments.sum(:amount)).to eq(57)
    end
  end

  context "loja com taxa fixa" do
    it "cobra a taxa fixa (O3)" do
      delivery_config(:fixed, amount: 7.9)

      expect(switch(address: street)).to be_success
      expect(order.reload).to have_attributes(delivery_fee: 7.9, total_price: 57.9)
      expect(order.order_address).to have_attributes(neighborhood: "Centro", delivery_fee_kind: "fixed")
    end

    it "respeita a entrega grátis por valor (O3)" do
      delivery_config(:fixed, amount: 7.9, min_value_free_delivery: 30)

      expect(switch(address: street)).to be_success
      expect(order.reload).to have_attributes(delivery_fee: 0, total_price: 50)
    end

    it "ignora endereço que não é um conjunto de campos" do
      delivery_config(:fixed, amount: 7.9)

      expect_nothing_saved(switch(address: "Rua solta, 1"), missing_street)
    end
  end

  it "deixa a taxa vazia na loja que combina o valor (O3)" do
    create(:shop_delivery_config, shop: shop)

    expect(switch(address: street)).to be_success
    expect(order.reload).to have_attributes(withdrawal: false, delivery_fee: nil, total_price: 50)
  end

  it "recusa loja por km antes de pedir o endereço (O4)" do
    delivery_config(:per_km)

    expect_nothing_saved(switch, "Esta loja calcula a taxa pela distância: crie um novo pedido de entrega com o endereço confirmado")
  end

  it "recusa loja sem entrega configurada" do
    expect_nothing_saved(switch(address: street), "Configure a entrega da loja antes de mudar para entrega")
  end

  describe "PATCH /orders/:id/edit", type: :request do
    let!(:config) { delivery_config(:per_neighborhood) }
    let!(:district) { config.shop_delivery_neighborhoods.create!(name: "Centro", amount: 7) }

    it "muda a retirada para entrega com o bairro escolhido (O1)" do
      staff = create(:user, shop: shop)

      patch "/orders/#{order.id}/edit",
            params: { order: { withdrawal: false, address: street.merge(shop_delivery_neighborhood_id: district.id) } },
            headers: { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(user: staff).token}" }, as: :json

      expect(response).to have_http_status(:ok)
      expect(order.reload).to have_attributes(withdrawal: false, delivery_fee: 7, total_price: 57)
      expect(order.order_address.shop_delivery_neighborhood_id).to eq(district.id)
    end
  end
end
