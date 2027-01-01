# frozen_string_literal: true

# Une farine peut suivre le prix d'une autre : « Froment (pâtons) » est la même
# farine que le froment des pains, avec d'autres ratios de recette. On relie les
# deux et on recalcule les coûtants des pâtons. Sans effet si l'une manque.
class AddPriceFlourToFlours < ActiveRecord::Migration[8.1]
  def up
    add_reference :flours, :price_flour, foreign_key: { to_table: :flours }
    Flour.reset_column_information

    patons = Flour.not_deleted.find_by(name: "Froment (pâtons)")
    froment = Flour.not_deleted.find_by(name: "Froment")
    return if patons.nil? || froment.nil?

    FlourPriceLinkService.call(patons, price_flour_id: froment.id)
  end

  def down
    remove_reference :flours, :price_flour, foreign_key: { to_table: :flours }
  end
end
