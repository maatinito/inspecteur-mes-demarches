# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Publipostage do
  let(:dossier_nb) { 537_574 }
  let(:dossier) { DossierActions.on_dossier(dossier_nb) }
  let(:demarche) { double(Demarche) }
  let(:instructeur) { 'instructeur' }

  before do
    allow(demarche).to receive(:instructeur).and_return(instructeur)
    allow(SendMessage).to receive(:send)
    allow(controle).to receive(:instructeur_id_for).and_return(1)
  end

  subject do
    controle.process(demarche, dossier)
    controle
  end

  context 'initialization' do
    let(:controle) { FactoryBot.build :publipostage, :docx, :store_to_field }
    it 'should be valid' do
      expect(controle.valid?).to be_truthy
    end
  end

  context 'generate docx' do
    let(:generated_path) { "tmp/publipost/publipostage #{dossier_nb}.docx" }
    before do
      allow(controle).to receive(:delete)
      expect(SetAnnotationValue).to receive(:set_piece_justificative_on_annotation)
      allow(controle).to receive(:delete)
      DossierData.find_by_folder_and_label(dossier_nb, "publipostage #{dossier_nb}")&.destroy
      allow(VerificationService).to receive(:file_manager).and_return(Tools::DiskFileManager.new('spec/fixtures'))
    end
    after { FileUtils.rm_f(generated_path) }

    context 'on root field from dossier' do
      let(:controle) { FactoryBot.build :publipostage, :docx, :store_to_field }
      it 'generate docx', vcr: { cassette_name: 'publipostage-1' } do
        subject

        doc = Docx::Document.open(generated_path)
        expect(doc.to_html).to include('NAVIRE')
        expect(doc.to_html).to include('05/05/2023')
      end
    end
  end

  context 'when the dossier data did not change since the last publipost' do
    let(:generated_path) { "tmp/publipost/publipostage #{dossier_nb}.docx" }
    let(:controle) { FactoryBot.build :publipostage, :docx, :store_to_field }
    let(:second_run) { FactoryBot.build :publipostage, :docx, :store_to_field }
    let(:annotation) { double('annotation', label: 'publipostage', files:) }

    before do
      DossierData.find_by_folder_and_label(dossier_nb, "publipostage #{dossier_nb}")&.destroy
      allow(VerificationService).to receive(:file_manager).and_return(Tools::DiskFileManager.new('spec/fixtures'))
      allow(SetAnnotationValue).to receive(:set_piece_justificative_on_annotation)
      [controle, second_run].each do |task|
        allow(task).to receive(:delete)
        allow(task).to receive(:instructeur_id_for).and_return(1)
        allow(task).to receive(:dossier_annotations).and_return([annotation])
      end
      controle.process(demarche, dossier)
    end
    after { FileUtils.rm_f(generated_path) }

    context 'and the target annotation still holds the document' do
      let(:files) { [double('file')] }

      it 'does not generate it again', vcr: { cassette_name: 'publipostage-1' } do
        second_run.process(demarche, dossier)

        expect(SetAnnotationValue).to have_received(:set_piece_justificative_on_annotation).once
      end
    end

    context 'and the target annotation has been emptied' do
      let(:files) { [] }

      it 'generates the document again', vcr: { cassette_name: 'publipostage-1' } do
        second_run.process(demarche, dossier)

        expect(SetAnnotationValue).to have_received(:set_piece_justificative_on_annotation).twice
      end
    end
  end
end
