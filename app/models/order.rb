class Order < ApplicationRecord
  enum :status, {
    pending: 0,
    paid: 1,
    ready: 2,
    picked_up: 3,
    no_show: 4,
    cancelled: 5,
    unpaid: 6,
    planned: 7,
    # Réservation de Pizza party validée par la boulangerie mais PAS ENCORE PAYÉE
    # (#pizza-parties). Volontairement distinct de `unpaid`, qui signifie « vente
    # due, facturée » et entraîne la commande dans COMPLETED_STATUSES (le CA), dans
    # BakeDayPartyOrders::PRODUCTION_STATUSES (les pâtons à pétrir) et donc dans
    # BakeCapacityService. Une party validée n'est ni une vente ni une pâte tant
    # que l'argent n'est pas encaissé : elle n'appartient à aucune des deux
    # constantes, et c'est structurel — pas une exclusion à répliquer dans chaque
    # rapport.
    awaiting_payment: 8
  }

  # Statut de paiement (axe financier) — distinct du `status` logistique.
  # `prefix: :payment_status` évite la collision de méthodes (`paid?`, `unpaid?`)
  # avec l'enum `status` ci-dessus. `partially_paid` est réservé (non implémenté).
  enum :payment_status, {
    unpaid: 0,
    paid: 1,
    partially_paid: 2,
    refunded: 3
  }, prefix: :payment_status

  # Moyen d'encaissement HORS-LIGNE, pointé à la main par le boulanger au moment
  # de la remise (#275). L'app ne peut pas deviner un paiement en liquide : ce
  # champ est la seule trace qu'elle en aura jamais. Nul tant que personne n'a
  # pointé — « non pointé » n'est PAS « impayé ».
  #
  # `online` et `with_stay` servent surtout aux parties privées : une party
  # réglée en ligne HORS de cette app (lien de paiement des 4 Sources), ou
  # ajoutée à la facture d'un séjour de groupe.
  enum :offline_payment_method, {
    cash: 0,
    transfer: 1,
    online: 2,
    with_stay: 3
  }, prefix: :offline_payment

  # Statut de facturation (axe comptable) — a-t-on émis la facture ?
  enum :invoice_status, {
    not_invoiced: 0,
    invoiced: 1
  }, prefix: :invoice_status

  # `party` (#pizza-parties) : commande issue d'un événement party (privé/public),
  # datée par son `party_event`, SANS fournée.
  enum :source, { checkout: 0, calendar: 1, admin: 2, party: 3 }

  # Longueur maximale du commentaire client (#169). Annoncée au client dans le
  # formulaire et appliquée côté serveur.
  CUSTOMER_NOTE_MAX_LENGTH = 500

  belongs_to :customer
  # Optionnel : une commande party n'a pas de fournée (elle porte un party_event).
  belongs_to :bake_day, optional: true
  belongs_to :party_event, optional: true
  # Un événement party PRIVÉ naît de la réservation du client : si sa commande
  # disparaît (échec Stripe, paiement abandonné expiré), l'événement orphelin ne
  # doit pas continuer à consommer la capacité du créneau (#pizza-parties).
  after_destroy :release_orphaned_private_party_event
  belongs_to :pickup_location
  has_many :order_items, dependent: :destroy
  has_many :wallet_transactions
  has_one :payment, dependent: :destroy
  # Problèmes signalés par le client au retrait, et remboursements partiels
  # décidés par les boulangers (#remboursement-partiel).
  has_many :order_issues, dependent: :destroy
  has_many :partial_refunds, dependent: :destroy
  # Demande dont cette commande est issue (#pizza-parties) : présente pour une
  # party privée réservée par un client, absente pour une party saisie en admin.
  has_one :party_request, dependent: :nullify
  has_many :invoice_orders, dependent: :destroy
  has_many :invoices, through: :invoice_orders

  validates :total_cents, presence: true, numericality: { greater_than: 0 }
  validates :public_token, presence: true, uniqueness: true
  # Commentaire libre du client sur une réservation de Pizza party privée (#169).
  # Nullable en base : les commandes de pain n'en ont pas, et les réservations
  # antérieures à cette colonne non plus.
  validates :customer_note, length: { maximum: CUSTOMER_NOTE_MAX_LENGTH }, allow_nil: true
  validates :order_number, presence: true
  # Unicité vérifiée À LA CRÉATION seulement (TRANCHESDEVIE-Z / -H).
  #
  # Le numéro ne change plus jamais après la création : le revalider à chaque
  # `update!` n'apporte aucune garantie et ajoute une course. Le checkout en
  # ligne créait la commande, appelait Stripe, puis faisait
  # `order.update!(payment_intent_id:)` — et ce dernier explosait en
  # `RecordInvalid` sur l'unicité, attrapé par un `rescue` écrit pour les échecs
  # d'enregistrement CLIENT : le client lisait « Vérifie ton nom et ton e-mail »
  # alors que ni son nom ni son e-mail n'étaient en cause, et son inscription
  # était perdue. 30 occurrences, 8 clients, dont sur la party publique du 18/09.
  #
  # La vraie garantie reste en base (`index_orders_on_order_number`, unique) et
  # à la création via `ensure_unique_order_number` sous verrou consultatif.
  validates :order_number, uniqueness: true, on: :create
  validates :status, presence: true
  validates :requires_invoice, inclusion: { in: [ true, false ] }
  validate :pickup_location_open_on_bake_day
  validate :bake_day_or_party_event

  # Assiette de « une vente » pour TOUT le reporting daté (#274). C'est un CA
  # FACTURÉ : une commande livrée compte, qu'elle soit encaissée ou non.
  #
  # `unpaid` en fait partie parce que c'est le statut de naissance de toute
  # commande payée en cash (OrderCreationService) et le défaut des commandes
  # créées en admin — épiceries, Semisto, restaurants. Les exclure faisait
  # disparaître jusqu'à 87 % du CA d'une journée jusqu'à ce que
  # MarkOrdersReadyJob les bascule en `ready` le soir, et pour toujours quand ce
  # rattrapage n'avait pas lieu.
  #
  # `no_show` en fait partie aussi : le pain a été produit et l'argent souvent
  # encaissé — un client qui ne vient pas ne fait pas disparaître la vente.
  #
  # Restent dehors : `planned` (commande calendrier non encore confirmée),
  # `pending` (réservation transitoire d'un paiement en ligne, supprimée si
  # abandonnée) et `cancelled` (annulée / remboursée). Aucune des trois ne
  # correspond à un pain livré.
  COMPLETED_STATUSES = %w[unpaid paid ready picked_up no_show].freeze

  before_validation :generate_public_token, on: :create
  before_validation :generate_order_number, on: :create
  before_create :ensure_unique_order_number
  before_validation :assign_default_pickup_location, on: :create

  scope :recent, -> { order(created_at: :desc) }
  scope :by_bake_day, ->(bake_day) { where(bake_day: bake_day) }
  scope :completed, -> { where(status: COMPLETED_STATUSES) }
  scope :ready_unpaid, -> { ready.left_joins(:payment).where(payments: { id: nil }) }
  # Porte d'entrée de tout le reporting daté. L'exclusion des jours brouillon
  # (#197) vit ici plutôt que dans chaque rapport : un brouillon est une
  # calculatrice de boulanger, il ne doit apparaître dans aucun chiffre.
  scope :in_bake_day_range, lambda { |start_date, end_date|
    joins(:bake_day).where(bake_days: { baked_on: start_date..end_date, draft: false })
  }
  # Même porte que `in_bake_day_range`, mais datée par l'ÉVÉNEMENT quand il y en
  # a un. Une commande party n'a pas de fournée (#pizza-parties) : la jointure
  # INTERNE de `in_bake_day_range` la faisait disparaître des rapports party
  # sans lever d'erreur. Les jours brouillon restent exclus (#197) ; une
  # commande party, sans fournée, n'est jamais un brouillon.
  scope :in_event_date_range, lambda { |start_date, end_date|
    left_joins(:bake_day, :party_event)
      .where("bake_days.draft IS NOT TRUE")
      .where(
        "COALESCE(party_events.held_on, bake_days.baked_on) BETWEEN :start_date AND :end_date",
        start_date: start_date, end_date: end_date
      )
  }
  scope :from_calendar, -> { calendar }
  scope :from_checkout, -> { checkout }
  # Commandes affichables dans « Mon compte » (#144) : une commande `pending` est
  # une réservation de capacité transitoire du paiement en ligne (elle devient
  # `paid` ou est supprimée par ExpireStalePendingOrdersJob). Elle ne représente
  # jamais une commande réelle côté client, donc on ne la liste jamais.
  scope :visible_to_customer, -> { where.not(status: :pending) }
  # Commandes logistiquement avancées (prêtes / récupérées / non-récupérées) sans
  # paiement réel : ce sont celles affichées « payé » à tort avant #97
  # (clients à facture, Sémisto, épicerie). Identifiables pour nettoyage.
  scope :marked_paid_without_real_payment, lambda {
    where(status: %w[ready picked_up no_show]).where(payment_status: payment_statuses[:unpaid])
  }

  def total_euros
    (total_cents / 100.0).round(2)
  end

  # Somme des lignes au prix unitaire enregistré (avant remise). La remise de
  # groupe n'est pas stockée : elle se lit comme l'écart entre ce brut et
  # `total_cents`, exactement comme le fait le reporting (`net_cents_by_item`).
  def items_gross_cents
    order_items.sum { |item| item.qty * item.unit_price_cents }
  end

  # Remise appliquée à la commande (0 si aucune). Jamais négative : un total
  # supérieur au brut n'est pas une « remise » à afficher.
  def discount_cents
    [ items_gross_cents - total_cents, 0 ].max
  end

  # Nombre de sacs à pains pour la commande (#52) : 1 sac par unité de pain
  # produit (catégorie « breads » en production maison), pâtons/reventes exclus.
  def bread_bags_count
    order_items.includes(product_variant: :product).sum do |item|
      item.product_variant.product.incurs_bag_cost? ? item.qty : 0
    end
  end

  # Coût total des sacs à pains de la commande à une date donnée (par défaut le
  # jour de cuisson). `nb_sacs × prix_du_sac(à la date)`. Exposé pour le calcul
  # des bénéfices (#54). Si aucun prix de sac n'est défini à la date, le coût
  # est nul (aucune déduction).
  def bread_bags_cost_cents(on: bake_day&.baked_on || Date.current)
    price_cents = BreadBagPrice.amount_cents_on(on) || 0
    bread_bags_count * price_cents
  end

  # Commande de réservation d'une Pizza party PRIVÉE (par opposition à une
  # inscription à une party publique, qui porte aussi `source: :party`).
  def private_party?
    party_event&.kind_private_party? || false
  end

  # Nombre de pâtons d'une commande party — soit, une boule par personne, que la
  # party soit privée ou publique (cf. `Product#paton_line?`). SOURCE UNIQUE :
  # l'admin lisait le même nombre à trois endroits, chacun avec sa propre boucle,
  # et celle du tableau de bord oubliait les parties publiques — leurs cartes
  # annonçaient « 0 pâton » quand le tableau, lui, affichait les quantités.
  #
  # `includes` seulement si la collection n'est pas déjà chargée : les écrans qui
  # précèdent leurs commandes (tableau de bord d'une fournée, index des parties)
  # rappelleraient sinon la base une fois par commande.
  def party_paton_count
    items = order_items.loaded? ? order_items : order_items.includes(product_variant: :product)
    items.sum { |item| item.product_variant.product.paton_line? ? item.qty : 0 }
  end

  def can_be_cancelled_by_customer?
    # Une commande party n'a pas de fournée : `bake_day` est nul et l'appel à
    # `cut_off_passed?` levait un NoMethodError depuis « Mon compte » (#pizza-parties).
    # Son annulation ne passe pas par ici mais par la réservation elle-même
    # (PartyRequest avant paiement, remboursement après).
    return false if party?

    !bake_day.cut_off_passed? && (paid? || unpaid?)
  end

  # Le client peut confirmer lui-même le retrait d'une commande prête (#compte).
  def can_be_picked_up_by_customer?
    ready?
  end

  def unpaid_ready?
    ready? && payment.nil?
  end

  # Le paiement est considéré comme encaissé UNIQUEMENT s'il y a eu un paiement
  # réel (Stripe / portefeuille) ou un marquage explicite admin — jamais par le
  # simple passage logistique à « prêt » (#97). S'appuie sur `payment_status`
  # (#41), qui est synchronisé depuis les transactions réelles et n'est jamais
  # positionné par une transition de statut.
  def payment_received?
    payment_status_paid?
  end

  # Suppression admin : uniquement une commande sans aucun encaissement
  # (`payment_status` unpaid) ni facture émise. Une commande payée se
  # rembourse/annule, elle ne se supprime pas ; une remboursée ou facturée
  # garde son historique.
  def deletable_by_admin?
    payment_status_unpaid? && invoice_status_not_invoiced?
  end

  def wallet_order_debit
    wallet_transactions.detect { |transaction| transaction.transaction_type == "order_debit" }
  end

  # Méthode d'encaissement réellement enregistrée, indépendamment du statut.
  #
  # Priorité aux traces AUTOMATIQUES (Stripe, portefeuille) sur le pointage
  # manuel (#275) : si l'app a vu l'argent passer, c'est elle qui a raison.
  def payment_method
    return :stripe if payment.present?
    return :wallet if wallet_order_debit.present?
    return offline_payment_method.to_sym if offline_payment_method.present?

    nil
  end

  # Un encaissement AUTOMATIQUE a-t-il été tracé ? Une telle commande est déjà
  # payée pour de vrai : la pointer à la main n'aurait aucun sens, et l'écraser
  # serait une perte d'information (#275).
  def tracked_payment?
    payment.present? || wallet_order_debit.present?
  end

  # Marquée « payée » à la main (« Marquer comme payée », « Modifier ») sans
  # aucune trace d'encaissement : ni Stripe, ni débit du portefeuille, ni moyen
  # hors-ligne pointé. L'app ne sait donc pas si l'argent est arrivé. À
  # l'annulation, on ne propose plus par défaut de le « rendre » sur le
  # portefeuille : c'est ainsi que 60,25 € jamais prélevés y ont été recrédités
  # (portefeuille de Stéphanie, 26/11/2026).
  def payment_untraced?
    payment_received? && payment_method.nil?
  end

  # Commande remise mais dont l'encaissement n'a pas été pointé (#275).
  # Volontairement distinct de « impayé » : l'app ne trace pas le liquide, donc
  # elle ne PEUT PAS savoir si le client a payé.
  def settlement_pending?
    !tracked_payment? && offline_payment_method.blank?
  end

  # --- Remboursement partiel (#remboursement-partiel) ------------------------

  # Somme déjà rendue au client sur cette commande, tous canaux confondus. Les
  # remboursements partiels sont la SEULE source de ce montant : ils ne
  # touchent ni `status` ni `payment_status`, exprès.
  def partially_refunded_cents
    partial_refunds.sum(:amount_cents)
  end

  def partially_refunded?
    partially_refunded_cents.positive?
  end

  # Ce qu'il reste remboursable : le montant encaissé moins ce qui est déjà
  # reparti. Plafond dur du formulaire ET du service.
  def refundable_remaining_cents
    return 0 unless payment_received?
    return 0 if payment_refunded?

    [ total_cents - partially_refunded_cents, 0 ].max
  end

  # Quantités déjà remboursées par ligne : { order_item_id => qty }. Borne le
  # formulaire d'admin comme le service — on ne rembourse pas deux fois le même
  # pain.
  def refunded_qty_by_item
    PartialRefundItem.where(order_item_id: order_items.map(&:id)).group(:order_item_id).sum(:qty)
  end

  # --- Annulation par l'admin (#annulation-portefeuille) ---------------------

  # Statuts depuis lesquels le boulanger peut annuler une commande de pain depuis
  # sa fiche. Une commande retirée (ou non retirée) ne s'annule plus : on en rend
  # une partie (remboursement partiel). Les parties ont leur propre parcours.
  ADMIN_CANCELLABLE_STATUSES = %w[pending unpaid paid ready planned awaiting_payment].freeze

  def admin_cancellable?
    !party? && ADMIN_CANCELLABLE_STATUSES.include?(status)
  end

  # Commande annulée dont l'argent encaissé n'a pas (encore) été rendu : c'est
  # le cas d'une annulation faite depuis « Modifier » (le statut seul ne rend
  # rien). La fiche propose alors de rembourser après coup.
  def cancelled_with_money_to_return?
    cancelled? && !party? && refundable_remaining_cents.positive?
  end

  def can_be_partially_refunded?
    !cancelled? && refundable_remaining_cents.positive?
  end

  # Net par ligne de CETTE commande (remise du client répartie au prorata),
  # sur lequel se calcule le montant proposé d'un remboursement partiel.
  def net_cents_by_item
    self.class.net_cents_by_item(self)
  end

  # Fenêtre pendant laquelle le client peut encore signaler un problème depuis
  # « Mon compte ». Assez large pour un retrait du vendredi raconté le lundi,
  # assez courte pour qu'on ne rouvre pas une fournée d'il y a deux mois.
  ISSUE_REPORT_WINDOW_DAYS = 14

  def can_report_issue_by_customer?
    return false unless %w[paid ready picked_up].include?(status)
    return false if event_date.blank?

    event_date <= Date.current && event_date >= ISSUE_REPORT_WINDOW_DAYS.days.ago.to_date
  end

  def payment_refunded?
    payment&.refunded? ||
      wallet_transactions.any? { |transaction| transaction.transaction_type == "order_refund" }
  end

  # Statut de paiement déduit des transactions RÉELLES (Stripe + portefeuille),
  # indépendamment du `status` logistique. C'est la source de vérité automatique
  # pour `payment_status` (cf. #41) :
  #   - "refunded" si un remboursement réel existe (prime sur le reste) ;
  #   - "paid"     si un encaissement réel existe (Stripe succeeded ou débit wallet) ;
  #   - "unpaid"   sinon.
  def derived_payment_status
    return "refunded" if payment_refunded?
    return "paid" if real_payment_received?

    "unpaid"
  end

  # Recalcule `payment_status` à partir des transactions réelles et le persiste
  # si nécessaire. Appelé automatiquement lorsqu'un paiement ou une transaction
  # de portefeuille est enregistré (cf. Payment / WalletTransaction). Les
  # commandes hors-ligne (cash) sans transaction ne sont jamais touchées ici :
  # le marquage manuel admin reste donc préservé.
  def sync_payment_status!
    new_status = derived_payment_status

    # La synchronisation automatique ne fait que refléter un encaissement ou un
    # remboursement RÉEL. Elle ne repasse jamais à "unpaid" : un marquage manuel
    # admin (paiement hors-ligne cash / client à facture) reste donc préservé.
    return if new_status == "unpaid"
    return if payment_status == new_status

    update_column(:payment_status, self.class.payment_statuses[new_status])
  end

  # Recalcule `payment_status` depuis les transactions réelles, en autorisant le
  # retour à "unpaid" — corrige les commandes marquées « payé » à tort (#97).
  # Contrairement à `sync_payment_status!`, peut RÉTROGRADER : à n'utiliser que
  # pour un nettoyage ponctuel (un marquage manuel admin sans transaction serait
  # réinitialisé). Cf. la tâche `orders:resync_payment_status`.
  def recompute_payment_status!
    update_column(:payment_status, self.class.payment_statuses[derived_payment_status])
  end

  # Date d'encaissement du paiement.
  # La valeur stockée (saisie manuelle pour les paiements hors-ligne, ou
  # renseignée automatiquement via le webhook Stripe) prime ; à défaut on la
  # déduit de la trace de paiement (paiement Stripe ou débit du portefeuille).
  def paid_at
    read_attribute(:paid_at) || payment&.created_at || wallet_order_debit&.created_at
  end

  def can_transition_to?(new_status)
    case status.to_sym
    when :pending
      new_status.to_sym == :paid
    when :awaiting_payment
      # Payée (le client a réglé dans les temps) ou annulée (échéance dépassée,
      # retrait de la validation, blocage du créneau).
      [ :paid, :cancelled ].include?(new_status.to_sym)
    when :planned
      # `unpaid` : commande planifiée d'un client interne (`skip_wallet_check`),
      # confirmée au cut-off sans débit du portefeuille.
      [ :paid, :unpaid, :cancelled ].include?(new_status.to_sym)
    when :paid
      [ :ready, :cancelled ].include?(new_status.to_sym)
    when :unpaid
      [ :paid, :ready, :cancelled ].include?(new_status.to_sym)
    when :ready
      [ :picked_up, :no_show, :cancelled ].include?(new_status.to_sym)
    else
      false
    end
  end

  def transition_to!(new_status)
    raise ArgumentError, "Invalid transition from #{status} to #{new_status}" unless can_transition_to?(new_status)

    update!(status: new_status)
  end

  class << self
    # Toutes les commandes finalisées de la période, Pizza parties comprises :
    # une party n'a pas de fournée et la jointure interne de `in_bake_day_range`
    # la faisait disparaître du CA (écart avec « Revenus boulangers », déc. 2026).
    def revenue_between(start_date, end_date)
      completed.in_event_date_range(start_date, end_date).sum(:total_cents)
    end

    # Total des commissions Stripe (en cents) prélevées sur les commandes
    # finalisées payées via Stripe sur la période. Les paiements hors Stripe
    # (portefeuille, encaissement manuel) n'ont pas de commission.
    def stripe_fees_between(start_date, end_date)
      completed
        .in_event_date_range(start_date, end_date)
        .joins(:payment)
        .sum("payments.stripe_fee_cents")
    end

    # Remboursements (Stripe + portefeuille) effectués sur la période, ventilés
    # par jour de cuisson de la commande remboursée — même axe temporel que le CA.
    # Les commandes remboursées (statut `cancelled`) sont déjà exclues du CA via
    # le scope `completed`.
    def refunds_summary_between(start_date, end_date)
      stripe = stripe_refunds_between(start_date, end_date)
      wallet = wallet_refunds_between(start_date, end_date)
      # Les remboursements PARTIELS (#remboursement-partiel) n'annulent pas la
      # commande : sans cette troisième assiette, de l'argent sortait du compte
      # sans apparaître nulle part dans les chiffres.
      partial = partial_refunds_between(start_date, end_date)

      {
        stripe: stripe,
        wallet: wallet,
        partial: partial,
        count: stripe[:count] + wallet[:count] + partial[:count],
        amount_cents: stripe[:amount_cents] + wallet[:amount_cents] + partial[:amount_cents],
        # Stripe ne rembourse pas sa commission lors d'un remboursement : elle
        # reste donc à la charge de la boulangerie et grève le CA net.
        stripe_fee_cents: stripe[:stripe_fee_cents]
      }
    end

    # Remboursements Stripe : commandes dont le paiement a été remboursé.
    def stripe_refunds_between(start_date, end_date)
      scope = in_event_date_range(start_date, end_date)
                .joins(:payment)
                .merge(Payment.refunded)

      {
        count: scope.distinct.count(:id),
        amount_cents: scope.sum(:total_cents),
        stripe_fee_cents: scope.sum("payments.stripe_fee_cents")
      }
    end

    # Remboursements portefeuille : transactions de type `order_refund`.
    def wallet_refunds_between(start_date, end_date)
      scope = wallet_refunds_scope(start_date, end_date)

      {
        count: scope.count,
        amount_cents: scope.sum(:amount_cents)
      }
    end

    # Remboursements partiels : quelques lignes rendues sur une commande qui,
    # elle, reste vendue. Datés par la fournée (ou l'événement) de la commande,
    # comme le reste du reporting.
    def partial_refunds_between(start_date, end_date)
      scope = PartialRefund.in_event_date_range(start_date, end_date)
      # Ventilation par canal : sans elle, « Remboursé sur portefeuille » affichait
      # 0 € alors que des pains manquants y avaient été rendus (déc. 2026).
      by_channel = scope.group(:channel).sum(:amount_cents)
      counts = scope.group(:channel).count

      {
        count: scope.count,
        amount_cents: scope.sum(:amount_cents),
        by_channel: PartialRefund.channels.keys.to_h do |channel|
          [ channel.to_sym, { count: counts[channel].to_i, amount_cents: by_channel[channel].to_i } ]
        end
      }
    end

    # Détail ligne à ligne des remboursements de la période (#100), pour le
    # drill-down depuis le total. Même périmètre que `refunds_summary_between`
    # (ventilé par jour de cuisson) pour rester cohérent avec les totaux.
    # Chaque entrée : client, montant remboursé, date du remboursement, commande
    # liée, source (stripe/wallet) et motif si disponible. Trié du plus récent.
    def detailed_refunds_between(start_date, end_date)
      (stripe_refund_details_between(start_date, end_date) +
        wallet_refund_details_between(start_date, end_date) +
        partial_refund_details_between(start_date, end_date))
        .sort_by { |refund| refund[:refunded_at] }
        .reverse
    end

    def stripe_refund_details_between(start_date, end_date)
      in_event_date_range(start_date, end_date)
        .joins(:payment)
        .merge(Payment.refunded)
        .preload(:customer, :payment)
        .map do |order|
          {
            source: :stripe,
            customer_name: order.customer.full_name,
            amount_cents: order.total_cents,
            refunded_at: order.payment.updated_at,
            order: order,
            reason: nil
          }
        end
    end

    def wallet_refund_details_between(start_date, end_date)
      wallet_refunds_scope(start_date, end_date)
        .preload(order: :customer)
        .map do |transaction|
          {
            source: :wallet,
            customer_name: transaction.order.customer.full_name,
            amount_cents: transaction.amount_cents,
            refunded_at: transaction.created_at,
            order: transaction.order,
            reason: transaction.description
          }
        end
    end

    def partial_refund_details_between(start_date, end_date)
      PartialRefund.in_event_date_range(start_date, end_date)
        .preload(:partial_refund_items, order: :customer)
        .map do |refund|
          {
            source: :"partiel_#{refund.channel}",
            customer_name: refund.order.customer.full_name,
            amount_cents: refund.amount_cents,
            refunded_at: refund.created_at,
            order: refund.order,
            reason: refund.reason
          }
        end
    end

    # CA NET par produit (#153) : la remise éventuelle de chaque commande est
    # répartie au prorata du poids brut de ses lignes, si bien que la somme du CA
    # par produit se réconcilie EXACTEMENT avec `revenue_between` (net). Le prix
    # brut n'étant pas stocké au net par ligne, on répartit `total_cents` (net)
    # de la commande sur ses lignes (cf. `each_net_order_line`). Trié par CA net.
    def sales_by_product_between(start_date, end_date)
      acc = Hash.new { |hash, key| hash[key] = { name: nil, total_quantity: 0, total_cents: 0 } }

      each_net_order_line(start_date, end_date) do |_order, item, net_cents|
        product = item.product_variant.product
        bucket = acc[product.id]
        bucket[:name] = product.name
        bucket[:total_quantity] += item.qty
        bucket[:total_cents] += net_cents
      end

      acc.values
         .map { |bucket| { product_name: bucket[:name], total_quantity: bucket[:total_quantity], total_cents: bucket[:total_cents] } }
         .sort_by { |entry| -entry[:total_cents] }
    end

    # CA NET par VARIANTE (format) sur la période, avec quantités (#feuille-compta).
    # Même répartition de la remise que `sales_by_product_between` (le net se
    # réconcilie avec `revenue_between`) mais ventilé par variante — chaque format
    # de pain est une ligne distincte, comme dans la feuille compta de Stéphanie.
    # `total_gross_cents` = CA AVANT remise (Σ qty × prix unitaire de la ligne) ;
    # la remise du format = brut − net.
    # Retour : [ { variant:, total_quantity:, total_gross_cents:, total_cents: }, ... ],
    # trié par CA net.
    def sales_by_variant_between(start_date, end_date)
      acc = Hash.new { |hash, key| hash[key] = { variant: nil, total_quantity: 0, total_gross_cents: 0, total_cents: 0 } }

      each_net_order_line(start_date, end_date) do |_order, item, net_cents|
        bucket = acc[item.product_variant_id]
        bucket[:variant] = item.product_variant
        bucket[:total_quantity] += item.qty
        bucket[:total_gross_cents] += item.qty * item.unit_price_cents
        bucket[:total_cents] += net_cents
      end

      acc.values.sort_by { |entry| -entry[:total_cents] }
    end

    # CA NET par catégorie interne (#153). Même répartition de la remise que
    # `sales_by_product_between` : la somme se réconcilie avec `revenue_between`.
    def sales_by_internal_category_between(start_date, end_date)
      acc = Hash.new { |hash, key| hash[key] = { total_quantity: 0, total_cents: 0, order_ids: Set.new } }

      each_net_order_line(start_date, end_date) do |order, item, net_cents|
        category = item.product_variant.product.internal_category
        bucket = acc[category]
        bucket[:total_quantity] += item.qty
        bucket[:total_cents] += net_cents
        bucket[:order_ids] << order.id
      end

      acc.map do |category, bucket|
        {
          internal_category: category,
          orders_count: bucket[:order_ids].size,
          total_quantity: bucket[:total_quantity],
          total_cents: bucket[:total_cents]
        }
      end.sort_by { |entry| -entry[:total_cents] }
    end

    def top_customers_between(start_date, end_date, limit: 10)
      orders_count = Arel.sql("COUNT(DISTINCT orders.id)")
      total_revenue = Arel.sql("SUM(orders.total_cents)")

      completed
        .in_event_date_range(start_date, end_date)
        .joins(:customer)
        .group("customers.id", "customers.first_name", "customers.last_name")
        .order(total_revenue.desc)
        .limit(limit)
        .pluck(
          "customers.first_name",
          "customers.last_name",
          orders_count,
          total_revenue
        ).map do |first_name, last_name, orders_count, total_cents|
          {
            customer_name: [ first_name, last_name ].compact.join(" ").strip,
            orders_count: orders_count.to_i,
            total_cents: total_cents.to_i
          }
        end
    end

    def sales_by_weekday_between(start_date, end_date, weekdays)
      completed
        .in_bake_day_range(start_date, end_date)
        .joins(:bake_day)
        .where("EXTRACT(DOW FROM bake_days.baked_on) IN (?)", weekdays)
        .group(Arel.sql("EXTRACT(DOW FROM bake_days.baked_on)"))
        .order(Arel.sql("EXTRACT(DOW FROM bake_days.baked_on)"))
        .pluck(
          Arel.sql("EXTRACT(DOW FROM bake_days.baked_on)::integer"),
          Arel.sql("COUNT(DISTINCT orders.id)"),
          Arel.sql("SUM(orders.total_cents)")
        ).map do |weekday, orders_count, total_cents|
          {
            weekday: weekday,
            orders_count: orders_count.to_i,
            total_cents: total_cents.to_i
          }
        end
    end

    def sales_by_month_between(start_date, end_date)
      month = Arel.sql("DATE_TRUNC('month', COALESCE(party_events.held_on, bake_days.baked_on))")

      completed
        .in_event_date_range(start_date, end_date)
        .group(month)
        .order(month)
        .pluck(
          month,
          Arel.sql("COUNT(DISTINCT orders.id)"),
          Arel.sql("SUM(orders.total_cents)")
        ).map do |month, orders_count, total_cents|
          {
            month: month.to_date,
            orders_count: orders_count.to_i,
            total_cents: total_cents.to_i
          }
        end
    end

    # Net par ligne d'UNE commande : { order_item_id => net_cents }, dont la somme
    # égale EXACTEMENT `order.total_cents`. Même répartition de la remise que
    # `each_net_order_line`, mais sur une commande isolée — ce qui permet aux
    # barèmes party (#274) de raisonner en NET comme le reste du reporting.
    def net_cents_by_item(order)
      items = order.order_items.to_a
      return {} if items.empty?

      gross = items.map { |item| item.qty * item.unit_price_cents }
      net = distribute_net_cents(gross, order.total_cents)

      items.each_with_index.to_h { |item, index| [ item.id, net[index] ] }
    end

    private

    # Recrédits portefeuille d'annulation, datés par la commande remboursée
    # (fournée, ou événement pour une party). L'ancienne jointure interne sur la
    # fournée ignorait les parties et ne filtrait pas les jours brouillon.
    def wallet_refunds_scope(start_date, end_date)
      WalletTransaction.order_refund
                       .where(order_id: in_event_date_range(start_date, end_date).select(:id))
    end

    # Parcourt chaque ligne des commandes finalisées de la période en fournissant
    # son CA NET (#153). Pour chaque commande, la remise (Σ prix bruts −
    # total_cents) est répartie au prorata du poids brut de ses lignes, en cents
    # entiers dont la somme égale EXACTEMENT le total net de la commande. La
    # ventilation par produit/catégorie se réconcilie donc avec `revenue_between`.
    # Yield : (order, order_item, net_cents_de_la_ligne).
    def each_net_order_line(start_date, end_date)
      completed
        .in_event_date_range(start_date, end_date)
        .includes(order_items: { product_variant: :product })
        .find_each do |order|
          items = order.order_items.to_a
          next if items.empty?

          gross_line_cents = items.map { |item| item.qty * item.unit_price_cents }
          net_line_cents = distribute_net_cents(gross_line_cents, order.total_cents)

          items.each_with_index do |item, index|
            yield order, item, net_line_cents[index]
          end
        end
    end

    # Répartit `total_cents` (net) sur des lignes au prorata de `weights` (poids
    # bruts), en cents entiers dont la somme égale EXACTEMENT `total_cents`. La
    # dérive d'arrondi (au plus quelques cents) est absorbée par la ligne au poids
    # le plus élevé. Poids tous nuls (commande entièrement offerte) → tout le net
    # est porté par la première ligne (cas dégénéré, reste réconcilié).
    def distribute_net_cents(weights, total_cents)
      return [] if weights.empty?

      weight_sum = weights.sum
      if weight_sum.zero?
        shares = Array.new(weights.size, 0)
        shares[0] = total_cents
        return shares
      end

      shares = weights.map { |weight| (total_cents * weight / weight_sum.to_f).round }
      drift = total_cents - shares.sum
      heaviest_index = weights.each_with_index.max_by { |weight, _| weight }.last
      shares[heaviest_index] += drift
      shares
    end
  end

  # Date de l'événement pour le client : la party est datée par son événement,
  # toute autre commande par sa fournée (#pizza-parties).
  def event_date
    party_event&.held_on || bake_day&.baked_on
  end

  private

  # Toute commande a un point de retrait (#148). Les chemins qui n'en fournissent
  # pas (création admin, reprise d'une commande historique) retombent sur le lieu
  # par défaut de la fournée — « Les 4 Sources » dans les faits.
  def assign_default_pickup_location
    return if pickup_location_id.present?

    open_locations = bake_day ? bake_day.open_pickup_locations.to_a : []
    fallback = open_locations.find(&:default?) || open_locations.first || PickupLocation.default_location

    self.pickup_location_id = fallback&.id
  end

  # Une commande ne peut pas être retirée dans un lieu qui n'est pas ouvert sur
  # sa fournée. Garde-fou serveur : le sélecteur client masque déjà ces lieux,
  # mais une requête forgée ou une page périmée doit être rejetée ici.
  def pickup_location_open_on_bake_day
    return if pickup_location_id.blank? || bake_day.nil?
    return if bake_day.pickup_location_ids.include?(pickup_location_id)

    errors.add(:pickup_location, "n'est pas disponible pour cette fournée")
  end

  # Détruit l'événement privé si cette commande était la dernière à le porter
  # (une réservation privée = un PartyEvent, cf. PartyReservationService).
  def release_orphaned_private_party_event
    return unless party_event&.kind_private_party?
    return if party_event.orders.where.not(id: id).exists?

    party_event.destroy
  end

  # Une commande party est datée par son événement (sans fournée) ; toute autre
  # commande reste rattachée à une fournée (#pizza-parties).
  def bake_day_or_party_event
    if party? || party_event_id.present?
      errors.add(:party_event, "est requis pour une commande party") if party_event_id.nil?
    elsif bake_day_id.nil?
      errors.add(:bake_day, "est requis")
    end
  end

  # Encaissement réel (par opposition au `status` logistique) : un paiement
  # Stripe abouti, ou un débit du portefeuille.
  def real_payment_received?
    (payment.present? && payment.succeeded?) ||
      wallet_transactions.any? { |transaction| transaction.transaction_type == "order_debit" }
  end

  def generate_public_token
    return if public_token.present?

    loop do
      # Generate 16 random bytes and convert to integer for Base58 encoding
      bytes = SecureRandom.random_bytes(16)
      # Convert bytes to integer (big-endian, treating as 128-bit number)
      integer = bytes.unpack1("H*").to_i(16)
      self.public_token = Base58.encode(integer)[0..23]
      break unless Order.exists?(public_token: public_token)
    end
  end

  # Espace du verrou consultatif d'attribution des numéros de commande —
  # distinct des verrous bake_day, portefeuille (8100), party privée (8300)
  # et party publique (8400).
  ORDER_NUMBER_LOCK_KEY = 8_500

  # Deux créations concurrentes calculaient le même « dernier + 1 » (TRANCHESDEVIE-Z :
  # les deux passent la validation avant que l'autre ne commite, et l'update!
  # suivant explose sur l'unicité). On sérialise l'attribution sous verrou
  # consultatif transactionnel : le second attend le commit du premier, voit son
  # numéro, et recalcule si le sien est pris.
  def ensure_unique_order_number
    self.class.connection.execute("SELECT pg_advisory_xact_lock(#{ORDER_NUMBER_LOCK_KEY})")
    return unless self.class.exists?(order_number: order_number)

    self.order_number = nil
    generate_order_number
  end

  def generate_order_number
    return if order_number.present?

    date_str = Date.current.strftime("%Y%m%d")
    last_order = Order.where("order_number LIKE ?", "TV-#{date_str}-%")
                      .order(:order_number)
                      .last

    sequence = if last_order&.order_number&.match(/TV-\d{8}-(\d{4})/)
                 last_order.order_number.match(/TV-\d{8}-(\d{4})/)[1].to_i + 1
    else
                 1
    end

    self.order_number = "TV-#{date_str}-#{sequence.to_s.rjust(4, '0')}"
  end
end
