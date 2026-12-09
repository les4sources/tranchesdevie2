# frozen_string_literal: true

# Coût des matières premières d'UNE pièce d'une variante, à une date, à partir de sa
# recette et des prix au kilo en vigueur ce jour-là.
#
# La recette, c'est ce que l'app connaît déjà pour la production :
# - la pâte par pièce (`ProductVariant#flour_quantity`, en grammes), ventilée
#   entre farines selon les pourcentages du produit (`ProductFlour`) ;
# - pour chaque farine, les fractions de la pâte qui sont de la farine, du sel
#   et du levain (`Flour#flour_ratio`, `salt_ratio`, `levain_ratio`) ;
# - les ingrédients de la variante (`VariantIngredient`), en grammes ou en
#   pièces.
#
# Le levain est fait pour moitié de farine, pour moitié d'eau (confirmé par les
# boulangers le 08/12/2026). Cette moitié est valorisée au prix de la farine qui
# nourrit le levain du type de la farine de la pâte (`Flour#levain_type`) :
# farine de froment pour le levain de froment, de seigle pour le levain de
# seigle — qui sert aussi au petit épeautre. Faute de farine désignée, on
# retombe sur la farine de la pâte. Le rafraîchi (deux cuillères) est négligé.
# L'eau ne coûte rien.
#
# Un élément sans prix à la date n'est jamais compté pour zéro : le résultat
# est alors incomplet (`complete? == false`) et dit ce qui manque.
class VariantCostCalculator
  LEVAIN_FLOUR_SHARE = 0.5

  Line = Struct.new(:label, :quantity, :unit, :unit_price_cents, :cost_cents, keyword_init: true) do
    def priced? = !unit_price_cents.nil?
  end

  Result = Struct.new(:variant, :date, :lines, keyword_init: true) do
    def missing = lines.reject(&:priced?)
    def complete? = lines.any? && missing.empty?
    def material_cost_cents = lines.filter_map(&:cost_cents).sum.round
    def total_cost_cents = complete? ? material_cost_cents : nil
  end

  def self.call(variant, on: Date.current)
    new(variant, on: on).call
  end

  def initialize(variant, on: Date.current)
    @variant = variant
    @date = on
  end

  def call
    Result.new(
      variant: @variant,
      date: @date,
      lines: dough_lines + ingredient_lines
    )
  end

  private

  def dough_lines
    dough = @variant.flour_quantity.to_f
    return [] unless dough.positive?

    flours = @variant.product.product_flours.includes(:flour).map { |pf| [ pf.flour, dough * pf.percentage / 100.0 ] }
    flour_lines = flours.map do |flour, pate|
      kilo_line(flour.name, pate * flour.flour_ratio.to_f, flour.price_per_kg_cents_on(@date))
    end
    levain_lines = flours.map do |flour, pate|
      grams = pate * flour.levain_ratio.to_f * LEVAIN_FLOUR_SHARE
      levain_flour = Flour.levain_flour_for(flour.levain_type) || flour
      kilo_line("Levain de #{flour.levain_type} (farine #{levain_flour.name})", grams, levain_flour.price_per_kg_cents_on(@date))
    end.reject { |line| line.quantity.zero? }

    salt_grams = flours.sum { |flour, pate| pate * flour.salt_ratio.to_f }
    salt_lines =
      if salt_grams.positive?
        salt = Ingredient.panification_salt
        [ kilo_line(salt&.name || "Sel (aucun ingrédient « sel de panification »)", salt_grams, salt&.price_per_kg_cents_on(@date)) ]
      else
        []
      end

    flour_lines + levain_lines + salt_lines
  end

  def ingredient_lines
    @variant.variant_ingredients.includes(:ingredient).map do |vi|
      ingredient = vi.ingredient
      price = ingredient.price_per_kg_cents_on(@date)
      if ingredient.piece?
        qty = vi.quantity.to_f
        Line.new(label: ingredient.name, quantity: qty, unit: "pièce(s)", unit_price_cents: price,
                 cost_cents: price && qty * price)
      else
        kilo_line(ingredient.name, vi.quantity.to_f, price)
      end
    end
  end

  def kilo_line(label, grams, price_per_kg_cents)
    Line.new(
      label: label,
      quantity: grams.round(1),
      unit: "g",
      unit_price_cents: price_per_kg_cents,
      cost_cents: price_per_kg_cents && grams / 1000.0 * price_per_kg_cents
    )
  end
end
