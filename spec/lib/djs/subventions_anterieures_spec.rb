# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable Metrics/BlockLength
RSpec.describe Djs::SubventionsAnterieures do
  let(:controle) do
    described_class.new('bloc_destination' => 'Subventions DJS antérieures', 'etat_du_dossier' => %w[en_construction en_instruction],
                        'baserow' => { 'table_id' => 860, 'token_config' => 'DJS' })
  end
  let(:demarche) { double('Demarche', instructeur: 'instructeur') }
  let(:date_depot) { '2026-12-22T09:00:00-10:00' }
  let(:state) { 'en_construction' }
  let(:demandeur) { double('PersonneMorale', siret: 'C24102001') }
  let(:dossier) { double('Dossier', id: 'D1', number: 1, state:, date_depot:, demandeur:) }
  let(:rows) { Array.new(3) { row } }
  let(:bloc) { double('Bloc', rows:) }
  let(:table) { instance_double(Baserow::Table) }
  let(:suite) { nil }
  let(:subventions) do
    [subvention(2026, 'fonctionnement', 1_000_000), subvention(2026, 'fonctionnement', 500_000, statut: 'en_instruction'),
     subvention(2025, 'investissement', 876_161), subvention(2024, 'Fonctionnement', 250_000),
     subvention(2023, 'fonctionnement', 9_999_999)]
  end
  let(:ecritures) { [] }

  def row(annee = nil, fonctionnement = nil, investissement = nil)
    double('Row', champs: [['Année', annee], ['Fonctionnement', fonctionnement], ['Investissement', investissement]].map do |label, value|
      double('Champ', id: "#{label}-#{SecureRandom.hex(4)}", label:, __typename: 'IntegerNumberChamp', int_value: value)
    end)
  end

  def subvention(annee, type, montant, statut: 'accepte', numero: 'C24102001')
    { 'Année' => annee.to_s, 'Type de subvention' => { 'value' => type }, 'Montant accordé' => montant&.to_s,
      'Statut' => statut && { 'value' => statut }, 'Numéro TAHITI' => numero }
  end

  # Valeurs écrites, une liste par ligne du bloc
  def tableau
    rows.map { |r| r.champs.map { |c| ecritures.to_h[c.id] } }
  end

  before do
    allow(Baserow::Config).to receive(:table).with(860, 'DJS', 'Subventions').and_return(table)
    allow(table).to receive(:list_rows) { { 'results' => subventions, 'next' => suite } }
    allow(SetAnnotationValue).to receive(:allocate_blocks).and_return(bloc)
    allow(SetAnnotationValue).to receive(:raw_set_value) { |_dossier, _instructeur, id, valeur| ecritures << [id, valeur] }
  end

  it 'declares its parameters' do
    expect(controle).to be_valid
  end

  it 'writes the three years before the campaign, split by type' do
    controle.process(demarche, dossier)
    expect(SetAnnotationValue).to have_received(:allocate_blocks).with(dossier, 'instructeur', 'Subventions DJS antérieures', 3)
    expect(tableau).to eq([[2026, 1_500_000, 0], [2025, 0, 876_161], [2024, 250_000, 0]])
    expect(controle).to be_dossier_updated
  end

  it 'searches the association on the first six characters of its number' do
    controle.process(demarche, dossier)
    expect(table).to have_received(:list_rows) do |params|
      expect(JSON.parse(params['filters'])['filters']).to eq([{ 'field' => 'Numéro TAHITI', 'type' => 'contains', 'value' => 'C24102' }])
    end
  end

  context 'when some rows must not be counted' do
    let(:subventions) do
      [subvention(2026, 'fonctionnement', 100), subvention(2026, 'fonctionnement', 200, statut: 'sans_suite'),
       subvention(2026, 'fonctionnement', 400, statut: 'refuse'), subvention(2026, 'fonctionnement', 800, numero: '1C2410200'),
       subvention(2026, 'fonctionnement', nil), subvention(2026, 'fonctionnement', 1600, numero: 'C24102002')]
    end

    it 'ignores closed rows and other associations, but keeps every establishment' do
      controle.process(demarche, dossier)
      expect(tableau.first).to eq([2026, 1700, 0])
    end
  end

  context 'when the association never received anything' do
    let(:subventions) { [] }

    it 'writes zeros' do
      controle.process(demarche, dossier)
      expect(tableau).to eq([[2026, 0, 0], [2025, 0, 0], [2024, 0, 0]])
    end
  end

  # 31 août 23 h à Tahiti = 1er septembre en UTC : la campagne reste 2026
  { '2026-08-31T23:00:00-10:00' => 2025, '2026-09-01T09:00:00Z' => 2025, '2026-09-01T00:00:00-10:00' => 2026 }.each do |date, premiere|
    context "when the file was submitted on #{date}" do
      let(:date_depot) { date }

      it "starts from #{premiere}" do
        controle.process(demarche, dossier)
        expect(tableau.map(&:first)).to eq([premiere, premiere - 1, premiere - 2])
      end
    end
  end

  context 'when the block is already up to date' do
    let(:rows) { [row('2026', '1500000', '0'), row('2025', '0', '876161'), row('2024', '250000', '0')] }

    it 'writes nothing' do
      controle.process(demarche, dossier)
      expect(ecritures).to be_empty
      expect(controle).not_to be_dossier_updated
    end
  end

  context 'when Baserow has more rows than a page' do
    let(:suite) { 'https://baserow/page2' }

    it 'fails instead of writing partial totals' do
      expect { controle.process(demarche, dossier) }.to raise_error(/Plus de 200 subventions/)
      expect(ecritures).to be_empty
    end
  end

  context 'when the file is closed' do
    let(:state) { 'accepte' }

    it 'does nothing' do
      controle.process(demarche, dossier)
      expect(table).not_to have_received(:list_rows)
    end
  end

  context 'when the applicant has no TAHITI number' do
    let(:demandeur) { double('PersonnePhysique') }

    it 'does nothing' do
      controle.process(demarche, dossier)
      expect(table).not_to have_received(:list_rows)
    end
  end
end
# rubocop:enable Metrics/BlockLength
