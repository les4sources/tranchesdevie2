# Lignes d'achat sans matière : livraison, sacs kraft, matériel… Elles comptent
# dans le total de l'achat et dans les frais de la boulangerie, mais ne posent
# aucun prix au kilo et ne touchent pas aux coûtants.
class AddExpenseLinesToPurchaseItems < ActiveRecord::Migration[8.1]
  def change
    change_column_null :purchase_items, :purchasable_type, true
    change_column_null :purchase_items, :purchasable_id, true
    change_column_null :purchase_items, :quantity, true
    add_column :purchase_items, :expense_category, :string
    add_column :purchase_items, :description, :string
  end
end
