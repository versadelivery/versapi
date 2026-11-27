module Orders
  # Fonte única de como o pagamento entra no valor do pedido (criação, edição e troca de forma).
  # Forma única: acréscimo/desconto da forma sobre os itens. Dividido (2 formas): cada parte é uma fatia do valor
  # do pedido sem acréscimo ("base") e leva o acréscimo/desconto da SUA forma, proporcional à fatia.
  class PaymentPlan
    TOLERANCE = BigDecimal("0.01")
    SPLIT_ERROR = "A soma dos pagamentos precisa ser igual ao total do pedido".freeze

    # Acréscimo (+) ou desconto (-) da forma sobre a parte `part` do valor base do pedido (nil = pedido inteiro).
    # Conta exata (Rational), meio-centavo para cima: o painel e o app fazem a mesma conta ao mostrar o valor.
    def self.adjustment(order, method, part = nil)
      config = order.shop.shop_payment_config
      return BigDecimal("0") if config.blank? || method.blank?

      rule = config.adjustment_for(method)
      return BigDecimal("0") if rule[:adjustment_type] == "none"

      value = rule[:adjustment_value].to_d
      amount = if rule[:value_type] == "fixed"
        value.round(2)
      else
        base = order.base_total
        share = part.nil? ? 1r : (base.positive? ? part.to_d.to_r / base.to_r : 0r)
        (order.total_items_price.to_d.to_r * share * value.to_r / 100).round(2).then { |r| BigDecimal(r, 20) }
      end
      rule[:adjustment_type] == "discount" ? -amount : amount
    end

    # parts: [{ payment_method:, amount: }] com a fatia SEM acréscimo. Devolve as partes com o valor final a
    # pagar em cada forma, ou nil quando as fatias não fecham com o valor do pedido.
    def self.split(order, parts)
      base = order.base_total
      return nil if (parts.sum { |part| part[:amount].to_d } - base).abs > TOLERANCE

      parts.map do |part|
        adj = adjustment(order, part[:payment_method], part[:amount])
        { payment_method: part[:payment_method].to_s, amount: part[:amount].to_d + adj, adjustment_amount: adj }
      end
    end

    # Fatias atuais do pedido dividido (sem acréscimo), na proporção do que cada forma tinha
    def self.current_shares(order)
      order.order_payments.order(:id).map { |p| { payment_method: p.payment_method, amount: p.amount.to_d - p.adjustment_amount.to_d } }
    end

    # Refaz as fatias para um novo valor base mantendo a proporção (a última leva a sobra dos centavos)
    def self.rescale(shares, new_base)
      old_base = shares.sum { |s| s[:amount] }
      return shares unless old_base.positive?

      scaled = shares.map { |s| s.merge(amount: (s[:amount] * new_base / old_base).round(2)) }
      scaled.last[:amount] = new_base - scaled[0...-1].sum { |s| s[:amount] }
      scaled
    end
  end
end
