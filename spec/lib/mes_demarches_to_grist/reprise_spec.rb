# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MesDemarchesToGrist::Reprise do
  let(:grist) { { 'doc_id' => 'doc', 'table_id' => 'Demandes' } }
  let(:avec_mapping) do
    { 'grist_sync' => { 'etat_du_dossier' => 'accepte', 'grist' => grist, 'mapping' => { 'Service' => 'Sport' } } }
  end
  let(:sans_mapping) { { 'grist_sync' => { 'grist' => grist } } }
  let(:autre_tache) { { 'baserow_sync' => { 'baserow' => { 'table_id' => 1 } } } }
  let(:when_ok) { [autre_tache, sans_mapping, avec_mapping] }
  let(:dossiers) { [dossier(1), dossier(2)] }
  let(:coordinateur) { instance_double(MesDemarchesToGrist::SyncCoordinator, demarche_number: 3399, sync_dossier: nil) }
  let!(:demarche) { Demarche.create!(id: 3399, libelle: 'Sport', checked_at: Time.zone.parse('2026-12-01')) }

  def dossier(number, supprime: nil)
    double("dossier #{number}", number:, state: 'accepte', date_suppression_par_usager: supprime)
  end

  before do
    allow(VerificationService).to receive(:procedures_for).with(3399).and_return([['sport', { 'when_ok' => when_ok }]])
    allow(DossierActions).to receive(:on_dossiers) { |_demarche, _since, &bloc| dossiers.each(&bloc) }
    allow(MesDemarchesToGrist::SyncCoordinator).to receive(:new).and_return(coordinateur)
    allow(MesDemarchesToBaserow::SyncCoordinator).to receive(:new)
  end

  subject(:reprise) { described_class.new(3399).call }

  it 'ne rejoue que les synchros Grist avec mapping, sur tous les dossiers' do
    expect(reprise).to eq(traites: 2, erreurs: {})
    expect(DossierActions).to have_received(:on_dossiers).with(3399, VerificationService::EPOCH)
    expect(MesDemarchesToGrist::SyncCoordinator).to have_received(:new).once.with(3399, grist, {}, hash_including(:mapping))
    expect(coordinateur).to have_received(:sync_dossier).twice
    expect(MesDemarchesToBaserow::SyncCoordinator).not_to have_received(:new)
  end

  it 'ne touche ni au curseur de la démarche ni aux contrôles' do
    expect { reprise }.not_to(change { [demarche.reload.checked_at, Check.count] })
  end

  it 'continue après un dossier en erreur et le liste' do
    allow(coordinateur).to receive(:sync_dossier).with(dossiers.first).and_raise('panne')

    expect(reprise).to eq(traites: 1, erreurs: { 1 => 'panne' })
  end

  it 'saute un dossier supprimé par son usager' do
    dossiers << dossier(3, supprime: '2026-12-10')

    expect(reprise[:traites]).to eq(2)
  end

  it 'ne compte pas un dossier dont l\'état n\'est pas synchronisé' do
    allow(dossiers.last).to receive(:state).and_return('refuse')

    expect(reprise).to eq(traites: 1, erreurs: {})
  end

  it 'lève quand aucune synchro Grist avec mapping ne concerne la démarche' do
    when_ok.pop

    expect { reprise }.to raise_error(ArgumentError, /3399/)
  end

  it 'lève quand la tâche est mal configurée' do
    avec_mapping['grist_sync']['grist'] = { 'doc_id' => 'doc' }

    expect { reprise }.to raise_error(ArgumentError, /table_id/)
  end
end
