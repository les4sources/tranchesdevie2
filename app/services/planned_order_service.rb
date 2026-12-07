class PlannedOrderService
  class << self
    def upsert(customer:, bake_day:, items:, pickup_location: nil)
      return { error: "Cut-off dépassé" } if bake_day.cut_off_passed?
      return { error: "Aucun produit sélectionné" } if items.blank?

      if pickup_location && !bake_day.pickup_location_ids.include?(pickup_location.id)
        return { error: "Le point de retrait choisi n'est pas disponible pour cette fournée" }
      end

      # Garde serveur : `update_day` accepte n'importe quel product_variant_id.
      variant_ids = items.map { |item| item[:product_variant_id] }
      if ProductVariant.joins(:product).where(id: variant_ids).where.not(products: { pizza_party_role: :none }).exists?
        return { error: "Les pizza parties se réservent depuis la page Événements, pas dans le calendrier" }
      end

      order = customer.orders.find_or_initialize_by(
        bake_day: bake_day,
        status: :planned,
        source: :calendar
      )

      # Le lieu n'est écrasé que s'il est explicitement fourni : une mise à jour
      # qui ne touche que les articles conserve le lieu déjà choisi (#148).
      order.pickup_location = pickup_location if pickup_location

      Order.transaction do
        order.order_items.destroy_all if order.persisted?

        items.each do |item|
          variant = ProductVariant.find(item[:product_variant_id])
          order.order_items.build(
            product_variant_id: variant.id,
            qty: item[:qty],
            unit_price_cents: variant.price_cents
          )
        end

        # Montant dû = prix catalogue − remise de groupe du client, comme au
        # checkout (OrderCreationService) et dans l'admin. Sans la remise, une
        # commande planifiée d'un client remisé (ex. point de dépôt à 15 %)
        # était débitée ou facturée au prix plein.
        gross_cents = order.order_items.sum { |i| i.qty * i.unit_price_cents }
        lines = order.order_items.map { |i| { variant: i.product_variant, qty: i.qty } }
        order.total_cents = gross_cents - GroupDiscountService.new(customer).total_discount_cents(lines)
        order.save!
      end

      { order: order }
    rescue ActiveRecord::RecordInvalid => e
      { error: e.message }
    end

    def cancel(order:)
      return { error: "Cut-off dépassé" } if order.bake_day.cut_off_passed?
      return { error: "Pas une commande planifiée" } unless order.planned?

      order.destroy!
      { success: true }
    rescue ActiveRecord::RecordNotDestroyed => e
      { error: e.message }
    end
  end
end
