require "rails_helper"

RSpec.describe ShopsController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:image) { fixture_file_upload(Rails.root.join("spec/fixtures/files/test_image.jpg"), "image/jpeg") }

  before { request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}" }

  def attrs
    JSON.parse(response.body)["data"]["attributes"]
  end

  describe "status_text_color" do
    it "salva e devolve a cor do texto de status" do
      put :update, params: { shop: { status_text_color: "#FFFFFF" } }

      expect(response).to have_http_status(:ok)
      expect(attrs["status_text_color"]).to eq("#FFFFFF")
    end

    it "volta ao automático quando vem vazio" do
      shop.update!(status_text_color: "#112233")
      put :update, params: { shop: { status_text_color: "" } }

      expect(attrs["status_text_color"]).to be_nil
    end

    it "recusa cor inválida" do
      put :update, params: { shop: { status_text_color: "vermelho" } }

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "admin_banner" do
    it "começa sem banner próprio (cliente usa o padrão)" do
      get :show

      expect(attrs["admin_banner_url"]).to be_nil
    end

    it "envia um banner e devolve a URL" do
      put :update, params: { shop: { admin_banner: image } }

      expect(response).to have_http_status(:ok)
      expect(attrs["admin_banner_url"]).to be_present
      expect(shop.reload.admin_banner).to be_attached
    end

    it "remove o banner próprio e volta ao padrão" do
      shop.admin_banner.attach(image)
      put :update, params: { shop: { remove_admin_banner: "true" } }

      expect(attrs["admin_banner_url"]).to be_nil
      expect(shop.reload.admin_banner).not_to be_attached
    end

    it "trocar vale mais que remover quando os dois vêm juntos" do
      put :update, params: { shop: { admin_banner: image, remove_admin_banner: "true" } }

      expect(shop.reload.admin_banner).to be_attached
    end

    it "recusa arquivo que não é imagem" do
      txt = fixture_file_upload(Rails.root.join("Gemfile"), "text/plain")
      put :update, params: { shop: { admin_banner: txt } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(shop.reload.admin_banner).not_to be_attached
    end
  end
end
