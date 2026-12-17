require 'rails_helper'

# Stripe webhook → encaissement de la commande déjà réservée + idempotence.
# La commande est créée au moment du paiement (create_payment_intent), pas par
# le webhook. Le webhook ne fait que l'encaisser (pending → paid).
# `Stripe::Webhook.construct_event` est stubbé ; on pilote le contrôleur avec un
# événement fabriqué.
RSpec.describe 'Stripe webhook', type: :request do
  before do
    allow(OrderNotificationService).to receive(:send_confirmation)
  end

  # Bascule sur l'adapter ActiveJob `:test` uniquement pour les exemples qui
  # vérifient l'enfilement d'un job (matchers `have_enqueued_job`).
  around(:each, :active_job_test) do |example|
    original_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    example.run
    ActiveJob::Base.queue_adapter = original_adapter
  end

  let(:bake_day) { create(:bake_day, :can_order) }
  let(:customer) { create(:customer) }
  let(:pi_id) { "pi_test_#{SecureRandom.hex(6)}" }

  # Réservation : commande online en attente, rattachée au PaymentIntent.
  let!(:order) do
    create(:order, :pending, :with_items, customer: customer, bake_day: bake_day, payment_intent_id: pi_id)
  end

  def fabricate_event(type:, metadata: {})
    pi = double('Stripe::PaymentIntent', id: pi_id, metadata: metadata)
    double('Stripe::Event', id: "evt_#{SecureRandom.hex(6)}", type: type,
                            data: double('event_data', object: pi))
  end

  def deliver(event)
    allow(Stripe::Webhook).to receive(:construct_event).and_return(event)
    post '/webhooks/stripe', params: '{}', headers: { 'HTTP_STRIPE_SIGNATURE' => 't=1,v1=sig' }
  end

  describe 'payment_intent.succeeded — réservation de Pizza party' do
    # Le spec parent crée déjà une fournée (donc un point de retrait par
    # défaut) : on réutilise celui qui existe plutôt que d'en poser un second,
    # que le modèle refuse.
    let!(:default_pickup) do
      PickupLocation.default_location || create(:pickup_location, name: "Les 4 Sources", default: true)
    end
    let!(:party_product) { create(:product, :pizza_party) }
    let!(:party_variant) { create(:product_variant, product: party_product, price_cents: 1200) }
    let!(:forfait_product) { create(:product, :pizza_party_forfait) }
    let!(:forfait_variant) { create(:product_variant, product: forfait_product, price_cents: 4000, channel: "admin") }

    let(:party_order) do
      request = create(:party_request, customer: create(:customer))
      order = PartyDecisionService.new(request, decided_by: "Romane").accept
      order.update!(payment_intent_id: party_pi_id)
      order
    end
    let(:party_pi_id) { "pi_party_#{SecureRandom.hex(6)}" }

    def party_event_payload(amount:)
      pi = double('Stripe::PaymentIntent', id: party_pi_id, metadata: {}, amount: amount)
      double('Stripe::Event', id: "evt_#{SecureRandom.hex(6)}", type: 'payment_intent.succeeded',
                              data: double('event_data', object: pi))
    end

    it 'confirme la party même si le client a fermé son onglet' do
      order = party_order

      deliver(party_event_payload(amount: order.total_cents))

      expect(order.reload).to be_paid
      expect(order.payment).to be_present
    end

    it "signale un écart entre le montant encaissé et la commande, sans bloquer" do
      order = party_order
      allow(Rails.logger).to receive(:error)

      deliver(party_event_payload(amount: 999))

      expect(Rails.logger).to have_received(:error).with(/montant encaissé 999/)
      expect(order.reload).to be_paid
    end
  end

  describe 'payment_intent.succeeded' do
    it 'marks the reserved order as paid' do
      event = fabricate_event(type: 'payment_intent.succeeded')
      expect { deliver(event) }.to change { order.reload.status }.from('pending').to('paid')
    end

    it 'records the payment date and a payment record' do
      deliver(fabricate_event(type: 'payment_intent.succeeded'))

      expect(order.reload.read_attribute(:paid_at)).to be_present
      expect(order.payment).to be_present
      expect(order.payment.status).to eq('succeeded')
    end

    it 'never creates an order when none is reserved for the payment intent' do
      Order.where(payment_intent_id: pi_id).destroy_all
      event = fabricate_event(type: 'payment_intent.succeeded')

      expect { deliver(event) }.not_to change(Order, :count)
      expect(response).to have_http_status(:ok)
    end

    it 'enqueues the Stripe fee retrieval for the new payment', :active_job_test do
      expect { deliver(fabricate_event(type: 'payment_intent.succeeded')) }
        .to have_enqueued_job(FetchStripeFeeJob)
    end
  end

  describe 'idempotency on event id' do
    it 'ignores a re-delivered event' do
      event = fabricate_event(type: 'payment_intent.succeeded')
      deliver(event)
      expect(order.reload.status).to eq('paid')

      # Même event.id re-livré → dédup StripeEvent court-circuite.
      expect { deliver(event) }.not_to change { Payment.count }
    end
  end

  # Recharge de portefeuille : le webhook et la page de retour Bancontact
  # créditent tous deux la même recharge (#159).
  describe 'wallet reload (payment_intent.succeeded)' do
    let(:reload_pi_id) { "pi_reload_#{SecureRandom.hex(6)}" }
    let!(:wallet) { create(:wallet, customer: customer, balance_cents: 1000) }

    def fabricate_reload_event(amount: 5000)
      pi = double('Stripe::PaymentIntent', id: reload_pi_id, amount: amount,
                                           metadata: { 'customer_id' => customer.id.to_s, 'type' => 'wallet_reload' })
      double('Stripe::Event', id: "evt_#{SecureRandom.hex(6)}", type: 'payment_intent.succeeded',
                              data: double('event_data', object: pi))
    end

    it 'credits the wallet' do
      expect { deliver(fabricate_reload_event) }
        .to change { wallet.reload.balance_cents }.from(1000).to(6000)
    end

    # Événements distincts (la dédup StripeEvent ne joue pas), même PaymentIntent.
    it 'ne recrédite pas quand le même PaymentIntent revient dans un autre événement' do
      deliver(fabricate_reload_event)

      expect { deliver(fabricate_reload_event) }.not_to change { wallet.reload.balance_cents }
      expect(WalletTransaction.where(stripe_payment_intent_id: reload_pi_id).count).to eq(1)
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'charge.refunded' do
    def fabricate_charge_refunded_event(fully_refunded:)
      charge = double('Stripe::Charge', payment_intent: pi_id, refunded: fully_refunded)
      double('Stripe::Event', id: "evt_#{SecureRandom.hex(6)}", type: 'charge.refunded',
                              data: double('event_data', object: charge))
    end

    before do
      order.update!(status: :ready)
      create(:payment, order: order, status: :succeeded)
    end

    it 'marque le paiement remboursé et annule la commande quand tout est rendu' do
      deliver(fabricate_charge_refunded_event(fully_refunded: true))

      expect(order.payment.reload.status).to eq('refunded')
      expect(order.reload.status).to eq('cancelled')
    end

    it 'ne touche à rien pour un remboursement partiel' do
      deliver(fabricate_charge_refunded_event(fully_refunded: false))

      expect(order.payment.reload.status).to eq('succeeded')
      expect(order.reload.status).to eq('ready')
    end
  end

  describe 'refund failure (charge.refund.updated)' do
    def fabricate_refund_event(status:, failure_reason: 'expired_or_canceled_card')
      refund = double('Stripe::Refund', status: status, payment_intent: pi_id, failure_reason: failure_reason)
      double('Stripe::Event', id: "evt_#{SecureRandom.hex(6)}", type: 'charge.refund.updated',
                              data: double('event_data', object: refund))
    end

    before do
      # La commande a été annulée puis marquée « remboursée » par charge.refunded.
      order.update!(status: :cancelled)
      create(:payment, :refunded, order: order)
      allow(SlackService).to receive(:send_message)
    end

    it 're-marks the payment as collected when the refund fails' do
      deliver(fabricate_refund_event(status: 'failed'))
      expect(order.payment.reload.status).to eq('succeeded')
    end

    it 'keeps the order cancelled and alerts the admin' do
      expect(SlackService).to receive(:send_message).with(/Remboursement Stripe ÉCHOUÉ/)
      deliver(fabricate_refund_event(status: 'failed'))
      expect(order.reload.status).to eq('cancelled')
    end

    it 'ignores a refund update that did not fail' do
      deliver(fabricate_refund_event(status: 'succeeded'))
      expect(order.payment.reload.status).to eq('refunded')
    end
  end
end
