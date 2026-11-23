namespace :orders do
  desc "Marca como pagos os pedidos ENTREGUES que ficaram sem paid_at (nunca apareceram no extrato/relatórios). " \
       "Uso: rails orders:backfill_paid_at DAYS=30 [SHOP_ID=1] [APPLY=1]. Sem APPLY=1 só conta (dry-run). " \
       "Não mexe no caixa (update_columns): só o dia do relatório."
  task backfill_paid_at: :environment do
    days = Integer(ENV.fetch("DAYS", 30))
    scope = Order.delivered.where(paid_at: nil, table_session_id: nil, payment_method: Order::AUTO_PAID_ON_DELIVERY)
                 .where("orders.created_at >= ?", days.days.ago)
    scope = scope.where(shop_id: ENV["SHOP_ID"]) if ENV["SHOP_ID"].present?
    puts "#{scope.count} pedido(s) entregue(s) sem paid_at nos últimos #{days} dias#{" (loja #{ENV['SHOP_ID']})" if ENV['SHOP_ID'].present?}"
    puts scope.group(:shop_id).count.map { |shop_id, count| "  loja #{shop_id}: #{count}" }

    if ENV["APPLY"] == "1"
      updated = 0
      scope.find_each do |order|
        # Momento da venda: saída para entrega, senão pronto, senão agendamento, senão criação
        moment = [ order.left_for_delivery_at, order.ready_at, order.scheduled_for, order.created_at ].compact.first
        order.update_columns(paid_at: [ moment, Time.current ].min)
        updated += 1
      end
      puts "Atualizados: #{updated}"
    else
      puts "Dry-run. Rode com APPLY=1 para gravar."
    end
  end
end
