FactoryBot.define do
  factory :supplier do
    sequence(:name) { |n| "Fournisseur #{n}" }
  end
end
