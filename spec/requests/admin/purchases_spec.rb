require "rails_helper"

RSpec.describe "Admin::Purchases", type: :request do
  before do
    ENV["ADMIN_PASSWORD"] = "test-admin-pw"
    post admin_login_path, params: { password: "test-admin-pw" }
  end

  let!(:supplier) { create(:supplier, name: "Moulin de Grange") }
  let!(:froment) { create(:flour, name: "Froment", flour_ratio: 0.5, salt_ratio: 0.0, levain_ratio: 0.0) }
  let(:product) { create(:product, name: "Pain de froment") }
  let!(:variant) { create(:product_variant, product: product, name: "1 kg", flour_quantity: 1000) }

  before { create(:product_flour, product: product, flour: froment, percentage: 100) }

  it "affiche la liste, le formulaire et les fournisseurs" do
    get admin_purchases_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Prix en vigueur")

    get new_admin_purchase_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Moulin de Grange")

    get admin_settings_suppliers_path
    expect(response).to have_http_status(:ok)
  end

  it "enregistre un achat, pose le prix et met à jour le coûtant" do
    post admin_purchases_path, params: { purchase: {
      supplier_id: supplier.id, purchased_on: "2026-12-03", reference: "FAC/2026/00165", claudy_invoice_id: "71",
      purchase_items_attributes: {
        "0" => { purchasable_key: "Flour:#{froment.id}", quantity: "25", amount_euros: "45" },
        "1" => { purchasable_key: "", quantity: "", amount_euros: "" }
      }
    } }

    purchase = Purchase.last
    expect(response).to redirect_to(admin_purchase_path(purchase))
    expect(purchase.purchase_items.count).to eq(1)
    expect(froment.price_per_kg_cents_on(Date.new(2026, 12, 3))).to eq(180)
    expect(variant.cost_price_cents(on: Date.new(2026, 12, 3))).to eq(90)

    follow_redirect!
    expect(response.body).to include("1 coûtant mis à jour")
    expect(response.body).to include("Pain de froment")

    get cost_history_admin_product_path(product)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Achat Moulin de Grange")
  end

  it "refuse un achat sans ligne" do
    post admin_purchases_path, params: { purchase: { supplier_id: supplier.id, purchased_on: "2026-12-03" } }

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "supprime un achat et ses prix" do
    purchase = Purchase.new(supplier: supplier)
    PurchaseService.save(purchase, purchased_on: Date.new(2026, 12, 3),
                                   purchase_items_attributes: { "0" => { purchasable_key: "Flour:#{froment.id}", quantity: "25", amount_euros: "45" } })

    delete admin_purchase_path(purchase)

    expect(Purchase.count).to eq(0)
    expect(froment.flour_prices).to be_empty
    expect(variant.variant_cost_prices).to be_empty
  end

  it "recalcule les coûtants au prix du jour" do
    create(:flour_price, flour: froment, amount_cents: 200, active_from: Date.current - 10)

    post recalculate_admin_purchases_path

    expect(variant.cost_price_cents).to eq(100)
    expect(variant.variant_cost_prices.sole.active_from).to eq(Date.current)
  end
end
