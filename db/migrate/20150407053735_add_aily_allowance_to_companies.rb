class AddAilyAllowanceToCompanies < ActiveRecord::Migration[4.2]
  def change
    add_column :companies, :aily_allowance, :boolean, default: false, null: false
  end
end
