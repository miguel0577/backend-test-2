require 'rails_helper'

RSpec.describe Reservation, type: :model do
  let(:base_date) { Date.current.next_occurring(:monday) }
  let(:room) { create(:room, capacity: 10) }
  let(:other_room) { create(:room, capacity: 10) }
  let(:user) { create(:user, max_capacity_allowed: 10, is_admin: false) }

  def local_time(date, hour, min = 0)
    Time.zone.local(date.year, date.month, date.day, hour, min, 0)
  end

  describe 'associations' do
    it { is_expected.to belong_to(:room) }
    it { is_expected.to belong_to(:user) }
  end

  describe 'scopes' do
    it 'returns only non-cancelled reservations in active scope' do
      active = create(:reservation, cancelled_at: nil)
      create(:reservation, :cancelled)

      expect(Reservation.active).to contain_exactly(active)
    end

    it 'returns only future reservations in future scope' do
      future_reservation = create(:reservation,
                                  starts_at: local_time(base_date, 10),
                                  ends_at: local_time(base_date, 11))
      create(:reservation,
             starts_at: local_time(base_date - 7.days, 10),
             ends_at: local_time(base_date - 7.days, 11))

      expect(Reservation.future).to contain_exactly(future_reservation)
    end
  end

  describe 'BR1: no overlapping reservations' do
    it 'is invalid when another active reservation in same room overlaps' do
      create(:reservation,
             room: room,
              starts_at: local_time(base_date, 10),
              ends_at: local_time(base_date, 11))

      reservation = build(:reservation,
                          room: room,
                          user: user,
                          starts_at: local_time(base_date, 10, 30),
                          ends_at: local_time(base_date, 11, 30))

      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include('Room already has an active reservation in this time range')
    end

    it 'is valid when periods do not overlap' do
      create(:reservation,
             room: room,
              starts_at: local_time(base_date, 10),
              ends_at: local_time(base_date, 11))

      reservation = build(:reservation,
                          room: room,
                          user: user,
                          starts_at: local_time(base_date, 11),
                          ends_at: local_time(base_date, 12))

      expect(reservation).to be_valid
    end

    it 'is valid when overlap exists in different room' do
      create(:reservation,
             room: room,
              starts_at: local_time(base_date, 10),
              ends_at: local_time(base_date, 11))

      reservation = build(:reservation,
                          room: other_room,
                          user: user,
                          starts_at: local_time(base_date, 10, 30),
                          ends_at: local_time(base_date, 11, 30))

      expect(reservation).to be_valid
    end
  end

  describe 'BR2: maximum duration 4 hours' do
    it 'is invalid when reservation lasts more than 4 hours' do
      reservation = build(:reservation,
                          room: room,
                          user: user,
                          starts_at: local_time(base_date, 9),
                          ends_at: local_time(base_date, 13, 1))

      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include('Reservation cannot last more than 4 hours')
    end

    it 'is valid when reservation lasts exactly 4 hours' do
      reservation = build(:reservation,
                          room: room,
                          user: user,
                          starts_at: local_time(base_date, 9),
                          ends_at: local_time(base_date, 13))

      expect(reservation).to be_valid
    end
  end

  describe 'BR3: business hours Monday-Friday 09:00-18:00' do
    it 'is invalid on weekends' do
      saturday = Date.current.next_occurring(:saturday)
      reservation = build(:reservation,
                          room: room,
                          user: user,
                          starts_at: local_time(saturday, 10),
                          ends_at: local_time(saturday, 11))

      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include('Reservations are allowed only Monday through Friday')
    end

    it 'is invalid outside business hours' do
      reservation = build(:reservation,
                          room: room,
                          user: user,
                          starts_at: local_time(base_date, 8, 30),
                          ends_at: local_time(base_date, 10))

      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include('Reservations are allowed only between 09:00 and 18:00')
    end

    it 'is valid within business hours' do
      reservation = build(:reservation,
                          room: room,
                          user: user,
                          starts_at: local_time(base_date, 10),
                          ends_at: local_time(base_date, 12))

      expect(reservation).to be_valid
    end
  end

  describe 'BR4: capacity restriction by user' do
    it 'is invalid for non-admin user booking over max capacity allowed' do
      small_limit_user = create(:user, max_capacity_allowed: 5, is_admin: false)
      large_room = create(:room, capacity: 10)

      reservation = build(:reservation, room: large_room, user: small_limit_user)

      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include('Room capacity exceeds user max_capacity_allowed')
    end

    it 'is valid for admin user booking any room capacity' do
      admin = create(:user, :admin, max_capacity_allowed: 1)
      large_room = create(:room, capacity: 30)

      reservation = build(:reservation, room: large_room, user: admin)

      expect(reservation).to be_valid
    end
  end

  describe 'BR5: max 3 active future reservations for non-admin users' do
    it 'is invalid for non-admin when creating a 4th active future reservation' do
      3.times do |i|
        date = base_date + i.days
        create(:reservation,
               user: user,
               room: create(:room, capacity: 10),
               starts_at: local_time(date, 10),
               ends_at: local_time(date, 11),
               cancelled_at: nil)
      end

      fourth = build(:reservation,
                     user: user,
                     room: room,
                     starts_at: local_time(base_date + 3.days, 10),
                     ends_at: local_time(base_date + 3.days, 11))

      expect(fourth).not_to be_valid
      expect(fourth.errors[:base]).to include('User cannot have more than 3 active future reservations')
    end

    it 'ignores cancelled and past reservations for the limit' do
      create(:reservation,
             user: user,
             room: create(:room, capacity: 10),
              starts_at: local_time(base_date - 7.days, 10),
              ends_at: local_time(base_date - 7.days, 11),
             cancelled_at: nil)

      create(:reservation,
             user: user,
             room: create(:room, capacity: 10),
              starts_at: local_time(base_date, 10),
              ends_at: local_time(base_date, 11),
             cancelled_at: Time.current)

      2.times do |i|
         date = base_date + (i + 1).days
        create(:reservation,
               user: user,
               room: create(:room, capacity: 10),
           starts_at: local_time(date, 10),
           ends_at: local_time(date, 11),
               cancelled_at: nil)
      end

      next_valid = build(:reservation,
                         user: user,
                         room: room,
                         starts_at: local_time(base_date + 3.days, 10),
                         ends_at: local_time(base_date + 3.days, 11))

      expect(next_valid).to be_valid
    end

    it 'is valid for admin users regardless of active future reservations count' do
      admin = create(:user, :admin)

      4.times do |i|
       date = base_date + i.days
        create(:reservation,
               user: admin,
               room: create(:room, capacity: 10),
         starts_at: local_time(date, 10),
         ends_at: local_time(date, 11),
               cancelled_at: nil)
      end

      another = build(:reservation,
                      user: admin,
                      room: room,
           starts_at: local_time(base_date + 4.days, 10),
           ends_at: local_time(base_date + 4.days, 11))

      expect(another).to be_valid
    end
  end
end
