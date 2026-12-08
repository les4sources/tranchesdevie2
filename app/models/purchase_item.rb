# frozen_string_literal: true

# Ligne d'achat : une matière (farine ou ingrédient), la quantité achetée et le
# montant payé. La quantité s'exprime en kilos pour une matière au poids, en
# pièces pour une matière à la pièce ; le prix unitaire en découle.
class PurchaseItem < ApplicationRecord
  PURCHASABLE_TYPES = %w[Flour Ingredient].freeze

  belongs_to :purchase, inverse_of: :purchase_items
  belongs_to :purchasable, polymorphic: true

  # Le palier de prix que cette ligne a posé (un seul, selon la matière).
  has_one :flour_price, dependent: :destroy
  has_one :ingredient_price, dependent: :destroy

  validates :purchasable_type, inclusion: { in: PURCHASABLE_TYPES }
  validates :quantity, presence: true, numericality: { greater_than: 0 }
  validates :amount_cents, presence: true, numericality: { greater_than_or_equal_to: 0, only_integer: true }

  # Valeur unique du menu déroulant du formulaire : « Flour:3 », « Ingredient:7 ».
  def purchasable_key
    purchasable_type.present? && purchasable_id.present? ? "#{purchasable_type}:#{purchasable_id}" : nil
  end

  def purchasable_key=(value)
    type, id = value.to_s.split(":", 2)
    if PURCHASABLE_TYPES.include?(type) && id.present?
      self.purchasable_type = type
      self.purchasable_id = id
    else
      self.purchasable = nil
    end
  end

  def by_piece? = purchasable.is_a?(Ingredient) && purchasable.piece?

  # « kg » ou « pièce(s) » : l'unité dans laquelle la quantité est saisie.
  def unit_label = by_piece? ? "pièce(s)" : "kg"

  def amount_euros
    return nil if amount_cents.nil?

    (amount_cents / 100.0).round(2)
  end

  def amount_euros=(value)
    self.amount_cents = value.to_s.strip.blank? ? nil : (value.to_s.tr(",", ".").to_f * 100).round
  end

  def quantity=(value)
    super(value.is_a?(String) ? value.tr(",", ".").strip.presence : value)
  end

  # Prix au kilo (ou à la pièce) en cents, arrondi au cent.
  def unit_price_cents
    return nil if quantity.blank? || quantity.to_d.zero? || amount_cents.nil?

    (amount_cents / quantity.to_d).round.to_i
  end

  def unit_price_euros
    cents = unit_price_cents
    cents.nil? ? nil : (cents / 100.0).round(2)
  end
end
