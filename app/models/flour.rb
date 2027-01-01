# frozen_string_literal: true

class Flour < ApplicationRecord
  include HistorisedKiloPrice

  has_soft_deletion

  # Prix au kilo historisés par date d'effet (#209). L'ancienne colonne
  # `price_per_kg_cents` est conservée telle quelle (ses valeurs ont été
  # reprises comme premier palier par la migration), mais ce n'est plus elle
  # qui fait foi : `price_per_kg_cents_on(date)` interroge l'historique.
  has_kilo_price_history :flour_prices

  # Farine dont celle-ci suit le prix : même matière achetée, autre recette
  # (« Froment (pâtons) » suit « Froment »). Elle n'a alors pas de prix propre.
  belongs_to :price_flour, class_name: "Flour", optional: true
  has_many :price_followers, class_name: "Flour", foreign_key: :price_flour_id,
                             inverse_of: :price_flour, dependent: :restrict_with_error

  has_many :product_flours, dependent: :restrict_with_error
  has_many :purchase_items, as: :purchasable, dependent: :restrict_with_error

  # Levain associé à la farine (deux levains à la boulangerie : froment, seigle).
  enum :levain_type, { froment: "froment", seigle: "seigle" }

  validates :name, presence: true, uniqueness: { conditions: -> { where(deleted_at: nil) } }
  validates :levain_type, presence: true
  validates :flour_ratio, :water_ratio, :salt_ratio, :levain_ratio,
            presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :price_per_kg_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true

  validate :price_flour_is_a_source

  scope :ordered, -> { order(position: :asc, name: :asc) }
  scope :not_deleted, -> { where(deleted_at: nil) }
  # Farines qui portent leur propre prix : celles qu'on achète.
  scope :with_own_price, -> { where(price_flour_id: nil) }

  # Tous les lecteurs de prix passent par ici : une farine liée lit les paliers
  # de sa source.
  def kilo_prices = price_flour ? price_flour.flour_prices : flour_prices

  # Les quatre ratios sont des fractions de la PÂTE (décision boulangers du
  # 25/08/2026) : leur somme vaut donc 1,0 pour une recette qui boucle
  # exactement. Au-dessus, l'écart est la marge de pétrissage (perte au
  # façonnage) ; en-dessous, la fournée manquera de matière. On affiche la
  # somme dans l'admin plutôt que de l'imposer — c'est un choix de boulanger.
  def price_unit_label = "kg"

  # Farine qui nourrit le levain d'un type (froment ou seigle). Le levain d'une
  # pâte de petit épeautre, par exemple, est un levain de seigle : il est fait
  # de farine de seigle.
  def self.levain_flour_for(levain_type)
    not_deleted.where(feeds_levain: true, levain_type: levain_type).order(:position, :id).first
  end

  def panification_ratios_sum
    [ flour_ratio, water_ratio, salt_ratio, levain_ratio ].compact.sum
  end

  # Écart à 100 % de la pâte, en points de pourcentage (+5.5 = 5,5 % de marge).
  def panification_margin_percent
    ((panification_ratios_sum - 1) * 100).round(1)
  end

  # Prix affiché « aujourd'hui » : il vient désormais de l'historique, avec
  # repli sur l'ancienne colonne tant qu'aucun palier n'existe.
  def price_per_kg_euros
    from_history = price_per_kg_euros_on
    return from_history unless from_history.nil?
    return nil if price_per_kg_cents.nil?

    (price_per_kg_cents / 100.0).round(2)
  end

  def price_per_kg_euros=(value)
    self.price_per_kg_cents = value.to_s.strip.blank? ? nil : (value.to_s.tr(",", ".").to_f * 100).round
  end

  private

  # Un seul niveau de lien : la source porte toujours son propre prix.
  def price_flour_is_a_source
    return if price_flour.nil?

    if price_flour == self || price_flour.price_flour_id.present?
      errors.add(:base, "La farine dont on suit le prix doit avoir son propre prix")
    elsif price_followers.exists?
      errors.add(:base, "D'autres farines suivent déjà le prix de celle-ci")
    elsif purchase_items.exists?
      errors.add(:base, "Cette farine a déjà des achats à son nom : elle garde son propre prix")
    end
  end
end
