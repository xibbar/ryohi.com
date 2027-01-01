class MonthlyReport
  attr_reader :schedules

  def initialize(employee, month)
    @schedules = employee.schedules.departing_in(month).preload(:trip_expenses).reorder(date: :asc, id: :asc)
  end

  def daily_allowance_amount
    schedules.sum(&:daily_allowance_amount)
  end

  def accommodation_charge_amount
    schedules.sum(&:accommodation_charge_amount)
  end

  def transport_amount
    schedules.sum(&:transport_amount)
  end

  def total
    daily_allowance_amount + accommodation_charge_amount + transport_amount
  end
end
