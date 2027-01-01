require 'test_helper'

class TravelAccessTest < ActionDispatch::IntegrationTest
  setup do
    @user = create(:user)
    @user.update!(state: 'active')
    @company = create(:company, user: @user)
    @other = create(:company, user: @user)
    @employee = create(:employee, company: @company)
    @trip = create(:accommodation_schedule, employee: @employee)
    post signin_path, params: { login: @user.login, password: 'password1234' }
    assert_redirected_to schedules_path
  end

  test '作成・更新とも他人の社員や削除済み社員を指定できない' do
    removed = create(:employee, company: @company)
    removed.destroy!
    [create(:employee), removed].each do |employee|
      reject_schedule(employee_id: employee.id)
    end
  end

  test '同一ユーザーの別会社でも単価を混在させない' do
    reject_schedule(daily_allowance_id: create(:daily_allowance, company: @other).id)
    reject_schedule(accommodation_charge_id: create(:accommodation_charge, company: @other).id)
    reject_schedule(employee_id: create(:employee, company: @other).id)
  end

  test '別会社の宿泊費を参照・変更・削除できない' do
    charge = create(:accommodation_charge, company: @other)
    path = company_accommodation_charge_path(@company, charge)
    assert_raises(ActiveRecord::RecordNotFound) { get path }
    assert_raises(ActiveRecord::RecordNotFound) { patch path, params: { accommodation_charge: { amount: 123 } } }
    assert_raises(ActiveRecord::RecordNotFound) { delete path }
    assert_equal charge.amount, charge.reload.amount
  end

  test '宿泊費の所属会社はURLで決まりフォームから移動できない' do
    charge = @trip.accommodation_charge
    patch company_accommodation_charge_path(@company, charge),
          params: { accommodation_charge: { company_id: @other.id, amount: 123 } }
    assert_equal @company.id, charge.reload.company_id
    assert_equal 123, charge.amount
  end

  test '出張の会社以外のテンプレートを読み込めない' do
    [@other, create(:company)].each do |company|
      template = create(:expense_template, company: company)
      assert_raises(ActiveRecord::RecordNotFound) do
        post merge_template_schedule_trip_expenses_path(@trip), params: { expense_template_id: template.id }
      end
    end
  end

  test '期限当日は交通費を登録でき翌日は登録できない' do
    @user.update!(expires_at: Date.current)
    path = schedule_trip_expenses_path(@trip)
    assert_difference('TripExpense.count', 1) { post path, params: { trip_expense: attributes_for(:trip_expense) } }
    @user.update!(expires_at: Date.yesterday)
    assert_no_difference('TripExpense.count') { post path, params: { trip_expense: attributes_for(:trip_expense) } }
    assert_redirected_to companies_path
  end

  test 'テンプレート登録はPOSTだけで受け付ける' do
    item = create(:trip_expense, schedule: @trip)
    path = add_template_schedule_trip_expense_path(@trip, item)
    get schedule_path(@trip)
    assert_select 'form[action=?][method=post]', path
    assert_raises(ActionController::RoutingError) { get path }
    assert_difference('ExpenseTemplate.count', 1) { post path }
  end

  test '他人の出張と論理削除された社員の出張には交通費を追加できない' do
    @employee.destroy!
    [@trip, create(:schedule)].each do |trip|
      assert_raises(ActiveRecord::RecordNotFound) { get schedule_path(trip) }
      assert_no_difference('TripExpense.count') do
        assert_raises(ActiveRecord::RecordNotFound) do
          post schedule_trip_expenses_path(trip), params: { trip_expense: attributes_for(:trip_expense) }
        end
      end
    end
  end

  test '同じ利用者の別会社への変更は社員と単価の所属が揃えば成功する' do
    employee = create(:employee, company: @other)
    rate = create(:daily_allowance, company: @other)
    charge = create(:accommodation_charge, company: @other)
    patch schedule_path(@trip), params: { schedule: { employee_id: employee.id,
                                                     daily_allowance_id: rate.id,
                                                     accommodation_charge_id: charge.id } }
    assert_redirected_to schedule_path(@trip)
    assert_equal employee, @trip.reload.employee
    assert_equal rate, @trip.daily_allowance
    assert_equal charge, @trip.accommodation_charge
  end

  private

  def reject_schedule(changes)
    original = @trip.reload.attributes
    fields = original.slice('date', 'days', 'business', 'destination', 'employee_id',
                            'daily_allowance_id', 'accommodation_charge_id')
    assert_no_difference('Schedule.count') do
      assert_raises(ActiveRecord::RecordNotFound) do
        post schedules_path, params: { schedule: fields.merge(changes.stringify_keys) }
      end
    end
    assert_raises(ActiveRecord::RecordNotFound) { patch schedule_path(@trip), params: { schedule: changes } }
    assert_equal original, @trip.reload.attributes
  end
end
