# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GristSync do
  describe 'parameter validation' do
    let(:base_params) do
      {
        grist: { 'doc_id' => 'aBC123xYz', 'table_id' => 'Dossiers' },
        options: { 'continuer_si_erreur' => true }
      }
    end

    context 'when doc_id is missing' do
      it 'adds an error' do
        params = base_params.merge(grist: { 'table_id' => 'Dossiers' })
        checker = described_class.new(params)
        expect(checker.errors).to include("Configuration 'grist.doc_id' manquante sur grist_sync")
      end
    end

    context 'when table_id is missing' do
      it 'adds an error' do
        params = base_params.merge(grist: { 'doc_id' => 'aBC123xYz' })
        checker = described_class.new(params)
        expect(checker.errors).to include("Configuration 'grist.table_id' manquante sur grist_sync")
      end
    end

    context 'when include_repetable_blocks is true but blocks config is invalid' do
      it 'adds an error when repetable_blocks is nil' do
        params = base_params.merge(options: { 'include_repetable_blocks' => true })
        checker = described_class.new(params)
        expect(checker.errors).to include("Configuration 'options.repetable_blocks' invalide ou vide sur grist_sync")
      end

      it 'adds an error when repetable_blocks is empty' do
        params = base_params.merge(options: { 'include_repetable_blocks' => true, 'repetable_blocks' => [] })
        checker = described_class.new(params)
        expect(checker.errors).to include("Configuration 'options.repetable_blocks' invalide ou vide sur grist_sync")
      end
    end

    context 'when all params are valid' do
      it 'has no grist-specific errors' do
        checker = described_class.new(base_params)
        grist_errors = checker.errors.select { |e| e.include?('grist_sync') }
        expect(grist_errors).to be_empty
      end
    end
  end

  describe '#required_fields' do
    it 'includes :grist' do
      checker = described_class.new(grist: { 'doc_id' => 'x', 'table_id' => 'y' })
      expect(checker.required_fields).to include(:grist)
    end
  end

  describe '#authorized_fields' do
    it 'includes :options' do
      checker = described_class.new(grist: { 'doc_id' => 'x', 'table_id' => 'y' })
      expect(checker.authorized_fields).to include(:options, :mapping)
    end
  end

  describe 'configuration du mapping' do
    let(:grist) { { 'doc_id' => 'x', 'table_id' => 'y' } }

    def coordonner(checker)
      coordinateur = instance_double(MesDemarchesToGrist::SyncCoordinator, demarche_number: 999, sync_dossier: true)
      arguments = nil
      allow(MesDemarchesToGrist::SyncCoordinator).to receive(:new) do |*args, **kwargs|
        arguments = [args, kwargs]
        coordinateur
      end
      allow(checker).to receive(:must_check?).and_return(true)
      checker.process(double('Demarche', id: 999), double('Dossier', number: 1))
      arguments
    end

    it 'refuse un mapping qui n\'est pas une table' do
      expect(described_class.new(grist:, mapping: 'x').errors).to include(a_string_starting_with('grist_sync : '))
    end

    it 'refuse un mapping vide, qui reviendrait à l\'appariement par libellé' do
      expect(described_class.new(grist:, mapping: {}).errors).to include(/vide/)
    end

    it 'accepte stable_id et constante' do
      expect(described_class.new(grist:, mapping: { 'A' => 1, 'B' => 'DIREN' }).errors).to be_empty
    end

    it 'transmet le mapping et un gabarit instancié par la tâche au coordinateur' do
      args, kwargs = coordonner(described_class.new(grist:, mapping: { 'Service' => 'DIREN' }))

      expect(args).to eq([999, grist, {}])
      expect(kwargs[:mapping]).to eq('Service' => 'DIREN')
      expect(kwargs[:gabarit].call('DIREN')).to eq('DIREN')
    end

    it 'ne transmet rien sans mapping' do
      expect(coordonner(described_class.new(grist:))).to eq([[999, grist, {}], {}])
    end

    it 'sait dire si elle porte un mapping' do
      expect(described_class.new(grist:, mapping: { 'A' => 1 })).to be_mapping
      expect(described_class.new(grist:)).not_to be_mapping
    end
  end
end
