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
        render json: { data: summary(trip).merge(trip_expenses: trip.trip_expenses.map { |item| expense_fields(item) }) }
      end

      def monthly_report
        report = MonthlyReport.new(employee, month)
        render json: { data: amounts(report).merge(employee_id: employee.id, month: params[:month],
                                                   schedule_count: report.schedules.length) }
      end

      private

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
