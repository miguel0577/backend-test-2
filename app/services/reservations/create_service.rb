module Reservations
  class CreateService
    Result = Struct.new(:success?, :reservations, :errors, keyword_init: true)

    VALID_RECURRING_TYPES = %w[daily weekly].freeze

    def initialize(params)
      @params = params.to_h.symbolize_keys
    end

    def call
      occurrence_attributes, setup_errors = build_occurrence_attributes
      return failure(setup_errors) if setup_errors.any?

      created_reservations = []
      errors = []

      ActiveRecord::Base.transaction do
        occurrence_attributes.each do |attributes|
          reservation = Reservation.new(attributes)

          if reservation.save
            created_reservations << reservation
          else
            errors = reservation.errors.full_messages
            raise ActiveRecord::Rollback
          end
        end
      end

      return failure(errors) if errors.any?

      success(created_reservations)
    end

    private

    attr_reader :params

    def build_occurrence_attributes
      recurring = params[:recurring]

      return [[base_attributes], []] if recurring.blank?

      unless VALID_RECURRING_TYPES.include?(recurring)
        return [[], ['Recurring must be nil, daily or weekly']]
      end

      recurring_until = params[:recurring_until]
      starts_at = params[:starts_at]
      ends_at = params[:ends_at]

      return [[], ['recurring_until is required for recurring reservations']] if recurring_until.blank?
      return [[], ['starts_at and ends_at are required']] if starts_at.blank? || ends_at.blank?

      if recurring_until < starts_at.to_date
        return [[], ['recurring_until must be on or after starts_at date']]
      end

      step_days = recurring == 'daily' ? 1 : 7
      starts_cursor = starts_at
      ends_cursor = ends_at
      all_attributes = []

      while starts_cursor.to_date <= recurring_until
        all_attributes << base_attributes.merge(starts_at: starts_cursor, ends_at: ends_cursor)
        starts_cursor += step_days.days
        ends_cursor += step_days.days
      end

      [all_attributes, []]
    end

    def base_attributes
      {
        room_id: params[:room_id],
        user_id: params[:user_id],
        title: params[:title],
        starts_at: params[:starts_at],
        ends_at: params[:ends_at],
        recurring: params[:recurring],
        recurring_until: params[:recurring_until],
        cancelled_at: params[:cancelled_at]
      }
    end

    def success(reservations)
      Result.new(success?: true, reservations: reservations, errors: [])
    end

    def failure(errors)
      Result.new(success?: false, reservations: [], errors: Array(errors))
    end
  end
end
