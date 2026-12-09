require "rails_helper"

RSpec.describe PurchaseService do
  let(:supplier) { create(:supplier, name: "Moulin") }
  # Ratios simples pour des comptes ronds : 50 % farine, 2 % sel, 20 % levain.
  let!(:froment) { create(:flour, name: "Froment", flour_ratio: 0.5, salt_ratio: 0.02, levain_ratio: 0.2) }
  let!(:sel) { create(:ingredient, name: "Sel", panification_salt: true) }
  let!(:noix) { create(:ingredient, name: "Noix") }
  let(:product) { create(:product, name: "Pain aux noix") }
  let!(:variant) { create(:product_variant, product: product, name: "1 kg", flour_quantity: 1000) }

  before do
    create(:product_flour, product: product, flour: froment, percentage: 100)
    VariantIngredient.create!(product_variant: variant, ingredient: noix, quantity: 100)
    create(:ingredient_price, ingredient: sel, amount_cents: 100, active_from: Date.new(2026, 1, 1))
    create(:ingredient_price, ingredient: noix, amount_cents: 2_000, active_from: Date.new(2026, 1, 1))
  end

  def item(subject, quantity, euros)
    { purchasable_key: "#{subject.class.name}:#{subject.id}", quantity: quantity, amount_euros: euros }
  end

  it "pose un prix au kilo daté de l'achat et recalcule le coûtant" do
    purchase = Purchase.new(supplier: supplier)
    result = described_class.save(purchase, purchased_on: Date.new(2026, 12, 3),
                                            purchase_items_attributes: { "0" => item(froment, "25", "37,50") })

    expect(result).to be_success
    expect(froment.price_per_kg_cents_on(Date.new(2026, 12, 3))).to eq(150)
    expect(froment.price_per_kg_cents_on(Date.new(2026, 12, 2))).to be_nil

    # 500 g farine + 200 g levain × 50 % = 600 g × 1,50 = 90 c
    # 20 g sel × 1,00 = 2 c ; 100 g noix × 20,00 = 200 c
    cost = variant.variant_cost_prices.sole
    expect(cost).to be_computed
    expect(cost.active_from).to eq(Date.new(2026, 12, 3))
    expect(cost.material_cost_cents).to eq(292)
    expect(cost.amount_cents).to eq(292)
    expect(cost.purchase).to eq(purchase)
  end

  it "garde l'historique : un nouvel achat ajoute un palier sans toucher l'ancien" do
    described_class.save(Purchase.new(supplier: supplier), purchased_on: Date.new(2026, 12, 3),
                                                            purchase_items_attributes: { "0" => item(froment, "25", "37,50") })
    described_class.save(Purchase.new(supplier: supplier), purchased_on: Date.new(2026, 12, 20),
                                                            purchase_items_attributes: { "0" => item(froment, "25", "50") })

    expect(variant.cost_price_cents(on: Date.new(2026, 12, 10))).to eq(292)
    expect(variant.cost_price_cents(on: Date.new(2026, 12, 21))).to eq(322) # 600 g × 2,00 + 2 + 200
    expect(variant.variant_cost_prices.count).to eq(2)
  end

  it "ne pose pas de coûtant quand une matière n'a pas de prix" do
    IngredientPrice.where(ingredient: noix).delete_all
    result = described_class.save(Purchase.new(supplier: supplier), purchased_on: Date.new(2026, 12, 3),
                                                                     purchase_items_attributes: { "0" => item(froment, "25", "37,50") })

    expect(result.refresh.incomplete).to include(variant)
    expect(variant.variant_cost_prices).to be_empty
  end

  it "laisse tranquilles les variantes en coûtant manuel" do
    variant.update!(automatic_cost_price: false)
    described_class.save(Purchase.new(supplier: supplier), purchased_on: Date.new(2026, 12, 3),
                                                            purchase_items_attributes: { "0" => item(froment, "25", "37,50") })

    expect(variant.variant_cost_prices).to be_empty
    expect(froment.flour_prices.count).to eq(1)
  end

  it "défait ses prix et ses coûtants quand on supprime l'achat" do
    purchase = Purchase.new(supplier: supplier)
    described_class.save(purchase, purchased_on: Date.new(2026, 12, 3),
                                   purchase_items_attributes: { "0" => item(froment, "25", "37,50") })

    described_class.destroy(purchase)

    expect(froment.flour_prices).to be_empty
    expect(variant.variant_cost_prices).to be_empty
  end

  it "suit une correction de date et de prix" do
    purchase = Purchase.new(supplier: supplier)
    described_class.save(purchase, purchased_on: Date.new(2026, 12, 3),
                                   purchase_items_attributes: { "0" => item(froment, "25", "37,50") })
    line = purchase.purchase_items.first

    described_class.save(purchase, purchased_on: Date.new(2026, 12, 5),
                                   purchase_items_attributes: { "0" => { id: line.id, purchasable_key: "Flour:#{froment.id}", quantity: "25", amount_euros: "50" } })

    expect(froment.flour_prices.sole.active_from).to eq(Date.new(2026, 12, 5))
    expect(variant.variant_cost_prices.pluck(:active_from, :amount_cents)).to eq([ [ Date.new(2026, 12, 5), 322 ] ])
  end

  it "refuse un achat sans ligne" do
    result = described_class.save(Purchase.new(supplier: supplier), purchased_on: Date.new(2026, 12, 3))

    expect(result).not_to be_success
    expect(Purchase.count).to eq(0)
  end

  it "enregistre un frais sans matière (livraison) sans toucher aux prix ni aux coûtants" do
    purchase = Purchase.new(supplier: supplier)
    result = described_class.save(purchase, purchased_on: Date.new(2026, 12, 3), purchase_items_attributes: {
      "0" => item(froment, "25", "37,50"),
      "1" => { purchasable_key: "Expense:livraison", description: "Livraison Grange", quantity: "", amount_euros: "13,07" }
    })

    expect(result).to be_success
    delivery = purchase.purchase_items.find_by(expense_category: "livraison")
    expect(delivery).to be_expense
    expect(delivery.label).to eq("Livraison — Livraison Grange")
    expect(purchase.total_cents).to eq(3_750 + 1_307)
    expect(froment.flour_prices.sole.amount_cents).to eq(150)
    expect(Purchase.expense_totals_between(Date.new(2026, 1, 1)..Date.new(2026, 12, 31))).to eq("livraison" => 1_307)
  end

  it "refuse une ligne de frais sans catégorie ni matière" do
    result = described_class.save(Purchase.new(supplier: supplier), purchased_on: Date.new(2026, 12, 3),
                                                                     purchase_items_attributes: { "0" => { purchasable_key: "", description: "Sacs", amount_euros: "20" } })

    expect(result).not_to be_success
  end
end
