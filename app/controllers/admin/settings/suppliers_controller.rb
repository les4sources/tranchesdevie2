# frozen_string_literal: true

module Admin
  module Settings
    # Fournisseurs de matières premières, choisis à l'encodage d'un achat.
    class SuppliersController < Admin::BaseController
      before_action :set_supplier, only: [ :edit, :update, :destroy ]

      def index
        @suppliers = Supplier.not_deleted.ordered
        @purchase_counts = Purchase.group(:supplier_id).count
      end

      def new
        @supplier = Supplier.new
      end

      def create
        @supplier = Supplier.new(supplier_params)

        if @supplier.save
          redirect_to params[:return_to_purchase].present? ? new_admin_purchase_path : admin_settings_suppliers_path,
                      notice: "Fournisseur ajouté"
        else
          render :new, status: :unprocessable_entity
        end
      end

      def edit; end

      def update
        if @supplier.update(supplier_params)
          redirect_to admin_settings_suppliers_path, notice: "Fournisseur mis à jour"
        else
          render :edit, status: :unprocessable_entity
        end
      end

      # Suppression douce : les achats passés gardent leur fournisseur.
      def destroy
        @supplier.soft_delete!
        redirect_to admin_settings_suppliers_path, notice: "Fournisseur retiré de la liste"
      end

      private

      def set_supplier
        @supplier = Supplier.not_deleted.find(params[:id])
      end

      def supplier_params
        params.require(:supplier).permit(:name, :contact, :notes)
      end
    end
  end
end
