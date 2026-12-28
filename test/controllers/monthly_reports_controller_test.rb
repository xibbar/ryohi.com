require 'test_helper'

class MonthlyReportsControllerTest < ActionController::TestCase
  setup do
    @user = create(:user)
    login_user @user, signin_path
    @company = create(:company, user: @user)
    @employee = create(:employee, company: @company)
  end

  test "should get index" do
    get :index
    assert_response :success
  end

  test "should get show" do
    get :show, params: {employee_id: @employee.id}
    assert_response :success
  end

  test "月別印刷には対象月の明細と宿泊費・日当・交通費の合計を表示する" do
    create_monthly_trip
    get :show, params: { employee_id: @employee.id, year: 2023, month: 1 }
    assert_response :success
    assert_select '#monthly_report_print', count: 1
    assert_select 'td', text: /仙台出張/
    assert_select 'td', text: /翌月分/, count: 0
    assert_select 'td strong', text: /18,500/
  end

  test "弥生出力に指定月の借方・貸方を同額で出力する" do
    create_monthly_trip
    allowed = Setting.yayoi_export
    original = allowed.dup
    begin
      allowed.replace([@user.id])
      get :export_to_yayoi, params: { company_id: @company.id, from_month: '202301', to_month: '202301' }
      assert_response :success
      assert_match(/yayoi_202301-202301.txt/, response.headers['Content-Disposition'])
      rows = CSV.parse(response.body.dup.force_encoding('Windows-31J').encode('UTF-8'))
      assert_equal 1, rows.size
      assert_equal 25, rows.first.size
      assert_equal ['旅費交通費', '18500', '18500'], rows.first.values_at(4, 8, 14)
      assert_equal "#{@employee.name} 2023年1月", rows.first[16]
    ensure
      allowed.replace(original)
    end
  end

  private

  def create_monthly_trip
    rate = create(:daily_allowance, company: @company)
    hotel = create(:accommodation_charge, company: @company)
    trip = create(:accommodation_schedule, employee: @employee, date: Date.new(2023, 1, 10),
                  daily_allowance: rate, accommodation_charge: hotel, destination: '仙台出張')
    create(:trip_expense, schedule: trip, price: 8500)
    create(:one_day_schedule, employee: @employee, daily_allowance: rate,
           date: Date.new(2023, 2, 1), destination: '翌月分')
  end
end
