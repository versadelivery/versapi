class CreateFiscalNotes < ActiveRecord::Migration[8.0]
  def change
    create_table :fiscal_notes do |t|
      t.references :shop,  null: false, foreign_key: true
      t.references :order, null: false, foreign_key: true
      t.integer    :status,      null: false, default: 0
      t.string     :provider,    default: "nfe_io"
      t.string     :provider_id
      t.string     :nfe_number
      t.string     :nfe_series
      t.string     :access_key
      t.string     :pdf_url
      t.string     :xml_url
      t.text       :error_message
      t.datetime   :issued_at

      t.timestamps
    end

    add_index :fiscal_notes, :status
    add_index :fiscal_notes, [ :shop_id, :order_id ], unique: true
  end
end
