require 'test_helper'

class ScheduleTest < ActiveSupport::TestCase
  def create_trip(days, one_day_allowance)
    employee = create(:employee)
    allowance = create(:daily_allowance, company: employee.company,
                        one_day_allowance: one_day_allowance)
    create(:schedule, employee: employee, days: days, daily_allowance: allowance)
  end

  test "日帰り日当なしの場合1日" do
    schedule = create_trip(1, 0)
    assert_equal 0, schedule.daily_allowance_amount
    assert_equal 0, schedule.accommodation_charge_amount
  end

  test "日帰り日当なしの場合2日" do
    schedule = create_trip(2, 0)
    assert_equal 3000, schedule.daily_allowance_amount
    assert_equal 5000, schedule.accommodation_charge_amount
  end

  test "日帰り日当ありの場合1日" do
    schedule = create_trip(1, 1500)
    assert_equal 1500, schedule.daily_allowance_amount
    assert_equal 0, schedule.accommodation_charge_amount
  end

  test "日帰り日当ありの場合2日" do
    schedule = create_trip(2, 1500)
    assert_equal 3000, schedule.daily_allowance_amount
    assert_equal 5000, schedule.accommodation_charge_amount
  end

  test "旅費の登録2日" do
    schedule = create_trip(2, 1500)
    trip_expense = create(:trip_expense, schedule: schedule)
    assert_equal 3000, schedule.daily_allowance_amount
    assert_equal 5000, schedule.accommodation_charge_amount
    assert_equal 8500, trip_expense.price
    assert_equal 16500, schedule.total
    templates = schedule.employee.company.expense_templates
    assert_equal 0, templates.count
    assert trip_expense.add_template
    assert_equal 1, templates.count
    assert_equal 8500, templates.first.price
  end
end
