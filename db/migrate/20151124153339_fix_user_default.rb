class FixUserDefault < ActiveRecord::Migration[4.2]
  def change
    change_column :users, "staff_restrict", :integer, default: 5, null: false
  end
end
