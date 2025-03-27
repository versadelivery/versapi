require "rails_helper"

RSpec.describe CatalogGroupsController, type: :controller do
  let(:shop) { create(:shop) }
  let(:user) { create(:user, shop: shop) }
  let(:token) { JWT.encode({ user_id: user.id, exp: 1.day.from_now.to_i }, ENV["JWT_SECRET"], "HS256") }

  before do
    request.headers["Authorization"] = "Bearer #{token}"
  end

  describe "POST #create" do
    let(:valid_params) do
      {
        name: "Test Group",
        description: "Test Description",
        priority: 1,
        image: fixture_file_upload(Rails.root.join("spec/fixtures/files/test_image.jpg"), "image/jpg")
      }
    end

    context "when params are valid" do
      before do
        post :create, params: valid_params
      end

      it "creates a catalog group" do
        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)["data"]["attributes"]).to include(
          "name" => "Test Group",
          "description" => "Test Description",
          "priority" => 1
        )
      end
    end

    context "when params are invalid" do
      let(:invalid_params) do
        {
          catalog_group: {
            name: "",
            priority: -1
          }
        }
      end

      it "returns error message" do
        post :create, params: invalid_params

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)).to include("error")
      end
    end
  end
end
