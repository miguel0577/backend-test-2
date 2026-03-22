require 'rails_helper'

RSpec.describe 'Api::V1::Reservations', type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:room) { create(:room, capacity: 10) }
  let(:user) { create(:user, max_capacity_allowed: 10, is_admin: false) }

  around do |example|
    monday = Date.current.next_occurring(:monday)
    travel_to Time.zone.local(monday.year, monday.month, monday.day, 9, 0, 0) do
      example.run
    end
  end

  describe 'POST /api/v1/reservations' do
    it 'creates reservation and returns 201' do
      post '/api/v1/reservations', params: {
        reservation: {
          room_id: room.id,
          user_id: user.id,
          title: 'Planning',
          starts_at: 1.day.from_now.change(hour: 10),
          ends_at: 1.day.from_now.change(hour: 11),
          recurring: nil,
          recurring_until: nil
        }
      }

      expect(response).to have_http_status(:created)
      body = JSON.parse(response.body)
      expect(body['data']).to be_an(Array)
      expect(body['data'].size).to eq(1)
      expect(body['data'].first['title']).to eq('Planning')
    end

    it 'returns 422 with errors when business rule fails' do
      create(:reservation,
             room: room,
             user: user,
             starts_at: 1.day.from_now.change(hour: 10),
             ends_at: 1.day.from_now.change(hour: 11))

      post '/api/v1/reservations', params: {
        reservation: {
          room_id: room.id,
          user_id: user.id,
          title: 'Conflict',
          starts_at: 1.day.from_now.change(hour: 10, min: 30),
          ends_at: 1.day.from_now.change(hour: 11, min: 30)
        }
      }

      expect(response).to have_http_status(422)
      body = JSON.parse(response.body)
      expect(body['errors']).to include('Room already has an active reservation in this time range')
    end
  end

  describe 'PATCH /api/v1/reservations/:id/cancel' do
    it 'cancels reservation and returns 200 when allowed' do
      reservation = create(:reservation,
                           room: room,
                           user: user,
                           starts_at: 2.hours.from_now,
                           ends_at: 3.hours.from_now)

      patch "/api/v1/reservations/#{reservation.id}/cancel"

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['data']['id']).to eq(reservation.id)
      expect(reservation.reload.cancelled_at).not_to be_nil
    end

    it 'returns 422 when cancellation is not allowed' do
      reservation = create(:reservation,
                           room: room,
                           user: user,
                           starts_at: 30.minutes.from_now,
                           ends_at: 90.minutes.from_now)

      patch "/api/v1/reservations/#{reservation.id}/cancel"

      expect(response).to have_http_status(422)
      body = JSON.parse(response.body)
      expect(body['errors']).to include('Reservation can only be cancelled more than 60 minutes before start')
      expect(reservation.reload.cancelled_at).to be_nil
    end
  end
end
