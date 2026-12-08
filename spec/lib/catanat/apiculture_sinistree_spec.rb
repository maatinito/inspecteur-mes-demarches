# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Catanat::ApicultureSinistree do
  let(:controle) { described_class.new(champ_destination: 'Souscrit et déclaré Apiculture') }
  let(:demarche) { double('Demarche', instructeur: 'instructeur') }
  let(:souscrites) { '52' }
  let(:perdues) { 5 }
  let(:bio) { true }
  let(:inscription) do
    double('Dossier', champs: [], annotations: [double('Champ', label: 'Nombre de ruches (copie)', __typename: 'TextChamp', value: souscrites)])
  end
  let(:dossier) do
    double('Dossier', id: 'D1', number: 1, state: 'en_construction', annotations: [], champs: [
             double('Champ', label: "N° du dossier d'inscription CATANAT", __typename: 'DossierLinkChamp', dossier: inscription),
             double('Champ', label: 'Nombre de ruches et ruchettes avec colonies perdues', __typename: 'IntegerNumberChamp',
                             value: perdues&.to_s, int_value: perdues),
             double('Champ', label: 'Apiculture bio ?', __typename: 'YesNoChamp', value: bio.to_s, checked: bio)
           ])
  end
  let(:modifie) { true }

  before do
    allow(SetAnnotationValue).to receive(:set_value).and_return(modifie)
    controle.process(demarche, dossier)
  end

  def ecrit?(texte)
    expect(SetAnnotationValue).to have_received(:set_value).with(dossier, 'instructeur', 'Souscrit et déclaré Apiculture', texte)
  end

  it 'writes the subscribed hives then the lost ones, organic' do
    ecrit?("**** Souscrit : ****\n - 52 ruches\n**** Endommagé : ****\n - 5 ruches et ruchettes avec colonies (bio)")
    expect(controle.dossier_updated?).to be true
  end

  context 'when not organic' do
    let(:bio) { false }

    it 'omits (bio)' do
      ecrit?(end_with("**** Endommagé : ****\n - 5 ruches et ruchettes avec colonies"))
    end
  end

  context 'without subscribed hives' do
    let(:souscrites) { nil }

    it 'says so' do
      ecrit?(start_with("**** Souscrit : ****\n - aucune ruche souscrite\n"))
    end
  end

  context 'without lost hives' do
    let(:perdues) { nil }

    it 'says so' do
      ecrit?(end_with("**** Endommagé : ****\n - aucune ruche déclarée"))
    end
  end

  context 'when the text did not change' do
    let(:modifie) { false }

    it 'does not mark the dossier as updated' do
      expect(controle.dossier_updated?).to be false
    end
  end
end
