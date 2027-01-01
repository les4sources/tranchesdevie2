# frozen_string_literal: true

# Met à jour une farine et, si elle se met à suivre le prix d'une autre (ou
# cesse de le faire), recalcule les coûtants des variantes qui l'utilisent à
# toutes les dates où une matière a changé de prix.
class FlourPriceLinkService
  def self.call(flour, attributes)
    ActiveRecord::Base.transaction do
      next false unless flour.update(attributes)

      refresh(flour) if flour.saved_change_to_price_flour_id?
      true
    end
  end

  def self.refresh(flour)
    dates = (FlourPrice.distinct.pluck(:active_from) + IngredientPrice.distinct.pluck(:active_from)).uniq
    return if dates.empty?

    CostPriceRefresher.call(variants: CostPriceRefresher.variants_using([ flour ]), dates: dates)
  end
  private_class_method :refresh
end
