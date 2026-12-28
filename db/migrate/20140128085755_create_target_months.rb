class CreateTargetMonths < ActiveRecord::Migration[4.2]
  def change
    create_table :target_months do |t|
      t.integer  :company_id
      t.integer  :employee_id
      t.string   :employee_name
      t.integer  :year
      t.integer  :month

      t.timestamps null: true
    end
  end
end
