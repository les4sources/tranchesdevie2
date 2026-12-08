Rails.application.routes.draw do
  # Mount Mission Control for job management
  mount MissionControl::Jobs::Engine, at: "/admin/jobs"

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check

  # Public routes
  root "catalog#index"
  get "catalogue", to: "catalog#index", as: :catalog
  get "productions/:id", to: "products#show", as: :product
  get "a-propos", to: "pages#a_propos", as: :a_propos
  # Page de réservation d'une Pizza party privée (#pizza-parties) : c'est le
  # formulaire de DEMANDE, hors panier et hors checkout. L'ancien tunnel panier
  # a été retiré au go-live.
  get "pizza-party-privee", to: "party_requests#new", as: :pizza_party_privee
  # Les e-mails et liens envoyés pendant le chantier pointaient ici : on les
  # garde vivants plutôt que de les laisser tomber en 404.
  get "pizza-party-privee/demande", to: redirect("/pizza-party-privee"), as: :new_party_request
  post "pizza-party-privee/demande", to: "party_requests#create", as: :party_requests
  get "pizza-party-privee/demande/envoyee/:token", to: "party_requests#sent", as: :party_request_sent
  # Suivi d'une demande par son jeton public (pas de compte requis).
  get "demandes/:token", to: "party_requests#show", as: :party_request
  delete "demandes/:token", to: "party_requests#cancel", as: :cancel_party_request
  # Paiement différé d'une réservation validée : la page vit hors session, elle
  # ne connaît que le jeton public de la commande.
  get "reservations/:token/paiement", to: "party_payments#show", as: :party_payment
  post "reservations/:token/paiement", to: "party_payments#create_payment_intent", as: :party_payment_intent
  get "reservations/:token/merci", to: "party_payments#success", as: :party_payment_success
  # Les parties publiques sont devenues des Camembert Parties (#camembert-parties) ;
  # les anciennes adresses restent valables pour les liens déjà partagés.
  get "camembert-parties", to: "public_parties#index", as: :camembert_parties
  get "pizza-parties", to: redirect("/camembert-parties")
  get "pizza-party-publique", to: redirect("/camembert-parties")
  # Ancienne URL de la page party (liens partagés / historique).
  get "evenements", to: redirect("/pizza-party-privee")
  get "conditions-generales", to: "pages#cgv", as: :cgv
  get "vie-privee", to: "pages#vie_privee", as: :vie_privee
  get "drapeaux", to: "flags#index", as: :flags

  get "panier", to: "cart#show", as: :cart
  post "cart/add", to: "cart#add", as: :cart_add
  patch "cart/update", to: "cart#update", as: :cart_update
  patch "cart/update_bake_day", to: "cart#update_bake_day", as: :cart_update_bake_day
  delete "cart/remove/:id", to: "cart#remove", as: :cart_remove
  delete "cart/vider", to: "cart#clear", as: :cart_clear
  delete "cart/logout", to: "cart#logout", as: :cart_logout

  resources :checkout, only: [ :new ] do
    collection do
      post :verify_phone
      post :verify_otp
      post :create_payment_intent
      post :update_pickup_location
      post :create_cash_order
      post :create_wallet_order
      get :success
    end
  end

  resources :orders, only: [ :show ], param: :token

  # Customer authentication and account
  get "connexion", to: "customers/sessions#new", as: :customer_login
  post "connexion", to: "customers/sessions#create"
  delete "deconnexion", to: "customers/sessions#destroy", as: :customer_logout

  # Customer calendar (root level for cleaner URLs)
  get "calendrier", to: "customers/calendar#show", as: :calendar
  patch "calendrier/update_day", to: "customers/calendar#update_day", as: :calendar_update_day
  post "calendrier/intro/vu", to: "customers/calendar#mark_intro_seen", as: :calendar_intro_seen

  namespace :customers do
    get "mon-compte", to: "account#show", as: :account
    get "mon-compte/edit", to: "account#edit", as: :edit_account
    patch "mon-compte", to: "account#update"
    # Village du client, demandé dans un encart (compte, confirmation de commande).
    patch "mon-compte/village", to: "account#update_locality", as: :account_locality
    delete "mon-compte/commandes/:id", to: "account#cancel_order", as: :cancel_order
    patch "mon-compte/commandes/:id/recuperee", to: "account#pickup_order", as: :pickup_order

    # Signalement d'un problème au retrait (#remboursement-partiel) : le client
    # coche les lignes qui clochent, l'équipe reçoit l'e-mail et décide.
    get "mon-compte/commandes/:id/signalement", to: "order_issues#new", as: :new_order_issue
    post "mon-compte/commandes/:id/signalement", to: "order_issues#create", as: :order_issues

    # Facture PDF du détail d'une commande, téléchargeable par les clients
    # « facturables » (#38). Gating « billable » + propriété dans le contrôleur.
    get "factures/commande/:order_id", to: "invoices#order", as: :order_invoice

    # Wallet routes
    get "portefeuille", to: "wallets#show", as: :wallet
    get "portefeuille/recharger", to: "wallets#reload", as: :wallet_reload
    post "portefeuille/recharger", to: "wallets#create_reload", as: :wallet_create_reload
    get "portefeuille/success", to: "wallets#reload_success", as: :wallet_reload_success
  end

  # Email preferences (unsubscribe link in non-OTP emails — no login required, signed token)
  get "e-mails/preferences/:token", to: "email_preferences#show", as: :email_preferences
  patch "e-mails/preferences/:token", to: "email_preferences#update"

  # Webhooks
  post "/webhooks/stripe", to: "webhooks#stripe"

  # Private, read-only JSON API for AI agents.
  # Auth: Authorization: Bearer <TRANCHESDEVIE_API_KEY>. Only GET routes exist.
  namespace :api do
    namespace :v1 do
      # Agent entry points: discovery, machine spec, markdown guide.
      get "/", to: "root#index"
      get "openapi", to: "root#openapi"
      get "docs", to: "root#docs"
      get "stats", to: "stats#index"

      resources :products, only: [ :index, :show ] do
        resources :variants, only: [ :index ], controller: "product_variants"
      end
      resources :product_variants, only: [ :index, :show ]

      resources :bake_days, only: [ :index, :show ] do
        resources :orders, only: [ :index ], controller: "orders"
      end

      resources :customers, only: [ :index, :show ] do
        resources :orders, only: [ :index ], controller: "orders"
        resource :wallet, only: [ :show ], controller: "wallets"
      end

      resources :orders, only: [ :index, :show ]
      resources :payments, only: [ :index, :show ]

      resources :wallets, only: [ :index, :show ] do
        resources :transactions, only: [ :index ], controller: "wallet_transactions"
      end
      resources :wallet_transactions, only: [ :index, :show ]

      # Demandes de Pizza party (#pizza-parties) : filtrables par état
      # (?state=pending), pour qu'un agent sache ce qui attend une réponse.
      resources :party_requests, only: [ :index, :show ]
      resources :groups, only: [ :index, :show ]
      resources :flours, only: [ :index, :show ]
      resources :mold_types, only: [ :index, :show ]
      resources :pickup_locations, only: [ :index, :show ]
      resources :ingredients, only: [ :index, :show ]
      resources :artisans, only: [ :index, :show ]
      resource :production_setting, only: [ :show ]
      resources :sms_messages, only: [ :index, :show ]
      resources :email_messages, only: [ :index, :show ]

      # JSON 404 for any other GET under /api/v1 (keep last).
      get "*unmatched", to: "base#not_found_route"
    end
  end

  # Admin routes
  namespace :admin do
    root to: "sessions#index"
    get "login", to: "sessions#new"
    post "login", to: "sessions#create"
    delete "logout", to: "sessions#destroy"

    # Centre d'aide des boulangers (doc intégrée, style GitBook).
    get "aide", to: "help#index", as: :help
    get "aide/:slug", to: "help#show", as: :help_article

    resources :reports, only: [ :index ] do
      collection do
        get :refunds
        get :baker_revenue
        get :payouts
        get :pizza_parties
        # Coût des matières premières valorisé aux prix historisés (#209).
        get :ingredient_costs
        # D'où viennent les mangeurs : clients ventilés par village déclaré.
        get :customer_origins
      end
    end
    get "billing", to: "billing#index", as: :billing
    # Suivi sur 12 mois : tableau croisé clients pro × mois, pour vérifier d'un
    # coup d'œil ce qui reste à facturer ou à encaisser (#retour Michael).
    get "billing/suivi", to: "billing#tracking", as: :billing_tracking
    # Marquage groupé des commandes depuis l'écran Facturation (#retour Manon) :
    # « facturées » quand la facture part, « payées » quand l'argent arrive.
    patch "billing/commandes", to: "billing#bulk_update", as: :billing_bulk_update
    # Écarts de montant : les commandes dont le total ne se déduit pas de leur
    # détail. Écran de relecture compta + son PDF (#retour Manon).
    get "billing/ecarts", to: "amount_discrepancies#index", as: :amount_discrepancies

    # Factures PDF (#38) : une commande, ou un ensemble (période / mois client).
    get "factures/commande/:order_id", to: "invoices#order", as: :order_invoice
    get "factures/periode", to: "invoices#period", as: :period_invoice
    # Bon de livraison PDF d'une commande, à côté du relevé (Facturation).
    get "bons-de-livraison/commande/:order_id", to: "delivery_notes#show", as: :order_delivery_note

    resources :orders, only: [ :index, :show, :new, :create, :edit, :update, :destroy ] do
      member do
        patch :update_status
        # Pointage de l'encaissement hors-ligne à la remise (#275) : axe
        # financier uniquement, ne touche pas au statut logistique.
        patch :encaissement
        post :refund
        # Annulation depuis la fiche, avec le sort de l'argent choisi dans le même
        # geste (portefeuille / carte / rien) ; sur une commande déjà annulée,
        # rembourse seulement (#annulation-portefeuille).
        post :cancel
        # Prélèvement sur le portefeuille du client d'une commande due saisie en admin.
        post :charge_wallet
        # Remboursement ligne à ligne d'une commande livrée
        # (#remboursement-partiel). Distinct de `refund`, qui rembourse tout et
        # annule la commande.
        post :partial_refund, to: "partial_refunds#create"
      end
    end

    # Problèmes signalés par les clients au retrait (#remboursement-partiel).
    resources :order_issues, only: [ :index ] do
      member do
        patch :resolve
      end
    end

    resources :customers, only: [ :index, :show, :new, :create, :edit, :update, :destroy ] do
      collection do
        # Autocomplétion JSON du filtre client de la page Commandes.
        get :search
      end
      member do
        post :send_sms
        # Pointage groupé des commandes sélectionnées (liquide / virement).
        patch :encaissement
      end
      resources :sms_messages, only: [ :show ], controller: "sms_messages"
      resources :email_messages, only: [ :show ], controller: "email_messages" do
        member do
          post :resend
        end
      end
    end

    resources :groups, only: [ :index, :new, :create, :edit, :update ]

    resources :products, only: [ :index, :show, :new, :create, :edit, :update, :destroy ] do
      resources :variants, controller: "products", only: [ :new, :create ], param: :variant_id do
        collection do
          get :new, action: :new_variant, as: :new
          post :create, action: :create_variant, as: :create
        end
      end

      member do
        # Historique des coûtants de chaque variante et détail du calcul.
        get "couts", to: "products#cost_history", as: :cost_history
        get "variants/:variant_id", to: "products#show_variant", as: :variant
        get "variants/:variant_id/edit", to: "products#edit_variant", as: :edit_variant
        patch "variants/:variant_id", to: "products#update_variant"
        delete "variants/:variant_id", to: "products#destroy_variant"
        patch "variants/:variant_id/reorder_images", to: "products#reorder_variant_images", as: :reorder_variant_images
      end
    end

    resources :bake_days, only: [ :index, :show, :new, :create, :edit, :update, :destroy ] do
      member do
        get :confirm_cancel
        post :cancel
        # Feuille d'émargement PDF d'un point de retrait (#148), paramétrée par
        # ?pickup_location_id= — même pattern que Admin::InvoicesController.
        get :pickup_sheet
        # Bons de livraison du jour : un seul PDF, un bon par commande.
        get :delivery_notes, path: "bons-de-livraison"
        # Feuille compta (#feuille-compta) : reporting tableur par jour de cuisson
        # (validation des chiffres boulangers/4S, format feuille de Stéphanie).
        get :sheet
      end

      # Alerte « Capacité four » : rester à deux fournées pleines ou ouvrir une
      # 3e fournée (OvenBatchAlert).
      resource :oven_batch_plan, path: "plan-four", only: [ :update ]

      # Calculateur de fournées (#194) : découpe manuelle du jour en 1 à N
      # enfournements, et affectation des lignes de commande à chacun.
      # Chemin distinct de `fournees/:id` à dessein : imbriquer l'affectation
      # sous le même segment ferait matcher `batches#update` avec
      # `id: "affectations"` selon l'ordre de déclaration (cf. #200).
      resource :batch_assignment, path: "affectation-fournee", only: [ :update ]
      # « Proposer une répartition » : remplace les fournées du jour par une
      # proposition calculée, que les boulangers ajustent ensuite à la main.
      resource :batch_proposal, path: "proposition-fournees", only: [ :create ]
      resources :batches, path: "fournees", only: [ :create, :update, :destroy ]
    end

    # Points de retrait (#148) : CRUD + cochage des fournées ouvertes.
    resources :pickup_locations, path: "points-de-retrait",
      only: [ :index, :new, :create, :edit, :update, :destroy ]

    # Événements party (#pizza-parties) : événements publics (CRUD) + blocages de
    # créneaux des parties privées.
    #
    # L'ORDRE COMPTE (#200). `resources :party_events, path: "parties"` génère
    # `GET /admin/parties/:id` : déclaré en premier, il capturait
    # `/admin/parties/blocages` avec `id: "blocages"` et renvoyait une 404, en
    # rendant `party_slot_blocks#index` inatteignable. Le chemin le plus
    # spécifique passe donc devant. Ne pas réinverser.
    # File des demandes de party privée (#pizza-parties). Déclarée AVANT
    # `party_events` pour la même raison que les blocages : `path: "parties"`
    # capturerait `parties/demandes` comme un id.
    resources :party_requests, path: "parties/demandes", only: [ :index, :show ] do
      member do
        post :accept
        post :refuse
        post :retract
        patch :update_headcount
      end
    end
    # Page de confirmation ouverte depuis un lien e-mail signé. GET = afficher un
    # bouton, jamais agir : les clients mail préchargent les liens.
    get "parties/decision", to: "party_decisions#show", as: :party_decision
    resources :party_slot_blocks, path: "parties/blocages", only: [ :index, :create, :destroy ]
    # Ouvertures exceptionnelles (#pizza-parties) : même précaution d'ordre que
    # les blocages — `path: "parties"` capturerait sinon `parties/ouvertures`.
    resources :party_openings, path: "parties/ouvertures", only: [ :index, :create, :destroy ]
    # Création à la main d'une party PRIVÉE (#204). Déclaré avant
    # `party_events` : `path: "parties"` capturerait sinon `parties/privees`.
    # Plus de `toggle_paid` (#pizza-parties) : l'encaissement d'une party saisie
    # en admin passe par le chemin unique `Admin::OrdersController#encaissement`,
    # qui trace le MOYEN et refuse d'écraser un paiement Stripe abouti.
    resources :private_parties, path: "parties/privees", only: [ :new, :create, :edit, :update, :destroy ]
    resources :party_events, path: "parties" do
      # Inscriptions ajoutées à la main sur une party publique (#203).
      resources :party_registrations, path: "inscriptions", only: [ :new, :create, :edit, :update, :destroy ] do
        member do
          patch :toggle_paid
        end
      end
    end

    # Ateliers (#208) : revenu complémentaire, à part de la production.
    resources :workshops, path: "ateliers"

    # Achats de matières premières : posent les prix au kilo et recalculent
    # les coûtants des variantes.
    resources :purchases, path: "achats" do
      collection do
        post :recalculate, path: "recalculer"
      end
    end

    get "parametres", to: "settings#index", as: :settings
    scope path: "parametres", as: "settings", module: "settings" do
      # Prix au kilo historisés par date d'effet (#209) : mêmes écrans pour les
      # farines et les ingrédients, un seul contrôleur.
      resources :flours, path: "farines" do
        resources :kilo_prices, controller: "kilo_prices", path: "prix",
                                only: [ :index, :new, :create, :edit, :update, :destroy ]
      end
      resources :artisans do
        resources :revenue_shares, only: [ :index, :new, :create, :edit, :update, :destroy ],
                                   controller: "artisan_revenue_shares", path: "parts-de-revenu"
      end
      # Partenariats de revenu (#54) : regroupent des artisans qui mettent en
      # commun leur revenu brut puis se le répartissent (ex. Romane & Stéphanie
      # à 50/50).
      resources :revenue_partnerships, path: "partenariats",
                only: [ :index, :new, :create, :edit, :update, :destroy ]
      resources :ingredients do
        resources :kilo_prices, controller: "kilo_prices", path: "prix",
                                only: [ :index, :new, :create, :edit, :update, :destroy ]
      end
      resources :mold_types, path: "types-de-moules"
      resources :suppliers, path: "fournisseurs", except: [ :show ]
      resource :production_setting, path: "capacites-de-production", only: [ :edit, :update ]
      # Message « commande prête » éditable (SMS + email) — page « Notifications ».
      resource :notification_setting, path: "notifications", only: [ :edit, :update ]
      # Paramètres généraux historisés du calcul des revenus boulangers (#54) :
      # transport (15 €/jour) et taux 4 Sources (30 %). Un seul contrôleur gère
      # les deux clés via le paramètre `:key`.
      resources :revenue_parameters, path: "revenus-boulangers", only: [ :index, :new, :create, :edit, :update, :destroy ]
      # Lieux de vente (#150) : CRUD + coûts historisés par période de validité.
      resources :sales_locations, path: "lieux-de-vente" do
        resources :sales_location_costs, controller: "sales_location_costs",
          path: "couts", only: [ :index, :new, :create, :edit, :update, :destroy ]
      end
    end
  end
end
