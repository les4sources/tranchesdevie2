# Achats de matières premières (farines, sel, noix, figues…) et prix coûtants
# calculés à partir de ces achats.
#
# Un achat (fournisseur + date) porte des lignes (matière, quantité, montant).
# Chaque ligne pose un palier de prix au kilo (ou à la pièce) daté du jour de
# l'achat, puis les coûtants des variantes qui utilisent cette matière sont
# recalculés et historisés à la même date. Rien n'est écrasé : l'historique
# des prix et des coûtants reste lisible.
class CreateSuppliersAndPurchases < ActiveRecord::Migration[8.1]
  def change
    create_table :suppliers do |t|
      t.string :name, null: false
      t.string :contact
      t.text :notes
      t.datetime :deleted_at
      t.timestamps
    end
    add_index :suppliers, :name, unique: true, where: "deleted_at IS NULL"
    add_index :suppliers, :deleted_at

    create_table :purchases do |t|
      t.references :supplier, null: false, foreign_key: true
      t.date :purchased_on, null: false
      t.string :reference
      t.integer :claudy_invoice_id
      t.text :notes
      t.timestamps
    end
    add_index :purchases, :purchased_on

    create_table :purchase_items do |t|
      t.references :purchase, null: false, foreign_key: true
      t.references :purchasable, polymorphic: true, null: false
      t.decimal :quantity, precision: 12, scale: 3, null: false
      t.integer :amount_cents, null: false
      t.timestamps
    end

    # Le palier de prix sait de quel achat il vient (nul = saisi à la main).
    add_reference :ingredient_prices, :purchase_item, foreign_key: true
    add_reference :flour_prices, :purchase_item, foreign_key: true

    # Le sel de panification est dosé par les ratios des farines : on doit
    # savoir quel ingrédient le porte pour valoriser ce dosage.
    add_column :ingredients, :panification_salt, :boolean, default: false, null: false

    # La farine qui nourrit le levain de son type (froment ou seigle) : le
    # levain d'une pâte est valorisé à son prix, pas à celui de la pâte.
    add_column :flours, :feeds_levain, :boolean, default: false, null: false

    # Coûtant automatique (par défaut) ou laissé à la main.
    add_column :product_variants, :automatic_cost_price, :boolean, default: true, null: false

    # Origine d'un palier de coûtant : saisi à la main ou calculé, avec le
    # détail du calcul figé au moment où il a été fait.
    add_column :variant_cost_prices, :source, :string, default: "manual", null: false
    add_reference :variant_cost_prices, :purchase, foreign_key: true
    add_column :variant_cost_prices, :material_cost_cents, :integer
  end
end
