require "rails_helper"

RSpec.describe "Scheduled orders" do
  include ActiveJob::TestHelper

  let(:zone) { ActiveSupport::TimeZone["America/Sao_Paulo"] }
  # Quinta-feira, 12/11/2026, 23:30 em Brasília: loja fechada agora (funciona até 22:00)
  let(:now) { zone.local(2026, 11, 12, 23, 30) }
  let(:shop) { create(:shop, approved: true, scheduling_mode: :delivery_and_pickup) }
  let(:customer) { create(:customer, group: shop.group) }
  let(:group) { create(:catalog_group, shop: shop) }
  let(:item) { create(:catalog_item, catalog_group: group, price: 20.0, price_with_discount: nil) }
  let!(:config) { create(:shop_delivery_config, :fixed, shop: shop, amount: 5.0) }
  let(:friday_noon) { zone.local(2026, 11, 13, 12, 0) }

  before do
    schedule = create(:shop_working_schedule, :active, shop: shop)
    (0..6).each do |wday|
      create(:shop_working_schedule_day, shop_working_schedule: schedule, day_of_week: wday, active: true, open: "08:00", close: "22:00")
    end
    allow(Time).to receive(:current).and_return(now)
  end

  def place(scheduled_for: friday_noon, withdrawal: false, **extra)
    Orders::Organizers::Create.call(
      customer: customer,
      params: ActionController::Parameters.new(
        {
          shop_id: shop.id,
          withdrawal: withdrawal,
          payment_method: "cash",
          scheduled_for: scheduled_for.respond_to?(:iso8601) ? scheduled_for.iso8601 : scheduled_for,
          address: { address: "Rua A", number: "10", neighborhood: "Centro" },
          items: [ { catalog_item_id: item.id, quantity: 2 } ]
        }.merge(extra)
      ).permit!
    )
  end

  describe "creation" do
    it "accepts an order for a future time even with the shop closed now" do
      expect(shop.reload.is_closed?).to be true

      result = place

      expect(result).to be_success
      expect(result.order).to have_attributes(status: "received", scheduled_for: friday_noon, scheduled_released_at: nil)
      expect(result.order).to be_scheduled_pending
    end

    it "still refuses a normal (not scheduled) order while the shop is closed" do
      result = place(scheduled_for: nil)

      expect(result).to be_failure
      expect(result.error).to eq("Esta loja está fechada no momento")
    end

    it "keeps the order waiting for acceptance even when the shop auto-accepts orders" do
      shop.update!(auto_accept_orders: true)

      expect(place.order.status).to eq("received")
    end

    it "schedules the release for the chosen time" do
      expect { place }.to have_enqueued_job(Orders::ReleaseScheduledJob).at(friday_noon)
    end

    it "does not print at creation (it prints when released)" do
      create(:shop_printer_config, shop: shop, summary_enabled: true, summary_automation: "automatic", summary_trigger: "received")

      result = place
      OrderPrintJobs::EnqueueAutomatic.call(result.order)

      expect(PrintJob.where(order: result.order)).to be_empty
    end

    it "accepts pickup orders when the mode allows them" do
      expect(place(withdrawal: true)).to be_success
    end

    context "with the mode restricted" do
      it "refuses everything when scheduling is off" do
        shop.update!(scheduling_mode: :disabled)

        result = place

        expect(result).to be_failure
        expect(result.error).to eq("Esta loja não aceita pedidos agendados")
      end

      it "respects delivery only" do
        shop.update!(scheduling_mode: :delivery_only)

        expect(place(withdrawal: false)).to be_success
        expect(place(withdrawal: true)).to be_failure
      end

      it "respects pickup only" do
        shop.update!(scheduling_mode: :pickup_only)

        expect(place(withdrawal: true)).to be_success
        expect(place(withdrawal: false)).to be_failure
      end
    end

    context "with an invalid time" do
      it "refuses a time outside the opening hours" do
        result = place(scheduled_for: zone.local(2026, 11, 13, 23, 0))

        expect(result).to be_failure
        expect(result.error).to eq("Esse horário não está mais disponível. Escolha outro horário.")
      end

      it "refuses a time too close to now" do
        shop.update!(scheduling_min_lead_minutes: 60)

        expect(place(scheduled_for: zone.local(2026, 11, 13, 8, 0))).to be_success
        expect(place(scheduled_for: now + 10.minutes)).to be_failure
      end

      it "refuses a time beyond the maximum advance" do
        expect(place(scheduled_for: zone.local(2026, 11, 25, 12, 0))).to be_failure
      end

      it "refuses garbage" do
        result = place(scheduled_for: "amanha")

        expect(result).to be_failure
        expect(result.error).to eq("Horário de agendamento inválido")
      end

      it "creates nothing when refused" do
        shop.update!(scheduling_mode: :disabled)

        expect { place }.not_to change(Order, :count)
      end
    end

    it "refuses online Pix (charged at creation, price changes on release)" do
      result = place(payment_method: "asaas_pix")

      expect(result).to be_failure
      expect(result.error).to eq("Pix online não está disponível em pedidos agendados")
    end

    it "refuses scheduling a table order" do
      expect(place(table_session_id: 1)).to be_failure
    end

    it "checks item availability on the scheduled weekday, not today" do
      item.update!(friday_active: false)

      result = place

      expect(result).to be_failure
      expect(result.error).to include("no dia agendado")
    end

    it "accepts an item that is only available on the scheduled weekday" do
      item.update!(thursday_active: false)

      expect(place).to be_success
    end
  end

  describe "release" do
    let!(:order) { place.order }

    def travel_to_scheduled_time
      allow(Time).to receive(:current).and_return(friday_noon + 1.minute)
    end

    it "moves the order into the normal flow as received and stamps the release" do
      travel_to_scheduled_time

      result = Orders::Interactors::ReleaseScheduled.call(order: order)

      expect(result).to be_success
      expect(order.reload).to have_attributes(status: "received")
      expect(order.scheduled_released_at).to be_present
      expect(order).not_to be_scheduled_pending
    end

    it "with auto accept, uses the first status after received in the shop's flow" do
      shop.update!(auto_accept_orders: true)
      create(:shop_order_flow_config, shop: shop, statuses: %w[received in_preparation ready delivered])
      travel_to_scheduled_time

      Orders::Interactors::ReleaseScheduled.call(order: order)

      expect(order.reload.status).to eq("in_preparation")
    end

    it "recalculates with the prices of the delivery day" do
      expect(order.total_items_price).to eq(40)
      expect(order.total_price).to eq(45) # 40 + frete 5
      item.update!(price: 30.0)
      travel_to_scheduled_time

      Orders::Interactors::ReleaseScheduled.call(order: order)

      expect(order.reload).to have_attributes(total_items_price: 60, total_price: 65)
      expect(order.order_items.first).to have_attributes(price: 30, total_price: 60)
    end

    it "recalculates the delivery fee free threshold with the new items total" do
      config.update!(min_value_free_delivery: 50)
      expect(order.delivery_fee).to eq(5)
      item.update!(price: 30.0)
      travel_to_scheduled_time

      Orders::Interactors::ReleaseScheduled.call(order: order)

      expect(order.reload.delivery_fee).to eq(0)
      expect(order.total_price).to eq(60)
    end

    it "keeps pickup orders free of delivery fee" do
      pickup = place(withdrawal: true).order
      item.update!(price: 25.0)
      travel_to_scheduled_time

      Orders::Interactors::ReleaseScheduled.call(order: pickup)

      expect(pickup.reload).to have_attributes(delivery_fee: 0, total_price: 50)
    end

    it "prints (trigger received) only when released" do
      create(:shop_printer_config, shop: shop, summary_enabled: true, summary_automation: "automatic", summary_trigger: "received")
      order
      travel_to_scheduled_time

      expect { Orders::Interactors::ReleaseScheduled.call(order: order) }.to change { PrintJob.where(order: order).count }.from(0).to(1)
    end

    it "is idempotent: releasing again changes nothing" do
      travel_to_scheduled_time
      Orders::Interactors::ReleaseScheduled.call(order: order)
      released_at = order.reload.scheduled_released_at
      item.update!(price: 99.0)

      again = Orders::Interactors::ReleaseScheduled.call(order: Order.find(order.id))

      expect(again).to be_success
      expect(again.already_released).to be true
      expect(order.reload.scheduled_released_at).to eq(released_at)
      expect(order.total_items_price).to eq(40)
    end

    it "does not release twice when two stale copies of the order race (second one sees the lock result)" do
      travel_to_scheduled_time
      copy_a = Order.find(order.id)
      copy_b = Order.find(order.id)
      expect(copy_b).to be_scheduled_pending

      Orders::Interactors::ReleaseScheduled.call(order: copy_a)
      item.update!(price: 99.0)
      second = Orders::Interactors::ReleaseScheduled.call(order: copy_b)

      expect(second.already_released).to be true
      expect(order.reload.total_items_price).to eq(40)
      expect(PrintJob.where(order: order).count).to be <= 1
    end

    it "lets the shop release before the scheduled time (early release)" do
      result = Orders::Interactors::ReleaseScheduled.call(order: order)

      expect(result).to be_success
      expect(order.reload.status).to eq("received")
    end

    it "keeps the confirmation stamp from an earlier confirm" do
      Orders::Interactors::ConfirmScheduled.call(order: order)
      confirmed_at = order.reload.scheduled_confirmed_at
      travel_to_scheduled_time

      Orders::Interactors::ReleaseScheduled.call(order: order)

      expect(order.reload.scheduled_confirmed_at).to eq(confirmed_at)
    end
  end

  describe "confirming (shop accepts the scheduled order)" do
    let!(:order) { place.order }

    it "keeps the order scheduled but confirmed" do
      result = Orders::Interactors::ConfirmScheduled.call(order: order)

      expect(result).to be_success
      expect(order.reload.scheduled_confirmed_at).to be_present
      expect(order).to be_scheduled_pending
      expect(order.status).to eq("received")
    end

    it "refuses an order that is not scheduled" do
      normal = create(:order, shop: shop)

      expect(Orders::Interactors::ConfirmScheduled.call(order: normal)).to be_failure
    end
  end

  describe Orders::ReleaseScheduledJob do
    let!(:order) { place.order }

    it "does nothing before the scheduled time" do
      described_class.new.perform(order.id)

      expect(order.reload).to be_scheduled_pending
    end

    it "releases at the scheduled time" do
      allow(Time).to receive(:current).and_return(friday_noon)

      described_class.new.perform(order.id)

      expect(order.reload.status).to eq("received")
    end

    it "ignores a cancelled order" do
      order.update!(status: :cancelled)
      allow(Time).to receive(:current).and_return(friday_noon + 1.hour)

      described_class.new.perform(order.id)

      expect(order.reload.status).to eq("cancelled")
      expect(order.scheduled_released_at).to be_nil
    end

    it "ignores a missing order" do
      expect { described_class.new.perform(0) }.not_to raise_error
    end

    it "does not run twice for the same order" do
      allow(Time).to receive(:current).and_return(friday_noon)

      described_class.new.perform(order.id)
      released_at = order.reload.scheduled_released_at
      described_class.new.perform(order.id)

      expect(order.reload.scheduled_released_at).to eq(released_at)
    end
  end

  describe Orders::ReleaseDueScheduledJob do
    it "releases what is due and leaves the future alone" do
      due = place.order
      later = place(scheduled_for: zone.local(2026, 11, 14, 12, 0)).order
      allow(Time).to receive(:current).and_return(friday_noon + 5.minutes)

      described_class.new.perform

      expect(due.reload.status).to eq("received")
      expect(later.reload).to be_scheduled_pending
    end

    it "is registered to run every minute" do
      schedule = YAML.load_file(Rails.root.join("config/sidekiq_schedule.yml"))

      expect(schedule["release_due_scheduled_orders"]).to include("cron" => "* * * * *", "class" => "Orders::ReleaseDueScheduledJob")
    end
  end

  describe "time zone" do
    it "stores the time in UTC and reads it back as the same instant in Brasília time" do
      order = place(scheduled_for: Time.utc(2026, 11, 13, 15, 0)).order # 12:00 em Brasília

      expect(order.reload.scheduled_for).to eq(friday_noon)
      expect(order.scheduled_for.in_time_zone("America/Sao_Paulo").hour).to eq(12)
    end

    it "accepts a time at the end of the evening that is already the next day in UTC" do
      late = zone.local(2026, 11, 13, 21, 30) # 00:30 UTC do dia 14

      expect(place(scheduled_for: late)).to be_success
    end
  end

  describe "concurrency" do
    self.use_transactional_tests = false

    after do
      Order.where(shop_id: shop.id).destroy_all
      shop_group = shop.group
      shop.destroy
      customer.destroy
      shop_group&.destroy
    end

    it "releases exactly once when two workers race for the same order" do
      order = place.order
      allow(Time).to receive(:current).and_return(friday_noon + 1.minute)
      create(:shop_printer_config, shop: shop, summary_enabled: true, summary_automation: "automatic", summary_trigger: "received")

      results = 2.times.map do
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            Orders::Interactors::ReleaseScheduled.call(order: Order.find(order.id))
          end
        end
      end.map(&:value)

      expect(results.count { |result| result.already_released }).to eq(1)
      expect(order.reload.status).to eq("received")
      expect(PrintJob.where(order_id: order.id).count).to eq(1)
    end
  end
end
