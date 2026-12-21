require 'rails_helper'

# Session-based cart (no DB cart model). Covers ISC-5/6/7/8.
RSpec.describe 'Cart', type: :request do
  let!(:product) { create(:product, category: :breads, channel: 'store') }
  let!(:variant) { create(:product_variant, product: product, channel: 'store') }

  describe 'POST /cart/add (ISC-5)' do
    it 'adds a variant to the session cart' do
      post cart_add_path, params: { product_variant_id: variant.id, qty: 2 }
      expect(session[:cart].size).to eq(1)
      item = session[:cart].first
      expect(item['product_variant_id']).to eq(variant.id.to_s)
      expect(item['qty']).to eq(2)
    end

    it 'increments the quantity when the variant is already in the cart' do
      post cart_add_path, params: { product_variant_id: variant.id, qty: 1 }
      post cart_add_path, params: { product_variant_id: variant.id, qty: 2 }
      expect(session[:cart].size).to eq(1)
      expect(session[:cart].first['qty']).to eq(3)
    end

    it 'refuses an inactive variant' do
      inactive = create(:product_variant, :inactive, product: product)
      post cart_add_path, params: { product_variant_id: inactive.id }
      expect(session[:cart]).to be_blank
    end

    # ISC-86: garde-fou par jour de cuisson.
    it 'refuses a friday-only variant for a tuesday bake day' do
      friday_variant = create(:product_variant, :friday_only, product: product)
      tuesday = create(:bake_day, :tuesday, cut_off_at: 2.days.from_now)
      post cart_add_path, params: { product_variant_id: friday_variant.id, bake_day_id: tuesday.id }
      expect(session[:cart]).to be_blank
    end

    it 'accepts a friday-only variant for a friday bake day' do
      friday_variant = create(:product_variant, :friday_only, product: product)
      friday = create(:bake_day, :friday, cut_off_at: 2.days.from_now)
      post cart_add_path, params: { product_variant_id: friday_variant.id, bake_day_id: friday.id }
      expect(session[:cart].size).to eq(1)
    end
  end

  describe 'PATCH /cart/update (ISC-6)' do
    it 'changes the quantity of an existing line' do
      post cart_add_path, params: { product_variant_id: variant.id, qty: 1 }
      patch cart_update_path, params: { id: variant.id.to_s, qty: 5 }
      expect(session[:cart].first['qty']).to eq(5)
    end
  end

  describe 'PATCH /cart/update_bake_day (ISC-7)' do
    let!(:bake_day) { create(:bake_day, :can_order) }

    it 'selects an orderable, non-full bake day' do
      patch cart_update_bake_day_path, params: { bake_day_id: bake_day.id }, as: :json
      expect(session[:bake_day_id]).to eq(bake_day.id)
    end
  end

  describe 'DELETE /cart/remove/:id (ISC-8)' do
    it 'removes the line from the cart' do
      post cart_add_path, params: { product_variant_id: variant.id, qty: 1 }
      delete cart_remove_path(variant.id.to_s)
      expect(session[:cart]).to be_empty
    end
  end

  # Fêtes de fin d'année : pas de fournée les vendredis 25/12 et 1/1. Le panier
  # proposait mardi 22 puis vendredi 8 janvier (un par jour de semaine), en
  # sautant mardi 29. Il doit proposer les fournées les plus proches, dans l'ordre.
  describe 'GET /cart — jours de cuisson proposés' do
    include ActiveSupport::Testing::TimeHelpers

    around { |ex| travel_to(Time.zone.local(2026, 12, 20, 10, 0)) { ex.run } }

    it 'propose les deux fournées les plus proches, chronologiquement' do
      [ Date.new(2026, 12, 22), Date.new(2026, 12, 29), Date.new(2027, 1, 8) ].each do |date|
        create(:bake_day, baked_on: date, cut_off_at: BakeDay.calculate_cut_off_for(date))
      end
      post cart_add_path, params: { product_variant_id: variant.id, qty: 1 }

      get cart_path

      dates = response.body.scan(/name="bake_day_id" value="(\d+)"/).flatten.map { |id| BakeDay.find(id).baked_on }
      expect(dates).to eq([ Date.new(2026, 12, 22), Date.new(2026, 12, 29) ])
    end
  end
end
