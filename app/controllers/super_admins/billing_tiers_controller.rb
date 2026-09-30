module SuperAdmins
  class BillingTiersController < BaseController
    def index
      render json: { tiers: serialized_tiers }
    end

    def update
      configs = tier_params.map.with_index do |tier, position|
        {
          key: tier[:key],
          name: tier[:name],
          min_revenue: tier[:min_revenue],
          max_revenue: tier[:max_revenue].presence,
          amount: tier[:amount],
          color: tier[:color],
          position: position
        }
      end

      sequence_error = BillingTier.validate_sequence(configs)
      return render json: { error: sequence_error }, status: :unprocessable_entity if sequence_error

      BillingTier.transaction do
        configs.each do |attributes|
          BillingTier.find_or_initialize_by(key: attributes[:key]).update!(attributes)
        end
      end

      render json: { tiers: serialized_tiers }
    rescue ActiveRecord::RecordInvalid => error
      render json: { error: error.record.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end

    private

    def tier_params
      params.require(:tiers).map do |tier|
        tier.permit(:key, :name, :min_revenue, :max_revenue, :amount, :color)
      end
    end

    def serialized_tiers
      BillingTier.configuration.map do |tier|
        tier.merge(
          min_revenue: tier[:min_revenue].to_f,
          max_revenue: tier[:max_revenue]&.to_f,
          amount: tier[:amount].to_f
        )
      end
    end
  end
end
