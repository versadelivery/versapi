module Reports
  class StatementPeriodsController < ApplicationController
    def show
      render json: { periods: current_shop.statement_periods || [] }
    end

    def update
      periods = params.require(:periods)
      unless periods.is_a?(Array) && periods.length <= 12 && periods.all? { |p| valid_period?(p) }
        return render json: { error: "Confira os nomes e horários dos turnos (máximo de 12)." }, status: :unprocessable_entity
      end

      current_shop.update!(statement_periods: periods.map { |p| p.slice(:id, :name, :start_time, :end_time) })
      render json: { periods: current_shop.statement_periods }
    end

    private

    def valid_period?(period)
      period.is_a?(ActionController::Parameters) && period[:name].to_s.strip.present? && period[:name].to_s.length <= 40 &&
        [ period[:start_time], period[:end_time] ].all? { |time| time.to_s.match?(/\A(?:[01]\d|2[0-3]):[0-5]\d\z/) } && period[:start_time] != period[:end_time]
    end
  end
end
