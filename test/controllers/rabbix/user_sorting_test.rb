require 'test_helper'

class Rabbix::UserSortingTest < ActionController::TestCase
  tests Rabbix::UsersController

  setup do
    @original = Setting.values_at(:basic_name, :basic_pass, :per_page)
    Setting.basic_name = "test-admin"
    Setting.basic_pass = "test-only"
    @request.headers["Authorization"] =
      ActionController::HttpAuthentication::Basic.encode_credentials("test-admin", "test-only")
    @a = create(:user, login: "a001", name: "Team A", prefecture: "A", staff_restrict: 2,
                created_at: 2.days.ago, expires_at: Date.current + 1.month)
    @b = create(:user, login: "b001", name: "Team B", prefecture: "B", staff_restrict: 4,
                created_at: 1.day.ago, expires_at: Date.current + 2.months)
    company = create(:company, user: @b)
    employee = create(:employee, company: company)
    schedule = create(:one_day_schedule, employee: employee)
    create_list(:trip_expense, 3, schedule: schedule)
    create(:employee, company: company)
  end

  teardown do
    Setting.basic_name, Setting.basic_pass, Setting.per_page = @original
  end

  test "each header sorts in both directions including users without activity" do
    User::ADMIN_SORT_COLUMNS.each do |column|
      get :index, params: { order: column }
      assert_response :success
      assert_equal [@a.login, @b.login], logins, column
      assert_select 'th[aria-sort="ascending"] a.btn-primary', text: '▲', count: 1
      get :index, params: { order: "#{column} DESC" }
      assert_equal [@b.login, @a.login], logins, column
      assert_select 'th[aria-sort="descending"] a.btn-primary', text: '▼', count: 1
    end
    assert_select 'thead th a', count: 18
    assert_equal %w[2 1 3], [3, 5, 6].map { |i| css_select('tbody tr').first.css('td')[i].text.strip }
  end

  test "counts sort independently across companies and exclude deleted staff" do
    2.times do
      company = create(:company, user: @a)
      create(:one_day_schedule, employee: create(:employee, company: company))
    end
    deleted = create(:employee, company: @a.companies.first)
    deleted.destroy

    get :index, params: { order: "employee_count DESC" }
    assert_equal [@b.login, @a.login], logins # equal counts use descending ID
    get :index, params: { order: "schedule_count DESC" }
    assert_equal [@a.login, @b.login], logins
    get :index, params: { order: "trip_expense_count DESC" }
    assert_equal [@b.login, @a.login], logins
  end

  test "editing a limit still renders the activity counts in the updated row" do
    put :update_staff_restrict, params: { id: @b.id, user: { staff_restrict: 8 } }, xhr: true
    assert_response :success
    assert_equal 8, @b.reload.staff_restrict
    assert_includes response.body, "staff_restrict"
  end

  test "sorting preserves the name and resets the page while pagination preserves the order" do
    create(:user, name: "Other")
    Setting.per_page = 1
    get :index, params: { name: 'Team', order: 'login DESC', page: 2 }
    assert_equal [@a.login], logins
    assert_select 'input[name="name"][value="Team"]'
    assert_select 'input[name="order"][value="login DESC"]'
    assert_select "thead a[href=?]", rabbix_users_path(name: 'Team', order: 'name')
    assert_select '.pagination a[href]' do |links|
      links.each do |link|
        query = Rack::Utils.parse_query(URI.parse(link['href']).query)
        assert_equal ['Team', 'login DESC'], query.values_at('name', 'order')
      end
    end
  end

  test "invalid order falls back to newest first and missing expiry always comes last" do
    c = create(:user, expires_at: nil)
    get :index, params: { order: "unknown DESC" }
    assert_equal [c.login, @b.login, @a.login], logins
    get :index, params: { order: "expires_at DESC" }
    assert_equal [@b.login, @a.login, c.login], logins
    get :index, params: { order: "expires_at" }
    assert_equal [@a.login, @b.login, c.login], logins
  end

  private

  def logins
    css_select('tbody tr td:first-child').map { |cell| cell.text.strip }
  end
end
