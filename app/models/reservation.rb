class Reservation < ApplicationRecord
  belongs_to :room
  belongs_to :user

  scope :active, -> { where(cancelled_at: nil) }
  scope :future, -> { where('starts_at > ?', Time.current) }

  validate :no_overlapping_reservations
  validate :maximum_duration_of_four_hours
  validate :within_business_hours
  validate :room_capacity_allowed_for_user
  validate :active_future_reservation_limit_for_user

  private

  def no_overlapping_reservations
    return if room_id.blank? || starts_at.blank? || ends_at.blank?

    overlaps = Reservation.active
                          .where(room_id: room_id)
                          .where.not(id: id)
                          .where('starts_at < ? AND ends_at > ?', ends_at, starts_at)
                          .exists?

    errors.add(:base, 'Room already has an active reservation in this time range') if overlaps
  end

  def maximum_duration_of_four_hours
    return if starts_at.blank? || ends_at.blank?

    duration = ends_at - starts_at
    errors.add(:ends_at, 'must be after start time') if duration <= 0
    errors.add(:base, 'Reservation cannot last more than 4 hours') if duration > 4.hours
  end

  def within_business_hours
    return if starts_at.blank? || ends_at.blank?

    [starts_at, ends_at].each do |time|
      unless time.on_weekday?
        errors.add(:base, 'Reservations are allowed only Monday through Friday')
        break
      end
    end

    return if errors.any?

    starts_in_range = starts_at.hour >= 9
    ends_in_range = ends_at.hour < 18 || (ends_at.hour == 18 && ends_at.min.zero? && ends_at.sec.zero?)

    unless starts_in_range && ends_in_range
      errors.add(:base, 'Reservations are allowed only between 09:00 and 18:00')
    end
  end

  def room_capacity_allowed_for_user
    return if room.blank? || user.blank? || user.is_admin?

    if room.capacity.to_i > user.max_capacity_allowed.to_i
      errors.add(:base, 'Room capacity exceeds user max_capacity_allowed')
    end
  end

  def active_future_reservation_limit_for_user
    return if user.blank? || user.is_admin? || starts_at.blank?

    active_future_count = user.reservations.active.future.where.not(id: id).count
    return unless active_future_count >= 3

    errors.add(:base, 'User cannot have more than 3 active future reservations')
  end
end
