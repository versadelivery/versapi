# frozen_string_literal: true

class AddWhatsappOrderConfirmationTemplateToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :whatsapp_order_confirmation_template, :text
  end
end
