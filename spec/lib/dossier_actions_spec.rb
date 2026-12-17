# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DossierActions do
  describe '.on_deleted_dossiers' do
    let(:since) { Time.zone.parse('2026-11-01 08:00') }

    def page(numbers, end_cursor: nil, has_next: false)
      connexion = double('connexion',
                         nodes: numbers.map { |n| double('node', number: n) },
                         page_info: double('page_info', end_cursor:, has_next_page: has_next))
      double('response', data: double('data', demarche: double('demarche',
                                                               pending_deleted_dossiers: connexion,
                                                               deleted_dossiers: connexion)))
    end

    it 'rend une seule fois un numéro présent dans les deux flux' do
      allow(MesDemarches).to receive(:query) do |requete, variables:|
        if requete.equal?(MesDemarches::Queries::DossiersEnCorbeille)
          page([12, 13])
        else
          variables[:cursor].nil? ? page([13], end_cursor: 'p2', has_next: true) : page([14])
        end
      end

      expect { |b| described_class.on_deleted_dossiers(3604, since, &b) }.to yield_successive_args(12, 13, 14)
      expect(MesDemarches).to have_received(:query)
        .with(MesDemarches::Queries::DossiersSupprimes,
              variables: { demarche: 3604, since: since.iso8601, cursor: 'p2' })
    end

    it 'lève quand la démarche est introuvable' do
      allow(MesDemarches).to receive(:query)
        .and_return(double('response', data: nil, errors: { 'a' => 'introuvable' }))

      expect { described_class.on_deleted_dossiers(1, since) { nil } }.to raise_error(StandardError, /introuvable/)
    end
  end

  describe '.on_dossiers' do
    # API simulée : `total` dossiers, délai dépassé au-delà de `capacite` dossiers par page.
    # Les dossiers non rendus à temps sont nil, comme le fait Mes-Démarches.
    def simuler_api(total:, capacite:, erreur: 'Timeout on File.contentType')
      tailles = []
      allow(MesDemarches).to receive(:query) do |_requete, variables:|
        debut = variables[:cursor].to_i
        taille = variables[:first] || 100
        tailles << taille
        numeros = ((debut + 1)..[debut + taille, total].min).to_a
        coupe = numeros.size > capacite
        noeuds = numeros.each_with_index.map { |n, i| coupe && i >= capacite ? nil : double("dossier #{n}", number: n, present?: true) }
        page = double(has_next_page: numeros.last < total, end_cursor: numeros.last.to_s)
        double(data: double(demarche: double(dossiers: double(nodes: noeuds, page_info: page))),
               original_hash: coupe ? { 'errors' => [{ 'message' => erreur }] } : {})
      end
      tailles
    end

    def numeros
      [].tap { |vus| described_class.on_dossiers(3399, Time.zone.parse('2000-01-01')) { |d| vus << d.number } }
    end

    it 'rend tous les dossiers, une seule fois, quand l\'API coupe une page trop lourde' do
      tailles = simuler_api(total: 110, capacite: 35)

      expect(numeros).to eq((1..110).to_a)
      expect(tailles).to eq([100, 50, 25, 25, 25, 25, 25])
    end

    it 'garde la taille de page par défaut sans coupure' do
      tailles = simuler_api(total: 110, capacite: 100)

      expect(numeros.size).to eq(110)
      expect(tailles).to eq([100, 100])
    end

    it 'signale un dossier illisible même seul, et continue' do
      simuler_api(total: 2, capacite: 0)
      allow(Rails.logger).to receive(:error)

      expect(numeros).to eq([])
      expect(Rails.logger).to have_received(:error).with(/3399.*délai/).twice
    end

    it 'ne redemande pas la page pour un dossier nul sans dépassement de délai' do
      tailles = simuler_api(total: 3, capacite: 2, erreur: 'Not authorized')

      expect(numeros).to eq([1, 2])
      expect(tailles).to eq([100])
    end
  end
end
