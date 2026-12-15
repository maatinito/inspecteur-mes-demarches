# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Drm::FieldSplitter do
  subject(:splitter) { described_class.new(champ_source: 'Source', attributs_cibles: %w[A B C D]) }

  def split(value)
    output = {}
    allow(splitter).to receive(:dossier_field).and_return(double(value:))
    splitter.process_row(double, output)
    output
  end

  it 'découpe sur les barres obliques bordées d\'au moins une espace' do
    expect(split('TUA HEKE 2/ PY 40959 PE /19.5m /  x')).to eq('A' => 'TUA HEKE 2', 'B' => 'PY 40959 PE', 'C' => '19.5m', 'D' => 'x')
  end

  it 'ne coupe pas une date ni un numéro' do
    expect(split('Vadim T / Inspecteur / Arrêté n°2738 PR du 17/10/2006 / PV n°270/131 du 22/11/2006'))
      .to eq('A' => 'Vadim T', 'B' => 'Inspecteur', 'C' => 'Arrêté n°2738 PR du 17/10/2006', 'D' => 'PV n°270/131 du 22/11/2006')
  end

  it 'ne coupe pas une barre oblique collée entre deux mots' do
    expect(split('Nom / Chargé eau/assainissement')).to include('B' => 'Chargé eau/assainissement')
  end

  it 'marque les parties absentes' do
    expect(split('Nom / Fonction')).to include('C' => 'Unknown', 'D' => 'Unknown')
  end
end
