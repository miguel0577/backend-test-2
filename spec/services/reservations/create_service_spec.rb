require 'rails_helper'

RSpec.describe Reservations::CreateService, type: :service do
  let(:base_date) { Date.current.next_occurring(:monday) }
  let(:room) { create(:room, capacity: 10) }
  let(:user) { create(:user, max_capacity_allowed: 10, is_admin: false) }

  def local_time(date, hour, min = 0)
    Time.zone.local(date.year, date.month, date.day, hour, min, 0)
  end

  describe '#call' do
    it 'creates a valid single reservation' do
      params = {
        room_id: room.id,
        user_id: user.id,
        title: 'Single reservation',
        starts_at: local_time(base_date, 10),
        ends_at: local_time(base_date, 11),
        recurring: nil,
        recurring_until: nil
      }

      result = described_class.new(params).call

      expect(result.success?).to be(true)
      expect(result.errors).to be_empty
      expect(result.reservations.size).to eq(1)
      expect(result.reservations.first).to be_persisted
      expect(result.reservations.first.recurring).to be_nil
    end

    it 'creates daily recurring reservations until recurring_until' do
      params = {
        room_id: room.id,
        user_id: user.id,
        title: 'Daily standup',
        starts_at: local_time(base_date, 10),
        ends_at: local_time(base_date, 11),
        recurring: 'daily',
        recurring_until: base_date + 2.days
      }

      result = described_class.new(params).call

      expect(result.success?).to be(true)
      expect(result.errors).to be_empty
      expect(result.reservations.size).to eq(3)
      expect(result.reservations.map(&:starts_at)).to contain_exactly(
        local_time(base_date, 10),
        local_time(base_date + 1.day, 10),
        local_time(base_date + 2.days, 10)
      )
    end

    it 'creates weekly recurring reservations until recurring_until' do
      params = {
        room_id: room.id,
        user_id: user.id,
        title: 'Weekly sync',
        starts_at: local_time(base_date, 10),
        ends_at: local_time(base_date, 11),
        recurring: 'weekly',
        recurring_until: base_date + 14.days
      }

      result = described_class.new(params).call

      expect(result.success?).to be(true)
      expect(result.errors).to be_empty
      expect(result.reservations.size).to eq(3)
      expect(result.reservations.map(&:starts_at)).to contain_exactly(
        local_time(base_date, 10),
        local_time(base_date + 7.days, 10),
        local_time(base_date + 14.days, 10)
      )
    end

    it 'rolls back all reservations when one recurring occurrence is invalid' do
      create(:reservation,
             room: room,
             user: user,
             starts_at: local_time(base_date + 1.day, 10),
             ends_at: local_time(base_date + 1.day, 11),
             title: 'Existing conflict')

      params = {
        room_id: room.id,
        user_id: user.id,
        title: 'Daily recurring with conflict',
        starts_at: local_time(base_date, 10),
        ends_at: local_time(base_date, 11),
        recurring: 'daily',
        recurring_until: base_date + 2.days
      }

      expect do
        @result = described_class.new(params).call
      end.not_to change(Reservation, :count)

      expect(@result.success?).to be(false)
      expect(@result.reservations).to eq([])
      expect(@result.errors).to include('Room already has an active reservation in this time range')
      expect(Reservation.where(title: 'Daily recurring with conflict')).to be_empty
    end
  end
end
