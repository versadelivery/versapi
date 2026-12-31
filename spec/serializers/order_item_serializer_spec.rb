require "rails_helper"

RSpec.describe OrderItemSerializer do
  let(:order_item) { create(:order_item, item_type: :weight_per_kg, weight: 1.57) }

  def attributes_for(record)
    described_class.new(record).serializable_hash[:data][:attributes]
  end

  it "exposes weight_confirmed, false by default" do
    expect(attributes_for(order_item)).to include(weight: 1.57, weight_confirmed: false)
  end

  it "exposes weight_confirmed when the line was confirmed" do
    order_item.update!(weight_confirmed: true)

    expect(attributes_for(order_item)).to include(weight_confirmed: true)
  end

  # O histórico do cliente serializa todos os pedidos: foto de opção ali custaria 2 consultas cada, sem tela que use
  it "does not load step option photos, whatever the item flag" do
    step = order_item.catalog_item.catalog_item_steps.create!(name: "Borda")
    3.times do |i|
      option = step.catalog_item_step_options.create!(name: "Opção #{i}", price: 1)
      option.image.attach(io: File.open(Rails.root.join("spec/fixtures/files/test_image.jpg")), filename: "foto.jpg", content_type: "image/jpeg")
    end

    serialize = lambda do |enabled|
      order_item.catalog_item.update!(step_images_enabled: enabled)
      record = OrderItem.find(order_item.id)
      queries = 0
      counter = ->(*, payload) { queries += 1 unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }
      json = ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { described_class.new(record).serializable_hash.to_json }
      options = JSON.parse(json).dig("data", "attributes", "catalog_item", "data", "attributes", "steps", "data", 0, "attributes", "options", "data")
      [ queries, options.map { |o| o["attributes"].fetch("image_url") } ]
    end

    without_flag, = serialize.call(false)
    with_flag, urls = serialize.call(true)

    expect(with_flag).to eq(without_flag)
    expect(urls).to eq([ nil, nil, nil ])
  end
end
