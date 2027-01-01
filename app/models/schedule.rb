class Schedule < ActiveRecord::Base
  belongs_to :employee
  belongs_to :daily_allowance
  belongs_to :accommodation_charge, optional: true
  has_many :trip_expenses, -> { order created_at: :asc }, dependent: :destroy

  scope :departing_in, ->(month) { where(date: month.beginning_of_month...month.next_month.beginning_of_month) }

  before_validation :create_charges, if: :pricing_changed?

  validates :days, :destination, :business, :daily_allowance_amount, :accommodation_charge_amount, :date, presence: true
  validates :accommodation_charge_id, presence: true, if: :accommodation_charge_id_required?

  paginates_per 15

  # Resolve even unchanged IDs against the selected employee on partial updates.
  def save_for(user, attributes)
    assign_attributes(attributes)
    if employee_id.blank?
      self.daily_allowance = nil
      self.accommodation_charge = nil
    else
      self.employee = user.employees.find(employee_id)
      company = employee.company
      self.daily_allowance = company.daily_allowances.find(daily_allowance_id) if daily_allowance_id
      self.accommodation_charge = company.accommodation_charges.find(accommodation_charge_id) if accommodation_charge_id
    end
    save
  end

  def transport_amount
    return trip_expenses.sum(:price) unless trip_expenses.loaded?

    trip_expenses.sum { |expense| expense.persisted? ? expense.price : 0 }
  end

  def total
    daily_allowance_amount + accommodation_charge_amount + transport_amount
  end

  def accommodation_charge_id_required?
    days && days > 1
  end

  private

  def pricing_changed?
    new_record? || will_save_change_to_days? || will_save_change_to_daily_allowance_id? ||
      will_save_change_to_accommodation_charge_id?
  end

  def create_charges
    self.daily_allowance_amount = nil
    self.accommodation_charge_amount = nil
    return unless daily_allowance && days&.positive?

    if days == 1
      self.daily_allowance_amount = daily_allowance.one_day_allowance
      self.accommodation_charge_amount = 0
      self.accommodation_charge = nil
    elsif accommodation_charge
      nights = days - 1
      self.daily_allowance_amount = daily_allowance.accommodation_day_allowance * nights +
                                    daily_allowance.return_day_allowance
      self.accommodation_charge_amount = accommodation_charge.amount * nights
    end
  end
end
