module Api
  module V1
    class RoomsController < ApplicationController
      def index
        rooms = Room.order(:id)
        render_success(rooms.as_json(only: %i[id name capacity has_projector has_video_conference floor]))
      end

      def show
        room = Room.find(params[:id])
        render_success(room.as_json(only: %i[id name capacity has_projector has_video_conference floor]))
      end

      def create
        return render_error('Only admin can create rooms') unless admin_request?

        room = Room.new(room_params)

        if room.save
          render_success(room.as_json(only: %i[id name capacity has_projector has_video_conference floor]), status: :created)
        else
          render_error(room.errors.full_messages)
        end
      end

      def availability
        room = Room.find(params[:id])
        date = parse_date_param
        return if performed?

        day_reservations = room.reservations.active
                               .where(starts_at: date.beginning_of_day..date.end_of_day)
                               .order(:starts_at)

        render_success(
          {
            room: room.as_json(only: %i[id name capacity]),
            date: date.to_s,
            reservations: day_reservations.as_json(only: %i[id starts_at ends_at title])
          }
        )
      end

      private

      def room_params
        params.require(:room).permit(:name, :capacity, :has_projector, :has_video_conference, :floor)
      end

      def admin_request?
        ActiveModel::Type::Boolean.new.cast(params[:is_admin])
      end

      def parse_date_param
        Date.iso8601(params.require(:date))
      rescue ArgumentError
        render_error('date must be in YYYY-MM-DD format')
        nil
      end
    end
  end
end
