# frozen_string_literal: true

# Recalcule et historise les coûtants des variantes à une date.
#
# Pour chaque variante en coûtant automatique, on calcule le coût de sa recette
# au prix du jour (`VariantCostCalculator`) et on pose un palier « calculé »
# daté de ce jour — seulement si le montant change : un achat au même prix ne
# crée pas de bruit dans l'historique. Les paliers calculés POSTÉRIEURS sont
# recalculés eux aussi, pour qu'un achat saisi en retard se propage.
#
# Une recette incomplète (une matière sans prix) ne produit pas de palier : le
# coûtant existant reste en place plutôt qu'un chiffre faux.
class CostPriceRefresher
  Outcome = Struct.new(:updated, :incomplete, keyword_init: true)

  # Variantes concernées par un changement de prix de ces matières.
  def self.variants_using(subjects)
    flours = subjects.grep(Flour)
    flours |= Flour.where(price_flour_id: flours.map(&:id)).to_a if flours.any?
    ingredients = subjects.grep(Ingredient)
    scope = ProductVariant.none

    if flours.any?
      levain_types = flours.select(&:feeds_levain?).map(&:levain_type)
      flour_ids = flours.map(&:id) + Flour.where(levain_type: levain_types).pluck(:id)
      product_ids = ProductFlour.where(flour_id: flour_ids).select(:product_id)
      scope = scope.or(ProductVariant.where(product_id: product_ids).where("flour_quantity > 0"))
    end

    if ingredients.any?
      scope = scope.or(ProductVariant.where(id: VariantIngredient.where(ingredient_id: ingredients.map(&:id)).select(:product_variant_id)))
      if ingredients.any?(&:panification_salt?)
        scope = scope.or(ProductVariant.where(product_id: ProductFlour.select(:product_id)).where("flour_quantity > 0"))
      end
    end

    scope
  end

  def self.call(variants:, dates:, purchase: nil)
    new(variants: variants, dates: dates, purchase: purchase).call
  end

  def initialize(variants:, dates:, purchase: nil)
    @variants = variants
    @dates = Array(dates).compact.uniq.sort
    @purchase = purchase
  end

  def call
    updated = 0
    incomplete = []

    eligible_variants.each do |variant|
      dates_for(variant).each do |date|
        result = VariantCostCalculator.call(variant, on: date)
        unless result.complete?
          incomplete << variant unless incomplete.include?(variant)
          next
        end

        updated += 1 if upsert(variant, date, result)
      end
    end

    Outcome.new(updated: updated, incomplete: incomplete)
  end

  private

  def eligible_variants
    ProductVariant
      .where(id: @variants.select(:id))
      .where(automatic_cost_price: true)
      .joins(:product).merge(Product.where(deleted_at: nil))
      .includes(:product)
  end

  def dates_for(variant)
    later = variant.variant_cost_prices.where(source: "computed").where(active_from: @dates.first..).pluck(:active_from)
    (@dates + later).uniq.sort
  end

  def upsert(variant, date, result)
    attrs = {
      amount_cents: result.total_cost_cents,
      material_cost_cents: result.material_cost_cents
    }
    existing = variant.variant_cost_prices.find_by(source: "computed", active_from: date)

    if existing
      existing.purchase ||= @purchase if @dates.include?(date)
      existing.assign_attributes(attrs)
      return false unless existing.changed?

      existing.save!
      true
    else
      # Pas de nouveau palier si le coûtant en vigueur est déjà ce montant.
      return false if variant.cost_price_cents(on: date) == result.total_cost_cents

      variant.variant_cost_prices.create!(attrs.merge(source: "computed", active_from: date, purchase: @purchase))
      true
    end
  end
end
