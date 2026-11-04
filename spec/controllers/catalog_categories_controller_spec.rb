require "rails_helper"

RSpec.describe CatalogCategoriesController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }

  before do
    request.headers["Authorization"] = "Bearer #{Auth::Jwt::EncodeToken.call(user: user).token}"
  end

  it "creates a category available only on Saturdays" do
    days = CatalogCategory::DAY_KEYS.to_h { |day| [ "#{day}_active", day == "saturday" ] }

    post :create, params: { name: "Carnes bovinas", active: true }.merge(days)

    expect(response).to have_http_status(:created), response.body
    attributes = JSON.parse(response.body)["data"]["attributes"]
    expect(attributes).to include("name" => "Carnes bovinas", "active" => true, "saturday_active" => true, "monday_active" => false)
  end

  it "updates active and weekdays" do
    category = create(:catalog_category, shop: shop)

    put :update, params: { id: category.id, active: false, friday_active: false }

    expect(response).to have_http_status(:ok), response.body
    category.reload
    expect([ category.active, category.friday_active, category.monday_active ]).to eq([ false, false, true ])
  end

  it "refuses a category with no weekday enabled, explaining why" do
    category = create(:catalog_category, shop: shop)
    days = CatalogCategory::DAY_KEYS.to_h { |day| [ "#{day}_active", false ] }

    put :update, params: { id: category.id }.merge(days)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(JSON.parse(response.body)["error"]).to eq("Selecione pelo menos um dia da semana")
    expect(category.reload.monday_active).to be true
  end

  it "does not update a category from another shop" do
    other = create(:catalog_category, shop: create(:shop, approved: true))
    put :update, params: { id: other.id, active: false }
    expect(response).to have_http_status(:not_found)
    expect(other.reload.active).to be true
  end
  describe "category image" do
    let(:upload) { Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/test_image.jpg"), "image/jpeg") }

    it "attaches an image on update and exposes image_url" do
      category = create(:catalog_category, shop: shop)

      put :update, params: { id: category.id, image: upload }

      expect(response).to have_http_status(:ok), response.body
      expect(category.reload.image).to be_attached
      expect(JSON.parse(response.body)["data"]["attributes"]["image_url"]).to be_present
    end

    it "removes the image with remove_image=true" do
      category = create(:catalog_category, shop: shop)
      category.image.attach(io: File.open(Rails.root.join("spec/fixtures/files/test_image.jpg")), filename: "test_image.jpg", content_type: "image/jpeg")

      put :update, params: { id: category.id, remove_image: "true" }

      expect(response).to have_http_status(:ok), response.body
      expect(category.reload.image).not_to be_attached
      expect(JSON.parse(response.body)["data"]["attributes"]["image_url"]).to be_nil
    end

    it "has no image_url when none was uploaded" do
      category = create(:catalog_category, shop: shop)

      get :show, params: { id: category.id }

      expect(JSON.parse(response.body)["data"]["attributes"]["image_url"]).to be_nil
    end
  end

  describe "image validation" do
    it "rejects a file that is not an image" do
      bogus = Rack::Test::UploadedFile.new(StringIO.new("not an image"), "text/plain", original_filename: "x.txt")
      category = shop.catalog_categories.create!(name: "Com imagem")

      put :update, params: { id: category.id, image: bogus }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(category.reload.image).not_to be_attached
    end
  end
end
