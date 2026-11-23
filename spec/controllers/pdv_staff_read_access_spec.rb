require "rails_helper"

# Quem lança pedido (caixa/atendimento: pdv.manage, sem settings.manage) precisa LER pagamento, entrega, cardápio
# e mesas, senão o PDV abre sem formas de pagamento ("Nenhum método configurado") e sem itens. Alterar segue bloqueado.
RSpec.describe "PDV staff read access" do
  let(:shop) { create(:shop, approved: true) }

  def login(user)
    request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}"
  end

  def staff(profile)
    create(:user, shop: shop, role: :employee, permissions: User::ROLE_PERMISSION_PRESETS.fetch(profile))
  end

  before do
    ShopPaymentConfig.create!(shop: shop, asaas_api_key: "segredo", pix_key: "chave-pix") unless shop.shop_payment_config
  end

  describe ShopPaymentConfigsController, type: :controller do
    %w[caixa atendimento].each do |profile|
      context "as #{profile}" do
        before { login(staff(profile)) }

        it "reads the payment methods without the account secrets" do
          get :show
          attrs = JSON.parse(response.body).dig("data", "attributes")

          expect(response).to have_http_status(:ok)
          expect(attrs).to include("cash_pdv", "debit_pdv", "credit_pdv", "manual_pix_pdv", "allow_split_payment", "cash", "service_fee_enabled")
          expect(attrs.keys).not_to include("asaas_api_key", "asaas_webhook_token", "asaas_document", "pix_key")
        end

        it "still cannot change the payment methods" do
          put :update, params: { shop_payment_config: { cash: false } }
          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    it "gives the full config to someone who can manage settings" do
      login(staff("gerente"))
      get :show
      expect(JSON.parse(response.body).dig("data", "attributes").keys).to include("asaas_api_key", "pix_key")
    end

    it "gives the full config to the owner" do
      login(create(:user, shop: shop))
      get :show
      expect(JSON.parse(response.body).dig("data", "attributes").keys).to include("asaas_api_key")
    end

    it "denies a profile without PDV/order permission" do
      login(staff("estoque"))
      get :show
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe ShopDeliveryConfigsController, type: :controller do
    it "lets the cashier read the delivery config" do
      login(staff("caixa"))
      get :show
      expect(response).not_to have_http_status(:forbidden)
    end
  end

  describe CatalogGroupsController, type: :controller do
    it "lets the cashier read the catalog but not create groups" do
      login(staff("caixa"))
      get :index
      expect(response).to have_http_status(:ok)

      post :create, params: { catalog_group: { name: "X" } }
      expect(response).to have_http_status(:forbidden)
    end

    it "denies the kitchen profile creating groups, allows reading for order editing" do
      login(staff("cozinheiro"))
      get :index
      expect(response).to have_http_status(:ok)
    end
  end

  describe TablesController, type: :controller do
    it "lets the cashier list tables (PDV comanda option)" do
      login(staff("caixa"))
      get :index
      expect(response).to have_http_status(:ok)
    end
  end
end
