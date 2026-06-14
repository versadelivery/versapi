class AddProviderIdIndexAndRemoveXmlUrlFromFiscalNotes < ActiveRecord::Migration[8.0]
  def change
    add_index :fiscal_notes, :provider_id
    remove_column :fiscal_notes, :xml_url, :string
  end
end
