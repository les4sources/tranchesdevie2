require "rails_helper"

RSpec.describe FlourPriceLinkService do
  let(:date) { Date.new(2026, 1, 9) }
  let!(:froment) { create(:flour, name: "Froment", flour_ratio: 0.5, salt_ratio: 0, levain_ratio: 0) }
  let!(:patons) { create(:flour, name: "Froment (pâtons)", flour_ratio: 0.6, salt_ratio: 0, levain_ratio: 0) }
  let(:product) { create(:product, name: "Boule de pâte") }
  let!(:variant) { create(:product_variant, product: product, name: "1 boule", flour_quantity: 250) }

  before do
    create(:product_flour, product: product, flour: patons, percentage: 100)
    create(:flour_price, flour: froment, amount_cents: 160, active_from: date)
  end

  it "fait suivre le prix et calcule les coûtants dès le premier palier de la source" do
    expect(described_class.call(patons, price_flour_id: froment.id)).to be(true)

    expect(patons.price_per_kg_cents_on(date)).to eq(160)
    expect(variant.variant_cost_prices.sole).to have_attributes(active_from: date, amount_cents: 24) # 150 g × 1,60
  end

  it "répercute sur la farine liée un achat de la source" do
    described_class.call(patons, price_flour_id: froment.id)
    PurchaseService.save(Purchase.new(supplier: create(:supplier)), purchased_on: date + 30,
      purchase_items_attributes: [ { purchasable_key: "Flour:#{froment.id}", quantity: 25, amount_cents: 5_000 } ])

    expect(variant.cost_price_cents(on: date + 30)).to eq(30)
    expect(variant.cost_price_cents(on: date + 29)).to eq(24)
  end

  it "refuse de se suivre soi-même, une chaîne de liens, et un lien posé sur une source" do
    expect(described_class.call(froment, price_flour_id: froment.id)).to be(false)
    described_class.call(patons, price_flour_id: froment.id)
    other = create(:flour)

    expect(described_class.call(other, price_flour_id: patons.id)).to be(false)
    expect(described_class.call(froment.reload, price_flour_id: other.id)).to be(false)
  end
end
