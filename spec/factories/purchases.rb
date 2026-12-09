FactoryBot.define do
  factory :purchase do
    supplier
    purchased_on { Date.new(2026, 12, 1) }
  end
end
