module Api
  module V1
    class TravelController < BaseController
      PAGE_SIZE = 20

      def me
        render json: { data: { id: @user.id, expired: !!@user.expired? } }
      end

      def companies
        render json: { data: @user.companies.map { |company| company.slice(:id, :name) } }
      end

      def options
        company = @user.companies.find(positive_integer(:company_id))
        render json: { data: {
          employees: company.employees.map { |item| item.slice(:id, :name) },
          daily_allowances: company.daily_allowances.map do |item|
            item.slice(:id, :name, :one_day_allowance, :accommodation_day_allowance, :return_day_allowance)
          end,
          accommodation_charges: company.accommodation_charges.map { |item| item.slice(:id, :name, :amount) },
          expense_templates: company.expense_templates.map do |item|
            expense_fields(item).merge(needs_review: item.updated_at < TaxIncreaseTime)
          end
        } }
      end

      def schedules
        page = params.key?(:page) ? positive_integer(:page) : 1
        trips = @user.schedules.departing_in(month)
        trips = trips.where(employee_id: employee.id) if params.key?(:employee_id)
        rows = trips.reorder(date: :desc, id: :desc).preload(:trip_expenses)
                    .offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
        render json: {
          data: rows.first(PAGE_SIZE).map { |trip| summary(trip) },
          meta: { page: page, per_page: PAGE_SIZE, has_next: rows.size > PAGE_SIZE }
        }
      end

      def schedule
        trip = @user.schedules.preload(:trip_expenses).find(positive_integer(:schedule_id))
        render json: { data: detail(trip) }
      end

      def monthly_report
        report = MonthlyReport.new(employee, month)
        render json: { data: amounts(report).merge(employee_id: employee.id, month: params[:month],
                                                   schedule_count: report.schedules.length) }
      end

      def create_schedule
        submit('POST /api/v1/schedules') { |input| input.create_schedule(@user) }
      end

      def add_expense
        id = positive_integer(:schedule_id)
        submit("POST /api/v1/schedules/#{id}/trip_expenses") do |input|
          input.add_expense(@user.schedules.lock('FOR UPDATE OF schedules').find(id))
        end
      end

      private

      def submit(endpoint)
        return failure(415, 'unsupported_media_type', 'JSONで送信してください') unless request.media_type == 'application/json'

        key = request.headers['Idempotency-Key']
        raise InvalidParameter, 'Idempotency-Key' unless key&.match?(/\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/)
        raise InvalidParameter, 'query' unless request.query_string.empty?

        body = JSON.parse(request.raw_post)
        raise InvalidParameter, 'body' unless body.is_a?(Hash)

        payload = MobileSubmission.submit(user: @user, endpoint: endpoint, key: key, body: body) do
          trip = yield TravelInput.new(body)
          detail(trip)
        end
        render json: payload, status: :created
      rescue JSON::ParserError
        failure(400, 'invalid_json', 'JSONを確認してください')
      rescue MobileSubmission::Conflict
        failure(409, 'idempotency_conflict', '同じキーで異なる内容が送信されました', 'Idempotency-Key')
      rescue TravelInput::Invalid => error
        failure(422, error.code, error.message, error.field)
      rescue ActiveRecord::RecordInvalid => error
        field = error.record.errors.first.attribute.to_s
        failure(422, 'invalid', '登録内容を確認してください', field)
      rescue ActiveModel::RangeError
        failure(422, 'out_of_range', '金額の上限を超えています')
      end

      def detail(trip)
        trip.trip_expenses.load
        summary(trip).merge(trip_expenses: trip.trip_expenses.map { |item| expense_fields(item) })
      end

      def positive_integer(key)
        value = params[key]
        return value.to_i if value.is_a?(String) && value.match?(/\A[1-9]\d{0,9}\z/) && value.to_i <= 2_147_483_647

        raise InvalidParameter, key.to_s
      end

      def month
        value = params[:month]
        raise InvalidParameter, 'month' unless value.is_a?(String) &&
          value.match?(/\A(?!0000)\d{4}-(0[1-9]|1[0-2])\z/)

        Date.iso8601("#{value}-01")
      end

      def employee
        @employee ||= @user.employees.find(positive_integer(:employee_id))
      end

      def expense_fields(item)
        item.slice(:id, :section, :way, :round, :price)
      end

      def amounts(item)
        { daily_allowance_amount: item.daily_allowance_amount, accommodation_charge_amount: item.accommodation_charge_amount,
          transport_amount: item.transport_amount, total: item.total }
      end

      def summary(trip)
        trip.slice(:id, :employee_id, :date, :days, :destination, :business,
                   :daily_allowance_id, :accommodation_charge_id).merge(amounts(trip))
      end
    end
  end
end
