require 'test_helper'

class MonthlyReportTest < ActiveSupport::TestCase
  test '出発月で集計し、往復・複数明細と明細なしの出張を一度ずつ加算する' do
    date = Date.new(2026, 12, 31)
    trip = create(:accommodation_schedule, date: date)
    employee = trip.employee
    create(:trip_expense, schedule: trip, round: true, price: 2200)
    create(:trip_expense, schedule: trip, round: false, price: 300)
    create(:one_day_schedule, employee: employee, date: date.beginning_of_month)
    create(:one_day_schedule, employee: employee, date: date.tomorrow)
    create(:one_day_schedule, date: date)

    report = MonthlyReport.new(employee, date)
    assert_equal 2, report.schedules.size
    assert_equal 6000, report.daily_allowance_amount
    assert_equal 5000, report.accommodation_charge_amount
    assert_equal 2500, report.transport_amount
    assert_equal 13500, report.total
    assert_equal report.total, employee.monthly_total(2026, 12)
    assert_equal 1000, employee.monthly_total(2027, 1)
    assert_equal 0, employee.monthly_total(2027, 2)
  end

  test '単価改定後も用件変更だけなら保存額を維持し、日数変更で再計算する' do
    trip = create(:accommodation_schedule)
    trip.daily_allowance.update!(accommodation_day_allowance: 3500)
    trip.accommodation_charge.update!(amount: 9000)
    trip.reload.update!(business: '商談')
    assert_equal 10000, trip.reload.total
    assert_equal 10000, trip.employee.monthly_total(trip.date.year, trip.date.month)
    trip.update!(days: 3)
    assert_equal 28000, trip.reload.total
  end
end
