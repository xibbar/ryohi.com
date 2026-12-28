class AddPrefectureToUsers < ActiveRecord::Migration[4.2]
  def change
    add_column :users, :prefecture, :string
  end
end
