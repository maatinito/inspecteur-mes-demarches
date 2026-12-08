# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Catanat::SouscritDeclare do
  let(:zone) { Class.new { include Catanat::SouscritDeclare }.new }

  it 'lists the subscribed then the damaged elements, one per line' do
    expect(zone.send(:souscrit_et_endommage, %w[a b], ['c'])).to eq("**** Souscrit : ****\n - a\n - b\n**** Endommagé : ****\n - c")
  end
end
