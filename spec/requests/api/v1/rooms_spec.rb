require 'rails_helper'

RSpec.describe 'Api::V1::Rooms', type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:room) { create(:room, name: 'Main room', capacity: 10) }
  let(:user) { create(:user) }

  around do |example|
    monday = Date.current.next_occurring(:monday)
    travel_to Time.zone.local(monday.year, monday.month, monday.day, 9, 0, 0) do
      example.run
    end
  end

  describe 'GET /api/v1/rooms/:id/availability' do
    it 'returns room reservations for requested date' do
      target_date = Date.current.next_occurring(:tuesday)
      create(:reservation,
             room: room,
             user: user,
             title: 'Morning meeting',
             starts_at: Time.zone.local(target_date.year, target_date.month, target_date.day, 10, 0, 0),
             ends_at: Time.zone.local(target_date.year, target_date.month, target_date.day, 11, 0, 0))

      create(:reservation,
             room: room,
             user: user,
             title: 'Other day',
             starts_at: Time.zone.local((target_date + 1.day).year, (target_date + 1.day).month, (target_date + 1.day).day, 10, 0, 0),
             ends_at: Time.zone.local((target_date + 1.day).year, (target_date + 1.day).month, (target_date + 1.day).day, 11, 0, 0))

      get "/api/v1/rooms/#{room.id}/availability", params: { date: target_date.to_s }

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['data']['room']['id']).to eq(room.id)
      expect(body['data']['date']).to eq(target_date.to_s)
      expect(body['data']['reservations'].size).to eq(1)
      expect(body['data']['reservations'].first['title']).to eq('Morning meeting')
    end
  end
end
