class Ingredient < ApplicationRecord
  include HistorisedKiloPrice

  has_soft_deletion

  # Prix au kilo historisés par date d'effet (#209).
  has_kilo_price_history :ingredient_prices

  enum :unit_type, { weight: 0, piece: 1 }

  has_many :variant_ingredients, dependent: :restrict_with_error
  has_many :product_variants, through: :variant_ingredients
  has_many :purchase_items, as: :purchasable, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: { conditions: -> { where(deleted_at: nil) } }
  validates :unit_type, presence: true

  scope :ordered, -> { order(position: :asc, name: :asc) }
  scope :not_deleted, -> { where(deleted_at: nil) }

  # Le sel dosé par les ratios des farines (`Flour#salt_ratio`). Un seul
  # ingrédient le porte ; c'est son prix qui valorise le sel des pâtes.
  def self.panification_salt
    not_deleted.where(panification_salt: true).order(:id).first
  end

  def unit_label
    weight? ? "g" : "pièce(s)"
  end

  # Unité de prix : au kilo pour une matière au poids, à la pièce sinon.
  def price_unit_label
    weight? ? "kg" : "pièce"
  end
end
