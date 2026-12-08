require "rails_helper"

RSpec.describe VariantCostCalculator do
  let(:date) { Date.new(2026, 12, 8) }
  let!(:seigle) { create(:flour, :seigle, name: "Seigle", feeds_levain: true, flour_ratio: 0.5, salt_ratio: 0, levain_ratio: 0.2) }
  let!(:petit_epeautre) { create(:flour, :seigle, name: "Petit épeautre", flour_ratio: 0.5, salt_ratio: 0, levain_ratio: 0.2) }
  let(:product) { create(:product) }
  let(:variant) { create(:product_variant, product: product, flour_quantity: 1000) }

  before do
    create(:product_flour, product: product, flour: petit_epeautre, percentage: 100)
    create(:flour_price, flour: seigle, amount_cents: 200, active_from: date)
    create(:flour_price, flour: petit_epeautre, amount_cents: 400, active_from: date)
  end

  it "compte le levain à moitié farine, au prix de la farine qui nourrit le levain de son type" do
    result = described_class.call(variant, on: date)

    levain = result.lines.find { |line| line.label.start_with?("Levain") }
    expect(levain.label).to eq("Levain de seigle (farine Seigle)")
    expect(levain.quantity).to eq(100.0) # 1000 g × 20 % × 50 %
    # 500 g de petit épeautre × 4 € + 100 g de seigle × 2 € = 200 + 20 c
    expect(result.total_cost_cents).to eq(220)
  end

  it "retombe sur la farine de la pâte quand aucune farine ne nourrit ce levain" do
    seigle.update!(feeds_levain: false)

    expect(described_class.call(variant, on: date).total_cost_cents).to eq(240)
  end

  it "recalcule le coûtant d'un pain quand on achète la farine de son levain" do
    expect(CostPriceRefresher.variants_using([ seigle ])).to include(variant)
  end
end
