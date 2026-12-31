require "rails_helper"

RSpec.describe "Envio de fotos", type: :request do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:headers) { { "Authorization" => "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}" } }
  let(:photo) { Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/test_image.jpg"), "image/jpeg") }
  let(:invalid_photo) { "Foto inválida. Escolha o arquivo de novo." }

  def upload(extension, type, content)
    file = Tempfile.new([ "foto", extension ])
    file.binmode
    file.write(content)
    file.rewind
    Rack::Test::UploadedFile.new(file.path, type, true)
  end

  def expect_error(message)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body["error"]).to eq(message)
  end

  describe "categoria" do
    let!(:category) do
      create(:catalog_category, shop: shop, name: "Bebidas").tap { |record| record.image.attach(photo) }
    end

    {
      "arquivo que não é foto" => [ ".txt", "text/plain", "não é foto" ],
      "formato não aceito" => [ ".gif", "image/gif", "GIF89a\x01\x00\x01\x00\x00\x00\x00;" ],
      "foto acima de 10 MB" => [ ".jpg", "image/jpeg", "\xFF\xD8\xFF\xE0".b + ("0".b * 10.megabytes) ]
    }.each do |label, (extension, type, content)|
      it "recusa #{label} com mensagem em português" do
        post "/catalog_categories", params: { name: "Nova", image: upload(extension, type, content) }, headers: headers

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body["error"]).to start_with("Foto: ")
        expect(response.parsed_body["error"]).not_to include("Image")
      end
    end

    it "recusa nome vazio ou repetido em português" do
      post "/catalog_categories", params: { name: "" }, headers: headers, as: :json
      expect_error("Nome: não pode ficar em branco")

      post "/catalog_categories", params: { name: "Bebidas" }, headers: headers, as: :json
      expect_error("Nome: já existe uma categoria com esse nome")
    end

    it "não apaga a foto quando a gravação é recusada" do
      patch "/catalog_categories/#{category.id}", params: { name: "", remove_image: "true" }, headers: headers, as: :json

      expect_error("Nome: não pode ficar em branco")
      expect(category.reload.image).to be_attached
    end

    it "recusa texto no lugar da foto sem gravar nada" do
      post "/catalog_categories", params: { name: "Nova", image: "abc" }, headers: headers, as: :json
      expect_error(invalid_photo)

      patch "/catalog_categories/#{category.id}", params: { name: "Outra", image: "abc" }, headers: headers, as: :json
      expect_error(invalid_photo)

      expect(CatalogCategory.pluck(:name)).to eq([ "Bebidas" ])
      expect(category.reload.image).to be_attached
    end

    it "continua aceitando foto válida e a remoção" do
      post "/catalog_categories", params: { name: "Nova", image: photo }, headers: headers
      expect(response).to have_http_status(:created)
      expect(CatalogCategory.find_by(name: "Nova").image).to be_attached

      patch "/catalog_categories/#{category.id}", params: { remove_image: "true" }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      expect(category.reload.image).not_to be_attached
    end
  end

  it "recusa texto no lugar da foto no item e na opção de etapa" do
    group = create(:catalog_group, shop: shop)
    item = create(:catalog_item, catalog_group: group)
    base = { name: "Novo item", price: 10, item_type: "unit", catalog_group_id: group.id }
    steps = [ { name: "Monte", catalog_item_step_options_attributes: [ { name: "Arroz", image: "abc" } ] } ]

    expect do
      post "/catalog_items", params: base.merge(image: "abc"), headers: headers, as: :json
      expect_error(invalid_photo)

      post "/catalog_items", params: base.merge(catalog_item_steps_attributes: steps), headers: headers, as: :json
      expect_error(invalid_photo)

      patch "/catalog_items/#{item.id}", params: { name: "Trocado", image: "abc" }, headers: headers, as: :json
      expect_error(invalid_photo)
    end.not_to change { [ CatalogItem.count, CatalogItemStep.count, CatalogItemStepOption.count, item.reload.name ] }
  end

  it "recusa texto no lugar da foto e do banner da loja" do
    %i[image admin_banner].each do |field|
      expect do
        put "/shops", params: { shop: { name: "Outro nome", field => "abc" } }, headers: headers, as: :json
      end.not_to change { shop.reload.name }
      expect_error(invalid_photo)
    end
  end

  it "recusa texto no lugar da foto no cadastro da loja" do
    params = {
      shop: { name: "Loja Nova", cellphone: "85911112222", image: "abc" },
      shop_user: { name: "Dono", email: "novo@example.com", password: "123456" },
      shop_billing_config: { document: "11144477735", billing_email: "novo@example.com" }
    }

    expect { post "/shops", params: params, as: :json }.not_to change { [ Shop.count, User.count ] }
    expect_error(invalid_photo)
  end
end
