class RenameColumnSchedules < ActiveRecord::Migration[4.2]
  def change
    rename_column :schedules, :accommodation_charges, :accommodation_charge_amount
    rename_column :schedules, :daily_allowance, :daily_allowance_amount
  end
end
