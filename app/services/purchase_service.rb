# frozen_string_literal: true

# Enregistre, corrige ou supprime un achat, et en tire les conséquences :
# 1. chaque ligne pose (ou met à jour) un palier de prix au kilo — ou à la
#    pièce — sur sa matière, daté du jour de l'achat ;
# 2. les coûtants des variantes qui utilisent ces matières sont recalculés et
#    historisés à cette date (`CostPriceRefresher`).
#
# Tout se fait dans une transaction : un achat refusé ne laisse aucun prix ni
# coûtant à moitié posé.
class PurchaseService
  Result = Struct.new(:success?, :purchase, :refresh, keyword_init: true)

  def self.save(purchase, attributes = {})
    new(purchase).save(attributes)
  end

  def self.destroy(purchase)
    new(purchase).destroy
  end

  def initialize(purchase)
    @purchase = purchase
  end

  def save(attributes)
    previous_date = @purchase.purchased_on_was if @purchase.persisted?
    previous_subjects = @purchase.persisted? ? @purchase.purchase_items.filter_map(&:purchasable) : []
    @purchase.assign_attributes(attributes)

    refresh = nil
    ActiveRecord::Base.transaction do
      raise ActiveRecord::Rollback unless @purchase.save

      @purchase.purchase_items.reload.each { |item| sync_price(item) }
      @purchase.variant_cost_prices.where(source: "computed").destroy_all

      subjects = (previous_subjects + @purchase.purchase_items.filter_map(&:purchasable)).uniq
      refresh = CostPriceRefresher.call(
        variants: CostPriceRefresher.variants_using(subjects),
        dates: [ previous_date, @purchase.purchased_on ],
        purchase: @purchase
      )
    end

    Result.new(success?: refresh.present?, purchase: @purchase, refresh: refresh)
  end

  def destroy
    subjects = @purchase.purchase_items.filter_map(&:purchasable)
    date = @purchase.purchased_on

    ActiveRecord::Base.transaction do
      @purchase.variant_cost_prices.where(source: "computed").destroy_all
      @purchase.destroy!
      CostPriceRefresher.call(variants: CostPriceRefresher.variants_using(subjects), dates: [ date ])
    end
  end

  private

  def sync_price(item)
    owner = item.purchasable
    prices = [ item.flour_price, item.ingredient_price ].compact

    # Un frais sans matière ne pose aucun prix (et perd celui d'avant s'il
    # était une matière).
    return prices.each(&:destroy!) if owner.nil?

    # La matière a changé sur la ligne : l'ancien palier part avec elle.
    stale = prices.reject { |p| p.respond_to?(:flour) ? p.flour == owner : p.ingredient == owner }
    stale.each(&:destroy!)

    price = (prices - stale).first || (owner.is_a?(Flour) ? owner.flour_prices : owner.ingredient_prices).new(purchase_item: item)
    price.update!(amount_cents: item.unit_price_cents, active_from: @purchase.purchased_on)
  end
end
