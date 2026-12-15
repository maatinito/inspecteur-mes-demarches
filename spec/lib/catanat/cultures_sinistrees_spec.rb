# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Catanat::CulturesSinistrees do
  let(:controle) do
    described_class.new(champ: 'Culture sinistrée', bloc_indemnisation: 'Cultures indemnisées',
                        champ_souscrit: "N° du dossier d'inscription CATANAT.Cultures par famille")
  end
  let(:demarche) { double('Demarche', instructeur: 'instructeur') }

  def column(name, value)
    double('Column', id: Base64.encode64("Column-type_de_champ/200274-$.referentiel.data.row.#{name}"), string_value: value)
  end

  def culture(nom, famille, surface, bio: false, degats: nil)
    double('Row', champs: [
             double('Champ', label: 'Culture', __typename: 'DropDownListChamp', string_value: nom,
                             columns: [column('culture', nom), column('famille', famille)]),
             double('Champ', label: 'Culture bio ?', __typename: 'YesNoChamp', checked: bio),
             double('Champ', label: 'Surface détruite (m²)', __typename: 'IntegerNumberChamp', int_value: surface),
             double('Champ', label: 'Description des dégâts', __typename: 'TextChamp', value: degats)
           ])
  end

  def souscrit(famille, cultures)
    double('Row', champs: { 'Famille' => famille, 'Cultures' => cultures }.map { |label, value| double('Champ', label:, __typename: 'TextChamp', value:) })
  end

  def ligne
    double('Row', champs: [*described_class::COLONNES, *described_class::RETENUS].map do |label|
      entier = described_class::RETENUS.include?(label) || label.start_with?('m² déclarés')
      double('Champ', id: SecureRandom.hex(4), label:, __typename: entier ? 'IntegerNumberChamp' : 'TextChamp', value: nil, int_value: nil)
    end)
  end

  let(:maraichage) { 'Cultures maraîchères et horticoles' }
  let(:source) do
    double('Bloc', label: 'Culture sinistrée', __typename: 'RepetitionChamp', rows: [
             culture('tomate', maraichage, 1000, bio: true, degats: 'plants couchés'),
             culture('patate', maraichage, 1500, degats: "tubercules pourris,\n champ inondé"),
             culture('vanille', 'Vanille', 100),
             culture('concombre', maraichage, 800, bio: true),
             culture('tomate', maraichage, 200, bio: true, degats: 'fruits tombés')
           ])
  end
  let(:souscrits) do
    [souscrit(maraichage, 'tomate (2500 m² bio), pépinière maraichère, aromatique (1500 m² non bio), patate (1000 m²)'),
     souscrit('Cocotiers', 'cocotier (10000 m² non bio)')]
  end
  let(:inscription) { double('Dossier', champs: [], annotations: [double('Bloc', label: 'Cultures par famille', __typename: 'RepetitionChamp', rows: souscrits)]) }
  let(:lien) { double('Champ', label: "N° du dossier d'inscription CATANAT", __typename: 'DossierLinkChamp', dossier: inscription) }
  let(:rows) { Array.new(3) { ligne } }
  let(:indemnisation) { double('Bloc', label: 'Cultures indemnisées', rows:) }
  let(:dossier) do
    double('Dossier', id: 'D1', number: 1, state: 'en_construction', champs: [source, lien], annotations: [indemnisation])
  end

  before do
    allow(SetAnnotationValue).to receive(:allocate_blocks).and_return(indemnisation)
    allow(SetAnnotationValue).to receive(:raw_set_value)
    allow(SetAnnotationValue).to receive(:set_value).and_return(true)
    controle.process(demarche, dossier)
  end

  def ecrit?(ligne, label, valeur)
    champ = rows[ligne].champs.find { it.label == label }
    expect(SetAnnotationValue).to have_received(:raw_set_value).with('D1', 'instructeur', champ.id, valeur)
  end

  it 'writes one row per damaged family, in order of appearance' do
    expect(SetAnnotationValue).to have_received(:allocate_blocks).with(dossier, 'instructeur', 'Cultures indemnisées', 2)
    ecrit?(0, 'Famille de cultures', maraichage)
    ecrit?(1, 'Famille de cultures', 'Vanille')
    expect(controle.dossier_updated?).to be true
  end

  it 'sums up the subscription, lists the declared cultures by mode, bio first, then the damage described by the user' do
    ecrit?(0, 'Souscrit et déclaré Cultures', <<~TEXTE.chomp)
      **** Souscrit : ****
       - 5000 m² au total, dont 2500 m² en bio
      **** Endommagé : ****
       - Bio (2000 m²) : tomate (1200 m²), concombre (800 m²)
       - Non bio (1500 m²) : patate (1500 m²)
       - Dégâts tomate : plants couchés ; fruits tombés
       - Dégâts patate : tubercules pourris, champ inondé
    TEXTE
  end

  it 'writes the declared surfaces of the family, non organic then organic' do
    ecrit?(0, 'm² déclarés non bio', 1500)
    ecrit?(0, 'm² déclarés bio', 2000)
    ecrit?(1, 'm² déclarés non bio', 100)
    ecrit?(1, 'm² déclarés bio', 0)
  end

  it 'says so when the family was not subscribed' do
    ecrit?(1, 'Souscrit et déclaré Cultures', <<~TEXTE.chomp)
      **** Souscrit : ****
       - aucune culture de cette famille
      **** Endommagé : ****
       - Non bio (100 m²) : vanille (100 m²)
    TEXTE
  end

  context 'with an old subscription, without surfaces' do
    let(:souscrits) { [souscrit('Vanille', 'vanille, vanille de tahiti')] }

    it 'shows the subscribed cultures as they are' do
      ecrit?(1, 'Souscrit et déclaré Cultures', start_with("**** Souscrit : ****\n - vanille, vanille de tahiti\n**** Endommagé : ****\n"))
    end
  end

  it 'never writes the surfaces kept by the instructor' do
    ids = rows.flat_map(&:champs).select { described_class::RETENUS.include?(it.label) }.map(&:id)
    expect(SetAnnotationValue).not_to have_received(:raw_set_value).with(anything, anything, satisfy { ids.include?(it) }, anything)
  end
end

RSpec.describe Catanat::CulturesSinistrees, 'family of a culture' do
  let(:controle) { described_class.new(champ: 'Culture sinistrée', bloc_indemnisation: 'Cultures indemnisées') }

  before { controle.dossier = double('Dossier', number: 1) }

  it 'maps a family spelled differently to the option of the list' do
    familles = ['Bananiers/fei', 'Vanille']
    expect(["Bananiers/fe'i", 'Inconnue'].map { controle.send(:option_equivalente, it, familles) }).to eq(%w[Bananiers/fei Inconnue])
  end

  it 'warns and leaves the family empty when the referentiel column cannot be found' do
    allow(Rails.logger).to receive(:warn)
    champ = double('Champ', string_value: 'tomate', columns: [double('Column', id: Base64.encode64('autre-format'), string_value: 'Vanille')])
    expect(controle.send(:famille, champ)).to eq('')
    expect(Rails.logger).to have_received(:warn).with(/colonne « famille » introuvable/)
  end
end
