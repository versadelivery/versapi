class AddPrintLabelsToCatalogItems < ActiveRecord::Migration[8.0]
  def change
    # Títulos que saem na comanda: vazio = padrão, "0" = não imprime (ver PrintLabel)
    add_column :catalog_items, :assembly_print_label, :string
    add_column :catalog_items, :prepare_print_label, :string
    add_column :catalog_items, :extras_print_label, :string
    add_column :catalog_item_steps, :print_label, :string
  end
end
