module Api
  module V1
    class TravelInput
      class Invalid < StandardError
        attr_reader :field, :code

        def initialize(field, code, message)
          @field = field
          @code = code
          super(message)
        end
      end

      SCHEDULE = %w[employee_id daily_allowance_id date days destination business].freeze
      OPTIONAL = %w[accommodation_charge_id trip_expenses].freeze
      EXPENSE = %w[section way round price].freeze
      MAX_INT = 2_147_483_647

      def initialize(body)
        @body = body
      end

      def create_schedule(user)
        fields!(@body, SCHEDULE, OPTIONAL)
        %w[employee_id daily_allowance_id].each { |key| integer!(@body[key], key, 1..MAX_INT) }
        %w[destination business].each { |key| text!(@body[key], key) }
        integer!(@body['days'], 'days', 1..30)
        date = @body['date']
        invalid!('date') unless date.is_a?(String) && date.match?(/\A(?!0000)\d{4}-\d{2}-\d{2}\z/) &&
                               Date.valid_date?(*date.split('-').map(&:to_i))

        charge = @body['accommodation_charge_id']
        if @body['days'] == 1
          invalid!('accommodation_charge_id') unless charge.nil?
        else
          integer!(charge, 'accommodation_charge_id', 1..MAX_INT)
        end
        items = @body.fetch('trip_expenses', [])
        invalid!('trip_expenses') unless items.is_a?(Array) && items.size <= 50

        trip = Schedule.new
        unless trip.save_for(user, @body.except('trip_expenses'))
          raise ActiveRecord::RecordInvalid, trip
        end
        items.each_with_index { |item, index| append(trip, item, "trip_expenses[#{index}].") }
        trip
      end

      def add_expense(trip)
        append(trip, @body, '')
        trip
      end

      private

      def append(trip, item, prefix)
        fields!(item, EXPENSE, [], prefix)
        %w[section way].each { |key| text!(item[key], prefix + key) }
        invalid!(prefix + 'round') unless [true, false].include?(item['round'])
        integer!(item['price'], prefix + 'price', 0..MAX_INT)
        trip.trip_expenses.create!(item)
      end

      def fields!(item, required, optional, prefix = '')
        invalid!(prefix.delete_suffix('.')) unless item.is_a?(Hash)
        missing = (required - item.keys).first
        raise Invalid.new(prefix + missing, 'required', '必須項目です') if missing

        extra = (item.keys - required - optional).first
        raise Invalid.new(prefix + extra, 'unknown_field', '指定できない項目です') if extra
      end

      def integer!(value, field, range)
        invalid!(field) unless value.is_a?(Integer) && range.cover?(value)
      end

      def text!(value, field)
        invalid!(field) unless value.is_a?(String) && value.present? && !value.include?("\0")
      end

      def invalid!(field)
        raise Invalid.new(field, 'invalid', '入力値が正しくありません')
      end
    end
  end
end
