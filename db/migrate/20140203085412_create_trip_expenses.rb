class CreateTripExpenses < ActiveRecord::Migration[4.2]
  def change
    create_table :trip_expenses do |t|
      t.integer  :schedule_id
      t.string   :section
      t.boolean  :round,  null: false, default: true
      t.string   :way
      t.integer  :price

      t.timestamps null: true
    end
  end
end
