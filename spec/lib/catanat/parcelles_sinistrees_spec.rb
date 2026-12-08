# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Catanat::ParcellesSinistrees do
  let(:params) do
    { champ: 'Parcelle(s) sinistrée(s)', champ_destination: 'Souscrit et déclaré Parcelles',
      composition: ['{titre}', '{Surface (en m²)} m²', '{Ile}', '{Commune associée}'],
      parcelles_souscrites: "N° du dossier d'inscription CATANAT.Parcelles cultivées",
      surface_souscrite: "N° du dossier d'inscription CATANAT.Surface cultivée (copie)",
      champ_cultures: 'Culture sinistrée' }
  end
  let(:controle) { described_class.new(params) }
  let(:demarche) { double('Demarche', instructeur: 'instructeur') }

  # Parcelle RH30 de Moorea (14411 m² calculés), comme dans te_fenua_parcelles_spec
  let(:rh30) do
    coordinates = [[[[-149.90919155, -17.49422045], [-149.90906289, -17.49455553], [-149.90947129, -17.49473337],
                     [-149.90994236, -17.49484041], [-149.91015976, -17.49485428], [-149.91027528, -17.49476933],
                     [-149.91044601, -17.49415236], [-149.90996198, -17.49369255], [-149.90979738, -17.49360892],
                     [-149.90946637, -17.49349838], [-149.90919155, -17.49422045]]]]
    double('GeoArea', geometry: double('GeoJSON', type: 'MultiPolygon', coordinates:),
                      section: 'RH', numero: '30', commune: 'MOOREA MAIAO', commune_associee: 'HAAPITI', ile: 'Moorea')
  end
  let(:zones) { [rh30] }

  def culture(surface, bio: false)
    double('Row', champs: [
             double('Champ', label: 'Culture bio ?', __typename: 'YesNoChamp', checked: bio),
             double('Champ', label: 'Surface détruite (m²)', __typename: 'IntegerNumberChamp', int_value: surface)
           ])
  end

  def parcelle(titre) = double('Row', champs: [double('Champ', label: 'Parcelle', __typename: 'TextChamp', value: titre)])

  let(:cultures) { [culture(100, bio: true), culture(200), culture(1540), culture(25)] }
  let(:parcelles) { [parcelle('Parcelle A2218 (HIVA OA) - 1496 m² - Hiva Oa - ATUONA')] }
  let(:surface) { '350 m² dont 0 m² en bio' }
  let(:inscription) do
    double('Dossier', champs: [], annotations: [
             double('Bloc', label: 'Parcelles cultivées', __typename: 'RepetitionChamp', rows: parcelles),
             double('Champ', label: 'Surface cultivée (copie)', __typename: 'TextChamp', value: surface)
           ])
  end
  let(:dossier) do
    double('Dossier', id: 'D1', number: 1, state: 'en_construction', annotations: [], champs: [
             double('Bloc', label: 'Culture sinistrée', __typename: 'RepetitionChamp', rows: cultures),
             double('Champ', label: "N° du dossier d'inscription CATANAT", __typename: 'DossierLinkChamp', dossier: inscription)
           ])
  end
  let(:modifie) { true }

  before do
    allow(controle).to receive(:geo_areas).and_return(zones)
    allow(SetAnnotationValue).to receive(:set_value).and_return(modifie)
    controle.process(demarche, dossier)
  end

  def ecrit?(texte)
    expect(SetAnnotationValue).to have_received(:set_value).with(dossier, 'instructeur', 'Souscrit et déclaré Parcelles', texte)
  end

  it 'lists the subscribed parcels and surface, then the damaged parcels and surfaces' do
    ecrit?(<<~TEXTE.chomp)
      **** Souscrit : ****
       - Parcelle A2218 (HIVA OA) - 1496 m² - Hiva Oa - ATUONA
       - Surface cultivée : 350 m² dont 0 m² en bio
      **** Endommagé : ****
       - Parcelle RH30 (MOOREA MAIAO) - 14411 m² - Moorea - HAAPITI
       - Surfaces endommagées : 1865 m² dont 100 m² en bio
    TEXTE
    expect(controle.dossier_updated?).to be true
  end

  context 'without subscribed parcels nor surface' do
    let(:parcelles) { [] }
    let(:surface) { nil }

    it 'says so' do
      ecrit?(start_with("**** Souscrit : ****\n - aucune parcelle souscrite\n**** Endommagé : ****\n"))
    end
  end

  context 'without any parcel selected on the map' do
    let(:zones) { [] }

    it 'says so, keeping the damaged surfaces' do
      ecrit?(end_with("**** Endommagé : ****\n - aucune parcelle sélectionnée sur la carte\n - Surfaces endommagées : 1865 m² dont 100 m² en bio"))
    end
  end

  context 'without declared cultures' do
    let(:cultures) { [] }

    it 'omits the damaged surfaces' do
      ecrit?(end_with("**** Endommagé : ****\n - Parcelle RH30 (MOOREA MAIAO) - 14411 m² - Moorea - HAAPITI"))
    end
  end

  context 'with only the required parameters' do
    let(:params) { { champ: 'Parcelle(s) sinistrée(s)', champ_destination: 'Souscrit et déclaré Parcelles' } }

    it 'writes the parcel titles and nothing subscribed' do
      ecrit?("**** Souscrit : ****\n - aucune parcelle souscrite\n**** Endommagé : ****\n - Parcelle RH30 (MOOREA MAIAO)")
    end
  end

  context 'when the text did not change' do
    let(:modifie) { false }

    it 'does not mark the dossier as updated' do
      expect(controle.dossier_updated?).to be false
    end
  end
end
