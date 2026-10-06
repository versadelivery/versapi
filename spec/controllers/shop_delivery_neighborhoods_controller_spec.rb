require "rails_helper"

RSpec.describe ShopDeliveryNeighborhoodsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:delivery_config) do
    shop.shop_delivery_config || ShopDeliveryConfig.create!(shop: shop, delivery_fee_kind: :per_neighborhood, amount: 0)
  end

  before do
    result = Auth::Jwt::EncodeToken.call(user: user)
    request.headers["Authorization"] = "Bearer #{result.token}"
    delivery_config # ensure it exists
  end

  describe "POST #create" do
    context "when interactor succeeds" do
      it "returns the created neighborhood" do
        neighborhood = ShopDeliveryNeighborhood.new(
          shop_delivery_config: delivery_config,
          name: "Centro",
          amount: 5.0
        )
        allow(ShopDeliveryNeighborhoods::Interactors::Create).to receive(:call).and_return(
          double(success?: true, shop_delivery_neighborhood: neighborhood)
        )

        post :create, params: {
          shop_delivery_neighborhood: {
            name: "Centro",
            amount: 5.0
          }
        }

        expect(response).to have_http_status(:ok)
      end
    end

    context "when interactor fails" do
      it "returns 422" do
        allow(ShopDeliveryNeighborhoods::Interactors::Create).to receive(:call).and_return(
          double(success?: false, error: "Name already taken")
        )

        post :create, params: {
          shop_delivery_neighborhood: {
            name: "Centro",
            amount: 5.0
          }
        }

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      post :create, params: { shop_delivery_neighborhood: { name: "Centro", amount: 5.0 } }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "PUT #update" do
    let(:neighborhood) do
      ShopDeliveryNeighborhood.create!(
        shop_delivery_config: delivery_config,
        name: "Bairro Velho",
        amount: 3.0
      )
    end

    context "when interactor succeeds" do
      it "returns the updated neighborhood" do
        updated = ShopDeliveryNeighborhood.new(
          shop_delivery_config: delivery_config,
          name: "Bairro Novo",
          amount: 6.0
        )
        allow(ShopDeliveryNeighborhoods::Interactors::Update).to receive(:call).and_return(
          double(success?: true, shop_delivery_neighborhood: updated)
        )

        put :update, params: {
          id: neighborhood.id,
          shop_delivery_neighborhood: { name: "Bairro Novo", amount: 6.0 }
        }

        expect(response).to have_http_status(:ok)
      end
    end

    context "when interactor fails" do
      it "returns 422" do
        allow(ShopDeliveryNeighborhoods::Interactors::Update).to receive(:call).and_return(
          double(success?: false, error: "Update failed")
        )

        put :update, params: {
          id: neighborhood.id,
          shop_delivery_neighborhood: { name: "Bairro Novo", amount: 6.0 }
        }

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      put :update, params: {
        id: neighborhood.id,
        shop_delivery_neighborhood: { name: "X", amount: 1.0 }
      }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "DELETE #destroy" do
    let!(:neighborhood) do
      ShopDeliveryNeighborhood.create!(
        shop_delivery_config: delivery_config,
        name: "Bairro Para Deletar",
        amount: 2.0
      )
    end

    it "destroys the neighborhood and returns ok" do
      expect {
        delete :destroy, params: { id: neighborhood.id }
      }.to change(ShopDeliveryNeighborhood, :count).by(-1)

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["message"]).to eq("Shop delivery neighborhood deleted")
    end

    it "requires authentication" do
      request.headers["Authorization"] = nil
      delete :destroy, params: { id: neighborhood.id }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "free delivery neighborhoods (amount 0)" do
    it "creates a neighborhood with a R$ 0,00 delivery fee" do
      post :create, params: { shop_delivery_neighborhood: { name: "Cruzeiro", amount: "0.0" } }

      expect(response).to have_http_status(:ok), response.body
      neighborhood = ShopDeliveryNeighborhood.find_by!(name: "Cruzeiro")
      expect([ neighborhood.amount, neighborhood.min_value_free_delivery ]).to eq([ 0.0, nil ])
    end

    it "keeps a R$ 0,00 fee when updating the minimum value for free delivery" do
      neighborhood = ShopDeliveryNeighborhood.create!(shop_delivery_config: delivery_config, name: "Centro", amount: 5.0)

      put :update, params: { id: neighborhood.id, shop_delivery_neighborhood: { amount: "0.0", min_value_free_delivery: "50.0" } }

      expect(response).to have_http_status(:ok), response.body
      expect(neighborhood.reload.attributes.values_at("amount", "min_value_free_delivery")).to eq([ 0.0, 50.0 ])
    end

    it "does not change or delete a neighborhood of another shop" do
      other_shop = create(:shop, approved: true)
      other_config = ShopDeliveryConfig.create!(shop: other_shop, delivery_fee_kind: :per_neighborhood, amount: 0)
      foreign = ShopDeliveryNeighborhood.create!(shop_delivery_config: other_config, name: "Alheio", amount: 7.0)

      put :update, params: { id: foreign.id, shop_delivery_neighborhood: { amount: "0.0" } }
      expect(response).to have_http_status(:not_found)

      delete :destroy, params: { id: foreign.id }
      expect(response).to have_http_status(:not_found)
      expect(foreign.reload.amount).to eq(7.0)
    end
  end
end
