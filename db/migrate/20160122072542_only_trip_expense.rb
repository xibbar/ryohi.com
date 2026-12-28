class OnlyTripExpense < ActiveRecord::Migration[4.2]
  def change
    add_column :schedules, :trip_expense_only, :boolean, default: false, null: false
  end
end
