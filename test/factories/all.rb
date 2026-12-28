FactoryBot.define do
  factory :user do
    sequence(:login){|n|"user#{n}"}
    sequence(:email){|n|"user#{n}@example.com"}
    sequence(:name){|n|"User #{n}"}
    state { "active" }
    prefecture { "福島県" }
    password { "password1234" }
  end
  factory :company do
    sequence(:name){|n|"company#{n}"}
    user
  end
  factory :employee do
    sequence(:name){|n|"Employee #{n}"}
    company
  end
  factory :schedule do
    daily_allowance { association(:daily_allowance, company: employee.company) }
    accommodation_charge { association(:accommodation_charge, company: employee.company) if days > 1 }
    days { 1 }
    destination { '北都銀行仙台支店' }
    business { '資金移動' }
    date { Date.new(2016,1,10) }
    employee
  end
  factory :trip_expense do
    section { '福島ー仙台' }
    way { '新幹線' }
    round { true }
    price { 8500 }
    schedule
  end
  factory :expense_template do
    employee
    section { '福島ー仙台' }
    way { '新幹線' }
    round { true }
    price { 8500 }
    schedule
  end
end
