# frozen_string_literal: true

# Un achat de matières premières : un fournisseur, une date, des lignes.
#
# La date d'achat est la date d'effet des prix qu'il pose. L'enregistrement,
# la correction et la suppression passent par `PurchaseService`, qui tient à
# jour les paliers de prix et les coûtants des variantes.
class Purchase < ApplicationRecord
  belongs_to :supplier
  has_many :purchase_items, dependent: :destroy, inverse_of: :purchase
  has_many :variant_cost_prices, dependent: :nullify

  accepts_nested_attributes_for :purchase_items, allow_destroy: true, reject_if: :blank_item?

  validates :purchased_on, presence: true
  validate :at_least_one_item

  scope :ordered, -> { order(purchased_on: :desc, id: :desc) }

  def total_cents
    purchase_items.reject(&:marked_for_destruction?).sum { |item| item.amount_cents.to_i }
  end

  def total_euros = (total_cents / 100.0).round(2)

  # Frais sans matière d'une période, par catégorie (cents).
  def self.expense_totals_between(range)
    PurchaseItem.expenses.joins(:purchase).where(purchases: { purchased_on: range })
                .group(:expense_category).sum(:amount_cents)
  end

  private

  def blank_item?(attributes)
    return false if attributes["id"].present? || attributes["_destroy"].present?

    %w[purchasable_key quantity amount_euros description].all? { |key| attributes[key].to_s.strip.blank? }
  end

  def at_least_one_item
    return if purchase_items.reject(&:marked_for_destruction?).any?

    errors.add(:base, "Ajoutez au moins une ligne (matière, quantité, montant)")
  end
end
