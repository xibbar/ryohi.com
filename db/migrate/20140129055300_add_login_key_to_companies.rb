class AddLoginKeyToCompanies < ActiveRecord::Migration[4.2]
  def change
    add_column :companies, :login_key, :string
  end
end
