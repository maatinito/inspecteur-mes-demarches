# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Catanat::EquipementsSinistres do # rubocop:disable Metrics/BlockLength
  let(:controle) do
    described_class.new(bloc_destination: 'Équipements et bâtiments indemnisés',
                        champs_source: { 'Moyen matériel endommagé': '{Matériel agricole}{ (;Référence et caractéristique;)}',
                                         'Bâtiment ou structure endommagé': '{Type de bâtiments}' },
                        souscrits: { "N° du dossier d'inscription CATANAT.Moyens matériels (copie)":
                                       '{Matériel agricole disponible}{ – valeur à neuf ;Valeur à neuf; F}' })
  end
  let(:demarche) { double('Demarche', instructeur: 'instructeur') }
  let(:montant) { 'Montant du devis / facture de réparation ou remplacement (F)' }
  let(:serres) { 'Serres films plastique et ombrières' }
  let(:irrigation) { "Matériels d'irrigation" }

  def element(categorie, montant_devis, **textes)
    double('Row', champs: [
             double('Champ', label: 'Catégorie', __typename: 'DropDownListChamp', string_value: categorie, value: categorie),
             *textes.map { |label, value| double('Champ', label: label.to_s, __typename: 'TextChamp', value:) },
             double('Champ', label: montant, __typename: 'IntegerNumberChamp', int_value: montant_devis)
           ])
  end

  let(:materiels) do
    double('Bloc', label: 'Moyen matériel endommagé', __typename: 'RepetitionChamp', rows: [
             element(irrigation, 100_000, 'Matériel agricole': 'pompe', 'Référence et caractéristique': 'P2',
                                          'Description des dégâts': "moteur noyé,\nà remplacer"),
             element(irrigation, 50_000, 'Matériel agricole': 'tuyaux', 'Référence et caractéristique': nil)
           ])
  end
  let(:batiments) do
    double('Bloc', label: 'Bâtiment ou structure endommagé', __typename: 'RepetitionChamp', rows: [
             element(serres, 800_000, 'Type de bâtiments': 'serre tunnel')
           ])
  end
  let(:inscription) do
    double('Dossier', champs: [], annotations: [
             double('Bloc', label: 'Moyens matériels (copie)', __typename: 'RepetitionChamp', rows: [
                      element(irrigation, 0, 'Matériel agricole disponible': 'pompe / P1 (2010)', 'Valeur à neuf': '300000'),
                      element('Tracteurs et engins lourds (hors véhicule de transport)', 0, 'Matériel agricole disponible': 'tracteur'),
                      element(irrigation, 0, 'Matériel agricole disponible': 'goutte à goutte', 'Valeur à neuf': nil)
                    ])
           ])
  end
  let(:lien) { double('Champ', label: "N° du dossier d'inscription CATANAT", __typename: 'DossierLinkChamp', dossier: inscription) }
  # ligne du bloc d'annotations, avec ce qu'elle contient déjà (catégorie, montant retenu par l'instructeur)
  def ligne(categorie = nil, retenu = nil)
    double('Row', champs: [*described_class::COLONNES, described_class::RETENUS.first].map do |label|
      retenu_label = label == described_class::RETENUS.first
      double('Champ', id: SecureRandom.hex(4), label:, __typename: retenu_label ? 'IntegerNumberChamp' : 'TextChamp',
                      value: label == "Catégorie d'équipement" ? categorie : nil, int_value: retenu_label ? retenu : nil)
    end)
  end
  let(:rows) { Array.new(3) { ligne } }
  let(:bloc) { double('Bloc', label: 'Équipements et bâtiments indemnisés', rows:) }
  let(:dossier) do
    double('Dossier', id: 'D1', number: 1, state: 'en_construction', champs: [materiels, batiments, lien], annotations: [bloc])
  end

  before do
    allow(SetAnnotationValue).to receive(:allocate_blocks).and_return(bloc)
    allow(SetAnnotationValue).to receive(:raw_set_value)
    allow(Rails.logger).to receive(:warn)
    controle.dossier = dossier
    controle.process(demarche, dossier)
  end

  def ecrit?(ligne, label, valeur)
    champ = rows[ligne].champs.find { it.label == label }
    expect(SetAnnotationValue).to have_received(:raw_set_value).with('D1', 'instructeur', champ.id, valeur)
  end

  it 'writes one row per damaged category with the sum of the quotes' do
    expect(SetAnnotationValue).to have_received(:allocate_blocks).with(dossier, 'instructeur', 'Équipements et bâtiments indemnisés', 2)
    ecrit?(0, "Catégorie d'équipement", irrigation)
    ecrit?(0, 'Montant déclaré (F)', '150000')
    ecrit?(1, "Catégorie d'équipement", serres)
    ecrit?(1, 'Montant déclaré (F)', '800000')
  end

  it 'puts the subscribed elements of the category next to the declared ones, with their quote and the damage described by the user' do
    ecrit?(0, 'Souscrit et déclaré Équipements et bâtiments', <<~TEXTE.chomp)
      **** Souscrit : ****
       - pompe / P1 (2010) – valeur à neuf 300000 F
       - goutte à goutte
      **** Endommagé : ****
       - pompe (P2) – devis 100000 F
         Dégâts : moteur noyé, à remplacer
       - tuyaux – devis 50000 F
    TEXTE
  end

  it 'says so when nothing of the category was subscribed' do
    ecrit?(1, 'Souscrit et déclaré Équipements et bâtiments', <<~TEXTE.chomp)
      **** Souscrit : ****
       - aucun élément de cette catégorie
      **** Endommagé : ****
       - serre tunnel – devis 800000 F
    TEXTE
  end

  context 'when the category of a row changes' do
    let(:travaux) { "Travaux d'aménagements (pistes à refaire, caniveaux, nettoyage parcelle)" }
    let(:rows) { [ligne(travaux, 120_000), ligne(serres, 500_000), ligne] }

    it "clears the instructor's amount entered for the previous category, and warns" do
      ecrit?(0, 'Montant retenu (F)', 0)
      expect(Rails.logger).to have_received(:warn).with(/passe de « Travaux d'aménagements.* à « Matériels d'irrigation » .*\(Montant retenu \(F\)\)/)
    end

    it "keeps the instructor's amount when the category is unchanged" do
      retenu = rows[1].champs.find { it.label == 'Montant retenu (F)' }
      expect(SetAnnotationValue).not_to have_received(:raw_set_value).with(anything, anything, retenu.id, anything)
    end
  end

  it 'never writes the amount kept by the instructor' do
    ids = rows.flat_map(&:champs).select { it.label == described_class::RETENUS.first }.map(&:id)
    expect(SetAnnotationValue).not_to have_received(:raw_set_value).with(anything, anything, satisfy { ids.include?(it) }, anything)
  end
end
