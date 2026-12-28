FactoryBot.define do
  factory :daily_allowance do
    company
    name { "MyString" }
    one_day_allowance { 1500 }
    accommodation_day_allowance { 1500 }
    return_day_allowance { 1500 }
  end
end
