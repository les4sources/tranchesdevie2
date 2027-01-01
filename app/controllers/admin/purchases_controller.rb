# frozen_string_literal: true

module Admin
  # Achats de matières premières. Enregistrer un achat pose les prix au kilo
  # (ou à la pièce) des matières achetées, datés du jour de l'achat, puis
  # recalcule les coûtants des variantes qui les utilisent (`PurchaseService`).
  class PurchasesController < Admin::BaseController
    BLANK_LINES = 4

    before_action :set_purchase, only: [ :show, :edit, :update, :destroy ]

    def index
      @purchases = Purchase.ordered.includes(:supplier, purchase_items: :purchasable)
      @flours = Flour.not_deleted.with_own_price.ordered
      @ingredients = Ingredient.not_deleted.ordered
      @year = Date.current.year
      @expense_totals = Purchase.expense_totals_between(Date.new(@year, 1, 1)..Date.new(@year, 12, 31))
      @last_purchase_on = PurchaseItem.materials.joins(:purchase)
                                      .group(:purchasable_type, :purchasable_id)
                                      .maximum("purchases.purchased_on")
    end

    def show
      @cost_prices = @purchase.variant_cost_prices.includes(product_variant: :product).order(:id)
    end

    def new
      @purchase = Purchase.new(purchased_on: Date.current, supplier_id: params[:supplier_id])
      build_blank_lines
    end

    def create
      @purchase = Purchase.new
      save_and_respond(:new)
    end

    def edit
      build_blank_lines
    end

    def update
      save_and_respond(:edit)
    end

    def destroy
      PurchaseService.destroy(@purchase)
      redirect_to admin_purchases_path, notice: "Achat supprimé : ses prix ont été retirés et les coûtants recalculés."
    end

    # Recalcule les coûtants au prix du jour, par exemple après une
    # modification de recette (quantité de pâte, ratios, ingrédients).
    def recalculate
      outcome = CostPriceRefresher.call(variants: ProductVariant.all, dates: [ Date.current ])
      redirect_to admin_purchases_path, notice: refresh_notice(outcome, prefix: "Recalcul fait")
    end

    private

    def set_purchase
      @purchase = Purchase.includes(purchase_items: :purchasable).find(params[:id])
    end

    def save_and_respond(template)
      result = PurchaseService.save(@purchase, purchase_params)

      if result.success?
        redirect_to admin_purchase_path(@purchase), notice: refresh_notice(result.refresh, prefix: "Achat enregistré")
      else
        build_blank_lines
        render template, status: :unprocessable_entity
      end
    end

    def refresh_notice(outcome, prefix:)
      parts = [ prefix ]
      parts << (outcome.updated.zero? ? "aucun coûtant ne change" : "#{outcome.updated} coûtant#{'s' if outcome.updated > 1} mis à jour")
      if outcome.incomplete.any?
        parts << "#{outcome.incomplete.size} variante#{'s' if outcome.incomplete.size > 1} sans calcul (prix manquant)"
      end
      parts.join(" — ") + "."
    end

    def build_blank_lines
      missing = BLANK_LINES - @purchase.purchase_items.count(&:new_record?)
      missing = 1 if missing < 1 && @purchase.purchase_items.empty?
      missing.times { @purchase.purchase_items.build }
    end

    def purchase_params
      params.require(:purchase).permit(
        :supplier_id, :purchased_on, :reference, :claudy_invoice_id, :notes,
        purchase_items_attributes: [ :id, :purchasable_key, :description, :quantity, :amount_euros, :_destroy ]
      )
    end
  end
end
