class CreateBridges < ActiveRecord::Migration[4.2]
  def change
    create_table :bridges do |t|
      t.integer  :company_id
      t.integer  :position
      t.integer  :target_company_id

      t.timestamps null: true
    end
  end
end
