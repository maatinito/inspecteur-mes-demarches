# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable Metrics/BlockLength
RSpec.describe SchemaBuilders::BaserowTarget do
  let(:client) { instance_double(Baserow::StructureClient) }
  let(:target) { described_class.new(client: client) }

  it 'implémente l\'interface SchemaBuilders::Target' do
    expect(described_class.include?(SchemaBuilders::Target)).to be true
  end

  describe '#list_workspaces' do
    it 'délègue au client Baserow' do
      expect(client).to receive(:list_workspaces).and_return([{ 'id' => 1, 'name' => 'WS1' }])
      expect(target.list_workspaces).to eq([{ 'id' => 1, 'name' => 'WS1' }])
    end
  end

  describe '#list_applications' do
    it 'délègue avec le workspace_id et filtre sur le type "database"' do
      expect(client).to receive(:list_applications).with(42).and_return([
                                                                          { 'id' => 10, 'type' => 'database', 'name' => 'BD' },
                                                                          { 'id' => 11, 'type' => 'builder', 'name' => 'UI builder' },
                                                                          { 'id' => 12, 'type' => 'dashboard', 'name' => 'Dashboard' }
                                                                        ])
      result = target.list_applications(42)
      expect(result.map { |a| a['id'] }).to eq([10])
    end
  end

  describe '#list_tables' do
    it 'délègue avec l\'application_id (database_id côté Baserow)' do
      expect(client).to receive(:list_tables).with(10).and_return([{ 'id' => 100, 'name' => 'T1' }])
      expect(target.list_tables(10)).to eq([{ 'id' => 100, 'name' => 'T1' }])
    end
  end

  describe '#create_table' do
    it 'crée la table puis chaque champ' do
      expect(client).to receive(:create_table).with(10, { name: 'Ma table' }).and_return({ 'id' => 100, 'name' => 'Ma table' })
      expect(client).to receive(:create_field).with(100, { name: 'A', type: 'text' })
      expect(client).to receive(:create_field).with(100, { name: 'B', type: 'number' })

      result = target.create_table(10, 'Ma table', [
                                     { name: 'A', type: 'text' },
                                     { name: 'B', type: 'number' }
                                   ])
      expect(result).to eq({ 'id' => 100, 'name' => 'Ma table' })
    end
  end

  describe '#update_fields' do
    it 'met à jour les champs existants et crée les manquants' do
      expect(client).to receive(:get_field_by_name).with(100, 'A').and_return({ 'id' => 1, 'name' => 'A' })
      expect(client).to receive(:update_field).with(1, { name: 'A', type: 'text' })

      expect(client).to receive(:get_field_by_name).with(100, 'B').and_return(nil)
      expect(client).to receive(:create_field).with(100, { name: 'B', type: 'number' })

      target.update_fields(100, [
                             { name: 'A', type: 'text' },
                             { name: 'B', type: 'number' }
                           ])
    end

    it "conserve les options existantes avec leur id et n'ajoute que les nouvelles" do
      existant = { 'id' => 1, 'name' => 'Statut', 'type' => 'single_select',
                   'select_options' => [{ 'id' => 11, 'value' => 'accepte', 'color' => 'green', 'order' => 0 },
                                        { 'id' => 12, 'value' => 'ancienne', 'color' => 'red', 'order' => 1 }] }
      expect(client).to receive(:get_field_by_name).with(100, 'Statut').and_return(existant)
      expect(client).to receive(:update_field).with(1, {
                                                      name: 'Statut', type: 'single_select',
                                                      select_options: [
                                                        { 'id' => 11, 'value' => 'accepte', 'color' => 'green' },
                                                        { 'id' => 12, 'value' => 'ancienne', 'color' => 'red' },
                                                        { value: 'refuse', color: 'blue' }
                                                      ]
                                                    })

      target.update_fields(100, [{ name: 'Statut', type: 'single_select',
                                   select_options: [{ value: 'accepte', color: 'yellow' }, { value: 'refuse', color: 'blue' }] }])
    end

    it "envoie les options telles quelles quand la colonne existante n'en a pas" do
      expect(client).to receive(:get_field_by_name).with(100, 'Motif').and_return({ 'id' => 2, 'name' => 'Motif', 'type' => 'text' })
      champ = { name: 'Motif', type: 'single_select', select_options: [{ value: 'a', color: 'blue' }] }
      expect(client).to receive(:update_field).with(2, champ)

      target.update_fields(100, [champ])
    end
  end

  describe '#table_exists?' do
    it 'retourne true si une table de ce nom existe' do
      expect(client).to receive(:list_tables).with(10).and_return([
                                                                    { 'id' => 100, 'name' => 'Mon Dossier' },
                                                                    { 'id' => 101, 'name' => 'Autre' }
                                                                  ])
      expect(target.table_exists?(10, 'Mon Dossier')).to be true
    end

    it 'retourne true en ignorant la casse' do
      expect(client).to receive(:list_tables).with(10).and_return([{ 'id' => 100, 'name' => 'Dossier' }])
      expect(target.table_exists?(10, 'DOSSIER')).to be true
    end

    it 'retourne false si aucune table ne correspond' do
      expect(client).to receive(:list_tables).with(10).and_return([{ 'id' => 100, 'name' => 'Autre' }])
      expect(target.table_exists?(10, 'Mon Dossier')).to be false
    end

    it 'retourne false en cas d\'erreur API' do
      expect(client).to receive(:list_tables).with(10).and_raise(Baserow::APIError.new({ 'error' => 'fail' }, 500))
      expect(target.table_exists?(10, 'X')).to be false
    end
  end

  describe '#field_exists?' do
    it 'délègue au client' do
      expect(client).to receive(:field_exists?).with(100, 'Dossier').and_return(true)
      expect(target.field_exists?(100, 'Dossier')).to be true
    end

    it 'retourne false quand le client le dit' do
      expect(client).to receive(:field_exists?).with(100, 'Inconnu').and_return(false)
      expect(target.field_exists?(100, 'Inconnu')).to be false
    end
  end

  describe '#vider_table' do
    it 'efface toutes les lignes et rend leur nombre' do
      expect(client).to receive(:list_row_ids).with(100).and_return([4, 5, 6])
      expect(client).to receive(:delete_rows).with(100, [4, 5, 6])

      expect(target.vider_table(100)).to eq(3)
    end

    it 'ne supprime rien sur une table vide' do
      allow(client).to receive(:list_row_ids).with(100).and_return([])
      expect(client).not_to receive(:delete_rows)

      expect(target.vider_table(100)).to eq(0)
    end
  end
end
# rubocop:enable Metrics/BlockLength
