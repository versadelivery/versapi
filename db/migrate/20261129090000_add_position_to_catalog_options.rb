# Ordem estável das etapas e opções do catálogo (antes dependia da ordem física do banco e "embaralhava" ao salvar/duplicar).
class AddPositionToCatalogOptions < ActiveRecord::Migration[8.0]
  TABLES = {
    catalog_item_steps: :catalog_item_id,
    catalog_item_step_options: :catalog_item_step_id,
    catalog_complement_options: :catalog_complement_group_id
  }.freeze

  def up
    TABLES.each do |table, parent|
      add_column table, :position, :integer, default: 0, null: false
      # Mantém a ordem atual (por id) como ponto de partida
      execute <<~SQL
        UPDATE #{table} t SET position = r.rn
        FROM (SELECT id, ROW_NUMBER() OVER (PARTITION BY #{parent} ORDER BY id) AS rn FROM #{table}) r
        WHERE t.id = r.id
      SQL
      add_index table, [ parent, :position ]
    end
  end

  def down
    TABLES.each_key { |table| remove_column table, :position }
  end
end
