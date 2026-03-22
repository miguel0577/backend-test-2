module Reservations
  class CancelService
    Result = Struct.new(:success?, :reservation, :errors, keyword_init: true)

    def initialize(reservation)
      @reservation = reservation
    end

    def call
      return failure(['Reservation can only be cancelled more than 60 minutes before start']) unless cancellable?

      if reservation.update(cancelled_at: Time.current)
        success(reservation)
      else
        failure(reservation.errors.full_messages)
      end
    end

    private

    attr_reader :reservation

    def cancellable?
      reservation.starts_at.present? && reservation.starts_at > 60.minutes.from_now
    end

    def success(reservation)
      Result.new(success?: true, reservation: reservation, errors: [])
    end

    def failure(errors)
      Result.new(success?: false, reservation: reservation, errors: Array(errors))
    end
  end
end
