# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Numeroter do
  let(:demarche) { instance_double(Demarche, id: 2844, instructeur: 'instructeur') }
  let(:task) { described_class.new(champ: 'Carte professionnelle', annee: 'Début de validité') }
  let(:carte) { double('carte', id: 'Q2hhbXAtMTg4', string_value: valeur_carte) }
  let(:debut) { double('debut', id: 'Q2hhbXAtMTkx', date_value: date_debut) }
  let(:valeur_carte) { nil }
  let(:date_debut) { '2026-03-02' }
  let(:dossier) { double('dossier', number: 700_001, state: 'en_instruction') }

  def noeud(number, numero, date)
    double("dossier #{number}", number: number,
                                numero: [double(string_value: numero)],
                                annee: [double(date_value: date)])
  end

  def page(noeuds, suivante: nil)
    dossiers = double(nodes: noeuds, page_info: double(has_next_page: suivante.present?, end_cursor: suivante))
    double(errors: [], data: double(demarche: double(dossiers: dossiers)))
  end

  before do
    allow(task).to receive(:annotations).with('Carte professionnelle', warn_if_empty: false).and_return([carte])
    allow(task).to receive(:annotations).with('Début de validité', warn_if_empty: false).and_return([debut])
    allow(SetAnnotationValue).to receive(:set_value).and_return(true)
    allow(MesDemarches).to receive(:query).and_return(
      page([noeud(1, '012', '2026-01-10'), noeud(2, '380', '2025-12-30'), noeud(3, 'DEROG-900', '2026-02-01'), noeud(4, '41', '2026-02-03')])
    )
  end

  it "attribue le numéro qui suit le plus haut de l'année" do
    expect(SetAnnotationValue).to receive(:set_value).with(dossier, 'instructeur', 'Carte professionnelle', 42)
    task.process(demarche, dossier)
  end

  it "ne relit Mes-Démarches qu'une fois par passage et incrémente ensuite" do
    autre = double('dossier', number: 700_002, state: 'en_instruction')
    expect(MesDemarches).to receive(:query).once
    expect(SetAnnotationValue).to receive(:set_value).with(dossier, 'instructeur', 'Carte professionnelle', 42).ordered
    expect(SetAnnotationValue).to receive(:set_value).with(autre, 'instructeur', 'Carte professionnelle', 43).ordered
    task.process(demarche, dossier)
    task.process(demarche, autre)
  end

  it 'parcourt toutes les pages' do
    allow(MesDemarches).to receive(:query).and_return(page([noeud(1, '5', '2026-01-10')], suivante: 'c1'), page([noeud(2, '9', '2026-01-11')]))
    expect(SetAnnotationValue).to receive(:set_value).with(dossier, 'instructeur', 'Carte professionnelle', 10)
    task.process(demarche, dossier)
  end

  it "commence à 1 quand l'année n'a encore aucun numéro" do
    allow(MesDemarches).to receive(:query).and_return(page([noeud(2, '380', '2025-12-30')]))
    expect(SetAnnotationValue).to receive(:set_value).with(dossier, 'instructeur', 'Carte professionnelle', 1)
    task.process(demarche, dossier)
  end

  context 'quand le numéro est déjà attribué' do
    let(:valeur_carte) { '017' }

    it "ne fait rien et n'interroge pas Mes-Démarches" do
      expect(MesDemarches).not_to receive(:query)
      expect(SetAnnotationValue).not_to receive(:set_value)
      task.process(demarche, dossier)
    end
  end

  context "quand la date qui donne l'année est vide" do
    let(:date_debut) { nil }

    it 'ne fait rien' do
      expect(MesDemarches).not_to receive(:query)
      expect(SetAnnotationValue).not_to receive(:set_value)
      task.process(demarche, dossier)
    end
  end

  it "n'avance pas le compteur si l'écriture échoue" do
    allow(SetAnnotationValue).to receive(:set_value).and_return(false, true)
    autre = double('dossier', number: 700_002, state: 'en_instruction')
    task.process(demarche, dossier)
    expect(SetAnnotationValue).to receive(:set_value).with(autre, 'instructeur', 'Carte professionnelle', 42)
    task.process(demarche, autre)
  end

  it 'exige champ et annee' do
    expect(described_class.new(champ: 'Carte professionnelle')).not_to be_valid
  end
end
