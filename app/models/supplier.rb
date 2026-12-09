# frozen_string_literal: true

# Fournisseur de matières premières (moulin, grossiste bio, ferme…).
class Supplier < ApplicationRecord
  has_soft_deletion

  has_many :purchases, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: { conditions: -> { where(deleted_at: nil) } }

  scope :not_deleted, -> { where(deleted_at: nil) }
  scope :ordered, -> { order(Arel.sql("LOWER(name)")) }
end
