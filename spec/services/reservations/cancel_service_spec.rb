require 'rails_helper'

RSpec.describe Reservations::CancelService, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:room) { create(:room, capacity: 10) }
  let(:user) { create(:user, max_capacity_allowed: 10, is_admin: false) }

  around do |example|
    monday = Date.current.next_occurring(:monday)
    travel_to Time.zone.local(monday.year, monday.month, monday.day, 9, 0, 0) do
      example.run
    end
  end

  describe '#call' do
    it 'cancels reservation when starts_at is more than 60 minutes from now' do
      reservation = create(:reservation,
                           room: room,
                           user: user,
                           starts_at: 2.hours.from_now.change(min: 0),
                           ends_at: 3.hours.from_now.change(min: 0),
                           cancelled_at: nil)

      result = described_class.new(reservation).call

      expect(result.success?).to be(true)
      expect(result.errors).to be_empty
      expect(result.reservation.reload.cancelled_at).not_to be_nil
    end

    it 'does not cancel reservation when starts_at is within 60 minutes' do
      reservation = create(:reservation,
                           room: room,
                           user: user,
                           starts_at: 50.minutes.from_now,
                           ends_at: 110.minutes.from_now,
                           cancelled_at: nil)

      result = described_class.new(reservation).call

      expect(result.success?).to be(false)
      expect(result.errors).to include('Reservation can only be cancelled more than 60 minutes before start')
      expect(result.reservation.reload.cancelled_at).to be_nil
    end

    it 'does not cancel reservation when starts_at is exactly 60 minutes from now' do
      reservation = create(:reservation,
                           room: room,
                           user: user,
                           starts_at: 60.minutes.from_now,
                           ends_at: 2.hours.from_now.change(min: 0),
                           cancelled_at: nil)

      result = described_class.new(reservation).call

      expect(result.success?).to be(false)
      expect(result.errors).to include('Reservation can only be cancelled more than 60 minutes before start')
      expect(result.reservation.reload.cancelled_at).to be_nil
    end
  end
end
