module Api
  module V1
    class ReservationsController < ApplicationController
      def index
        reservations = Reservation.order(:starts_at)
        render_success(reservations.map { |reservation| serialize_reservation(reservation) })
      end

      def show
        reservation = Reservation.find(params[:id])
        render_success(serialize_reservation(reservation))
      end

      def create
        result = Reservations::CreateService.new(reservation_params).call

        if result.success?
          render_success(result.reservations.map { |reservation| serialize_reservation(reservation) }, status: :created)
        else
          render_error(result.errors)
        end
      end

      def cancel
        reservation = Reservation.find(params[:id])
        result = Reservations::CancelService.new(reservation).call

        if result.success?
          render_success(serialize_reservation(result.reservation))
        else
          render_error(result.errors)
        end
      end

      private

      def reservation_params
        params.require(:reservation).permit(
          :room_id,
          :user_id,
          :title,
          :starts_at,
          :ends_at,
          :recurring,
          :recurring_until
        )
      end

      def serialize_reservation(reservation)
        reservation.as_json(
          only: %i[id room_id user_id title starts_at ends_at recurring recurring_until cancelled_at]
        )
      end
    end
  end
end
