# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Catanat::ElevagesSinistres do
  let(:params) do
    { champ: 'Élevage sinistré', bloc_destination: 'Élevages indemnisés', champ_souscrit: "N° du dossier d'inscription CATANAT.Elevage" }
  end
  let(:controle) { described_class.new(params) }
  let(:demarche) { double('Demarche', instructeur: 'instructeur') }
  let(:chevres) { 'Chèvres bouclées' }

  def perte(type, nombre, bio: false, observations: nil)
    double('Row', champs: [
             double('Champ', label: "Type d'élevage", __typename: 'DropDownListChamp', string_value: type, value: type),
             double('Champ', label: 'Élevage bio ?', __typename: 'YesNoChamp', checked: bio),
             double('Champ', label: "Nombre d'animaux perdus", __typename: 'IntegerNumberChamp', int_value: nombre),
             double('Champ', label: 'Observations', __typename: 'TextChamp', value: observations)
           ])
  end

  # ligne du bloc « Elevage » de l'inscription (3335) : apostrophe typographique
  def souscrit(type, effectif, bio: false)
    double('Row', champs: [
             double('Champ', label: 'Type d’élevage', __typename: 'TextChamp', value: type),
             double('Champ', label: 'Effectif', __typename: 'TextChamp', value: effectif.to_s),
             double('Champ', label: 'Bio', __typename: 'CheckboxChamp', checked: bio)
           ])
  end

  let(:pertes) do
    [perte(chevres, 10, bio: true, observations: 'enclos emporté'), perte('Bovins reproducteurs', 2), perte(chevres, 5, observations: ' noyées ')]
  end
  let(:source) { double('Bloc', label: 'Élevage sinistré', __typename: 'RepetitionChamp', rows: pertes) }
  let(:souscrits) { [souscrit(chevres, 120, bio: true), souscrit('Chevres bouclees', 34, bio: true), souscrit('Porcs reproducteurs', 18)] }
  let(:inscription) { double('Dossier', champs: [], annotations: [double('Bloc', label: 'Elevage', __typename: 'RepetitionChamp', rows: souscrits)]) }
  let(:lien) { double('Champ', label: "N° du dossier d'inscription CATANAT", __typename: 'DossierLinkChamp', dossier: inscription) }
  let(:rows) do
    Array.new(2) do
      double('Row', champs: [*described_class::COLONNES, *described_class::RETENUS].map do |label|
        entier = described_class::RETENUS.include?(label) || label.start_with?('Animaux déclarés')
        double('Champ', id: SecureRandom.hex(4), label:, __typename: entier ? 'IntegerNumberChamp' : 'TextChamp', value: nil, int_value: nil)
      end)
    end
  end
  let(:bloc) { double('Bloc', label: 'Élevages indemnisés', rows:) }
  let(:dossier) { double('Dossier', id: 'D1', number: 1, state: 'en_construction', champs: [source, lien], annotations: [bloc]) }

  before do
    allow(SetAnnotationValue).to receive(:allocate_blocks).and_return(bloc)
    allow(SetAnnotationValue).to receive(:raw_set_value)
    controle.dossier = dossier
    controle.process(demarche, dossier)
  end

  def ecrit?(ligne, label, valeur)
    champ = rows[ligne].champs.find { it.label == label }
    expect(SetAnnotationValue).to have_received(:raw_set_value).with('D1', 'instructeur', champ.id, valeur)
  end

  it 'writes one row per type of animal' do
    expect(SetAnnotationValue).to have_received(:allocate_blocks).with(dossier, 'instructeur', 'Élevages indemnisés', 2)
    ecrit?(0, "Catégorie d'animaux", chevres)
    ecrit?(1, "Catégorie d'animaux", 'Bovins reproducteurs')
  end

  it 'sums up the subscribed animals of the type, however spelled, then the damaged ones by mode, bio first, and the observations of the user' do
    ecrit?(0, 'Souscrit et déclaré Élevage', <<~TEXTE.chomp)
      **** Souscrit : ****
       - 154 animaux, dont 154 en bio
      **** Endommagé : ****
       - Bio : 10 animaux
       - Non bio : 5 animaux
       - Observations : enclos emporté ; noyées
    TEXTE
  end

  it 'writes the declared animals of the type, non organic then organic' do
    ecrit?(0, 'Animaux déclarés non bio', 5)
    ecrit?(0, 'Animaux déclarés bio', 10)
    ecrit?(1, 'Animaux déclarés non bio', 2)
    ecrit?(1, 'Animaux déclarés bio', 0)
  end

  it 'says so when the type was not subscribed' do
    ecrit?(1, 'Souscrit et déclaré Élevage', "**** Souscrit : ****\n - aucun élevage de ce type\n**** Endommagé : ****\n - Non bio : 2 animaux")
  end

  context 'with a single animal' do
    let(:pertes) { [perte('Porcs reproducteurs', 1)] }

    it 'writes animal in the singular' do
      ecrit?(0, 'Souscrit et déclaré Élevage', "**** Souscrit : ****\n - 18 animaux, dont 0 en bio\n**** Endommagé : ****\n - Non bio : 1 animal")
    end
  end

  context 'without champ_souscrit' do
    let(:params) { { champ: 'Élevage sinistré', bloc_destination: 'Élevages indemnisés' } }

    it 'shows nothing subscribed' do
      ecrit?(0, 'Souscrit et déclaré Élevage', start_with("**** Souscrit : ****\n - aucun élevage de ce type\n"))
    end
  end

  it 'never writes the animals kept by the instructor' do
    ids = rows.flat_map(&:champs).select { described_class::RETENUS.include?(it.label) }.map(&:id)
    expect(SetAnnotationValue).not_to have_received(:raw_set_value).with(anything, anything, satisfy { ids.include?(it) }, anything)
  end
end
