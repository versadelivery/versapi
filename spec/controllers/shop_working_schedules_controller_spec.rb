require "rails_helper"

RSpec.describe ShopWorkingSchedulesController, type: :controller do
  let(:shop) { create(:shop, approved: true) }
  let(:user) { create(:user, shop: shop) }
  let(:token) { Auth::Jwt::EncodeToken.call(user: user).token }

  before do
    ENV["JWT_SECRET"] ||= "test-secret"
    request.headers["Authorization"] = "Bearer #{token}"
  end

  describe "GET #index" do
    let!(:schedule1) { create(:shop_working_schedule, shop: shop, name: "Horário A") }
    let!(:schedule2) { create(:shop_working_schedule, shop: shop, name: "Horário B") }

    it "returns all working schedules for the shop" do
      get :index

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["data"].length).to eq(2)
    end

    it "does not return schedules from another shop" do
      other_shop = create(:shop)
      create(:shop_working_schedule, shop: other_shop, name: "Outro Horário")

      get :index

      expect(JSON.parse(response.body)["data"].length).to eq(2)
    end
  end

  describe "POST #create" do
    context "with valid params" do
      let(:valid_params) do
        {
          shop_working_schedule: {
            name: "Horário de Verão",
            active: false
          }
        }
      end

      it "creates a working schedule with 7 days" do
        expect {
          post :create, params: valid_params
        }.to change(ShopWorkingSchedule, :count).by(1)
          .and change(ShopWorkingScheduleDay, :count).by(7)

        expect(response).to have_http_status(:created)
        body = JSON.parse(response.body)
        expect(body["data"]["attributes"]["name"]).to eq("Horário de Verão")
        expect(body["data"]["attributes"]["days"].length).to eq(7)
      end

      it "deactivates other schedules when creating an active schedule" do
        other_schedule = create(:shop_working_schedule, shop: shop, active: true)

        post :create, params: {
          shop_working_schedule: {
            name: "Horário Ativo",
            active: true
          }
        }

        expect(response).to have_http_status(:created)
        expect(ShopWorkingSchedule.last).to be_active
        expect(other_schedule.reload).not_to be_active
      end
    end

    context "with invalid params (missing name)" do
      it "returns error" do
        post :create, params: { shop_working_schedule: { name: "" } }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)).to include("error")
      end
    end
  end

  describe "PUT #update" do
    let!(:schedule) { create(:shop_working_schedule, :with_days, shop: shop) }

    context "updating name and active" do
      it "updates the schedule" do
        put :update, params: {
          id: schedule.id,
          shop_working_schedule: { name: "Novo Nome", active: true }
        }

        expect(response).to have_http_status(:ok)
        schedule.reload
        expect(schedule.name).to eq("Novo Nome")
        expect(schedule.active).to be true
      end
    end

    context "when activating a schedule" do
      let!(:other_schedule) { create(:shop_working_schedule, :with_days, shop: shop, active: true) }

      it "deactivates all other schedules for the same shop" do
        put :update, params: {
          id: schedule.id,
          shop_working_schedule: { active: true }
        }

        expect(response).to have_http_status(:ok)
        expect(schedule.reload.active).to be true
        expect(other_schedule.reload.active).to be false
      end
    end

    context "updating days" do
      let(:monday) { schedule.days.find_by(day_of_week: 1) }

      it "updates a day schedule" do
        put :update, params: {
          id: schedule.id,
          shop_working_schedule: {
            active: true,
            days: [
              {
                id: monday.id,
                day_of_week: 1,
                active: true,
                open: "09:00",
                close: "12:00",
                second_open: "14:00",
                second_close: "18:00"
              }
            ]
          }
        }

        expect(response).to have_http_status(:ok)
        monday.reload
        expect(monday.active).to be true
        expect(monday.open.strftime("%H:%M")).to eq("09:00")
        expect(monday.close.strftime("%H:%M")).to eq("12:00")
        expect(monday.second_open.strftime("%H:%M")).to eq("14:00")
        expect(monday.second_close.strftime("%H:%M")).to eq("18:00")
        legacy = shop.reload.shop_schedule_config
        expect(legacy.monday_second_open.strftime("%H:%M")).to eq("14:00")
        expect(legacy.monday_second_close.strftime("%H:%M")).to eq("18:00")
      end
    end

    context "keeping the time that was sent" do
      let(:monday) { schedule.days.find_by(day_of_week: 1) }

      def save_monday(times, extra = {})
        day = { id: monday.id, day_of_week: 1, active: true }.merge(times)
        put :update, params: { id: schedule.id, shop_working_schedule: extra.merge(days: [ day ]) }

        expect(response).to have_http_status(:ok)
        days = JSON.parse(response.body).dig("data", "attributes", "days")
        days.map { |entry| entry["attributes"] }.find { |attrs| attrs["day_of_week"] == 1 }
          .slice("open", "close", "second_open", "second_close").symbolize_keys
      end

      it "returns the same single period, also when sent back" do
        first = save_monday({ open: "09:00", close: "18:00" })

        expect(first).to include(open: "09:00", close: "18:00")
        expect(save_monday(first.compact)).to eq(first)
      end

      it "returns the same two periods" do
        times = { open: "11:00", close: "14:00", second_open: "18:00", second_close: "23:30" }

        expect(save_monday(times)).to eq(times)
      end

      it "copies the sent time to the legacy config" do
        save_monday({ open: "09:00", close: "18:00" }, active: true)

        expect(shop.shop_schedule_config.reload.monday_open.strftime("%H:%M")).to eq("09:00")
      end

      it "stores nil for an invalid time" do
        expect(save_monday({ open: "25:99", close: "18:00" })).to include(open: nil, close: "18:00")
      end
    end

    context "when schedule belongs to another shop" do
      let(:other_schedule) { create(:shop_working_schedule) }

      it "returns error" do
        put :update, params: {
          id: other_schedule.id,
          shop_working_schedule: { name: "Hack" }
        }

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe "DELETE #destroy" do
    let!(:schedule) { create(:shop_working_schedule, shop: shop) }

    it "destroys the schedule" do
      expect {
        delete :destroy, params: { id: schedule.id }
      }.to change(ShopWorkingSchedule, :count).by(-1)

      expect(response).to have_http_status(:no_content)
    end

    context "when schedule belongs to another shop" do
      let(:other_schedule) { create(:shop_working_schedule) }

      it "returns error" do
        delete :destroy, params: { id: other_schedule.id }

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end
end
