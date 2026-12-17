# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable Metrics/BlockLength
RSpec.describe MesDemarchesToBaserow::DataExtractor do
  let(:field_metadata) do
    {
      'Nom' => { 'type' => 'text', 'id' => 1 },
      'Email' => { 'type' => 'email', 'id' => 2 },
      'Date de naissance' => { 'type' => 'date', 'id' => 3 },
      'Accepte conditions' => { 'type' => 'boolean', 'id' => 4 },
      'Documents' => { 'type' => 'file', 'id' => 5 }
    }
  end

  let(:options) do
    {
      'include_system_fields' => true,
      'include_annotations' => true
    }
  end

  let(:extractor) { described_class.new(field_metadata, options) }

  describe '#normalize_files' do
    let(:file1) { double('File', filename: 'doc1.pdf', url: 'https://example.com/doc1.pdf', byte_size: 1024) }
    let(:file2) { double('File', filename: 'doc2.pdf', url: 'https://example.com/doc2.pdf', byte_size: 2048) }
    let(:file3) { double('File', filename: 'doc3.pdf', url: 'https://example.com/doc3.pdf', byte_size: 3072) }

    let(:champ) { double('PieceJustificativeChamp', files: [file1, file2, file3], label: 'Pièces jointes', __typename: 'PieceJustificativeChamp') }

    context 'quand il n\'y a pas de fichiers existants' do
      it 'retourne tous les fichiers comme nouveaux (avec url)' do
        result = extractor.send(:normalize_files, champ, [])

        expect(result).to contain_exactly(
          { url: 'https://example.com/doc1.pdf', visible_name: 'doc1.pdf' },
          { url: 'https://example.com/doc2.pdf', visible_name: 'doc2.pdf' },
          { url: 'https://example.com/doc3.pdf', visible_name: 'doc3.pdf' }
        )
      end
    end

    context 'quand certains fichiers existent déjà (même nom et taille)' do
      let(:existing_files) do
        [
          { 'name' => 'baserow_hash_123', 'visible_name' => 'doc1.pdf', 'url' => 'https://baserow.com/files/123', 'size' => 1024 },
          { 'name' => 'baserow_hash_124', 'visible_name' => 'doc2.pdf', 'url' => 'https://baserow.com/files/124', 'size' => 2048 }
        ]
      end

      it 'retourne tous les fichiers (existants réutilisés + nouveaux)' do
        result = extractor.send(:normalize_files, champ, existing_files)

        expect(result).to contain_exactly(
          { 'name' => 'baserow_hash_123', 'visible_name' => 'doc1.pdf' },
          { 'name' => 'baserow_hash_124', 'visible_name' => 'doc2.pdf' },
          { url: 'https://example.com/doc3.pdf', visible_name: 'doc3.pdf' }
        )
      end
    end

    context 'quand un fichier a le même nom mais une taille différente' do
      let(:existing_files) do
        [
          { 'name' => 'baserow_hash_123', 'visible_name' => 'doc1.pdf', 'url' => 'https://baserow.com/files/123', 'size' => 9999 }
        ]
      end

      it 'considère le fichier comme nouveau (taille différente)' do
        result = extractor.send(:normalize_files, champ, existing_files)

        # Tous les fichiers sont nouveaux car aucun ne matche la signature (nom + taille)
        expect(result).to contain_exactly(
          { url: 'https://example.com/doc1.pdf', visible_name: 'doc1.pdf' },
          { url: 'https://example.com/doc2.pdf', visible_name: 'doc2.pdf' },
          { url: 'https://example.com/doc3.pdf', visible_name: 'doc3.pdf' }
        )
      end
    end

    context 'quand tous les fichiers existent déjà (même nom et taille)' do
      let(:existing_files) do
        [
          { 'name' => 'baserow_hash_123', 'visible_name' => 'doc1.pdf', 'url' => 'https://baserow.com/files/123', 'size' => 1024 },
          { 'name' => 'baserow_hash_124', 'visible_name' => 'doc2.pdf', 'url' => 'https://baserow.com/files/124', 'size' => 2048 },
          { 'name' => 'baserow_hash_125', 'visible_name' => 'doc3.pdf', 'url' => 'https://baserow.com/files/125', 'size' => 3072 }
        ]
      end

      it 'retourne tous les fichiers existants réutilisés (pas de nouveaux uploads)' do
        result = extractor.send(:normalize_files, champ, existing_files)

        expect(result).to contain_exactly(
          { 'name' => 'baserow_hash_123', 'visible_name' => 'doc1.pdf' },
          { 'name' => 'baserow_hash_124', 'visible_name' => 'doc2.pdf' },
          { 'name' => 'baserow_hash_125', 'visible_name' => 'doc3.pdf' }
        )
      end
    end

    context 'quand le champ n\'a pas de fichiers' do
      let(:champ) { double('PieceJustificativeChamp', files: [], label: 'Pièces jointes', __typename: 'PieceJustificativeChamp') }

      it 'retourne les fichiers existants' do
        existing_files = [
          { 'name' => 'doc1.pdf', 'url' => 'https://baserow.com/files/123', 'size' => 1024 }
        ]

        result = extractor.send(:normalize_files, champ, existing_files)

        expect(result).to eq(existing_files)
      end
    end

    context 'quand le champ MD n\'est pas un PieceJustificativeChamp' do
      let(:text_champ) { double('TextChamp', label: 'Documents', __typename: 'TextChamp', value: 'some text') }

      it 'retourne les fichiers existants sans erreur' do
        existing_files = [
          { 'name' => 'doc1.pdf', 'url' => 'https://baserow.com/files/123', 'size' => 1024 }
        ]

        result = extractor.send(:normalize_files, text_champ, existing_files)

        expect(result).to eq(existing_files)
      end
    end
  end

  describe '#normalize_file_array' do
    let(:file1) { double('File', filename: 'avis.pdf', url: 'https://example.com/avis.pdf', byte_size: 5000) }
    let(:file2) { double('File', filename: 'annexe.pdf', url: 'https://example.com/annexe.pdf', byte_size: 1000) }

    context 'sans fichiers existants' do
      it 'retourne tous les fichiers comme nouveaux (avec url)' do
        result = extractor.send(:normalize_file_array, [file1, file2], [])

        expect(result).to contain_exactly(
          { url: 'https://example.com/avis.pdf', visible_name: 'avis.pdf' },
          { url: 'https://example.com/annexe.pdf', visible_name: 'annexe.pdf' }
        )
      end
    end

    context 'avec un fichier déjà présent (même nom + taille)' do
      let(:existing_files) do
        [{ 'name' => 'baserow_hash_avis', 'visible_name' => 'avis.pdf', 'size' => 5000 }]
      end

      it 'réutilise le hash Baserow pour le fichier existant et upload le nouveau' do
        result = extractor.send(:normalize_file_array, [file1, file2], existing_files)

        expect(result).to contain_exactly(
          { 'name' => 'baserow_hash_avis', 'visible_name' => 'avis.pdf' },
          { url: 'https://example.com/annexe.pdf', visible_name: 'annexe.pdf' }
        )
      end
    end

    context 'avec une liste vide' do
      it 'retourne un tableau vide' do
        result = extractor.send(:normalize_file_array, [], [])
        expect(result).to eq([])
      end
    end

    context 'avec liste vide mais fichiers existants' do
      let(:existing_files) do
        [{ 'name' => 'h1', 'visible_name' => 'avis.pdf', 'size' => 5000 }]
      end

      it 'retourne les fichiers existants (préservation)' do
        result = extractor.send(:normalize_file_array, [], existing_files)
        expect(result).to eq(existing_files)
      end
    end

    context 'avec un fichier dont le filename est vide ou blanc' do
      let(:blank_file) { double('File', filename: '   ', url: 'https://example.com/blank', byte_size: 100) }

      it 'ignore les fichiers sans nom' do
        result = extractor.send(:normalize_file_array, [blank_file, file1], [])
        expect(result).to contain_exactly(
          { url: 'https://example.com/avis.pdf', visible_name: 'avis.pdf' }
        )
      end
    end
  end

  describe '#normalize_phone' do
    it 'formate un numéro international avec texte parasite' do
      result = extractor.send(:normalize_phone, '+33766616250 (réside en métropole)')
      expect(result).to eq('+33 7 66 61 62 50')
    end

    it 'formate un numéro local PF' do
      result = extractor.send(:normalize_phone, '87123456')
      expect(result).to eq('+689 87 12 34 56')
    end

    it 'retourne nil pour une valeur vide' do
      expect(extractor.send(:normalize_phone, '')).to be_nil
      expect(extractor.send(:normalize_phone, nil)).to be_nil
    end

    it 'nettoie une valeur non reconnue comme numéro' do
      result = extractor.send(:normalize_phone, 'pas de téléphone')
      expect(result).to eq('')
    end
  end

  describe '#format_date' do
    it 'convertit une date ISO8601 correctement' do
      date_string = '2024-01-15T14:30:00+00:00'
      result = extractor.send(:format_date, date_string)

      expect(result).to eq('2024-01-15')
    end

    it 'retourne nil pour une date vide' do
      expect(extractor.send(:format_date, '')).to be_nil
      expect(extractor.send(:format_date, nil)).to be_nil
    end

    it 'retourne nil pour une date invalide' do
      expect(extractor.send(:format_date, 'invalid')).to be_nil
    end
  end

  describe '#normalize_boolean' do
    it 'convertit "Oui" en true' do
      expect(extractor.send(:normalize_boolean, 'Oui')).to be true
      expect(extractor.send(:normalize_boolean, 'oui')).to be true
    end

    it 'convertit "Non" en false' do
      expect(extractor.send(:normalize_boolean, 'Non')).to be false
      expect(extractor.send(:normalize_boolean, 'non')).to be false
    end

    it 'retourne nil pour une valeur vide' do
      expect(extractor.send(:normalize_boolean, '')).to be_nil
      expect(extractor.send(:normalize_boolean, nil)).to be_nil
    end

    it 'préserve false (une case décochée doit repasser à false dans Baserow)' do
      expect(extractor.send(:normalize_boolean, false)).to be(false)
      expect(extractor.send(:normalize_boolean, true)).to be(true)
    end
  end

  describe '#extract_fields' do
    let(:field_metadata) do
      {
        'Notes' => { 'type' => 'long_text', 'id' => 1 },
        'Programme' => { 'type' => 'single_select', 'id' => 2 },
        'Section' => { 'type' => 'long_text', 'id' => 3 },
        'Casse' => { 'type' => 'text', 'id' => 4 }
      }
    end

    it 'conserve les valeurs nil pour permettre la réinitialisation de la cellule Baserow' do
      champ = double('TextChamp', __typename: 'TextChamp', label: 'Notes', value: nil)

      data = extractor.send(:extract_fields, [champ])

      expect(data).to have_key('Notes')
      expect(data['Notes']).to be_nil
    end

    it 'convertit un single_select vide en nil (réinitialisation de la cellule)' do
      champ = double('TextChamp', __typename: 'TextChamp', label: 'Programme', value: '')

      data = extractor.send(:extract_fields, [champ])

      expect(data).to have_key('Programme')
      expect(data['Programme']).to be_nil
    end

    it 'ignore les champs décoratifs (leur nil ne doit pas vider une cellule homonyme)' do
      champ = double('HeaderSectionChamp', __typename: 'HeaderSectionChamp', label: 'Section')

      data = extractor.send(:extract_fields, [champ])

      expect(data).not_to have_key('Section')
    end

    it 'laisse la cellule intacte quand la lecture du champ échoue (pas de vidage sur erreur)' do
      champ = double('TextChamp', __typename: 'TextChamp', label: 'Casse')
      allow(champ).to receive(:value).and_raise(GraphQL::Client::UnfetchedFieldError, 'unfetched field')
      allow(Rails.logger).to receive(:warn)

      data = extractor.send(:extract_fields, [champ])

      expect(data).not_to have_key('Casse')
      expect(Rails.logger).to have_received(:warn).with(/Casse/)
    end
  end

  describe '#normalize_number' do
    it 'convertit un string en nombre' do
      champ = double('IntegerNumberChamp', __typename: 'IntegerNumberChamp', int_value: '42')
      expect(extractor.send(:normalize_number, champ)).to eq(42)
    end

    it 'convertit un décimal' do
      champ = double('DecimalNumberChamp', __typename: 'DecimalNumberChamp', decimal_value: '42.5')
      expect(extractor.send(:normalize_number, champ)).to eq(42.5)
    end

    it 'retourne nil pour une valeur vide' do
      champ = double('IntegerNumberChamp', __typename: 'IntegerNumberChamp', int_value: '')
      expect(extractor.send(:normalize_number, champ)).to be_nil
    end

    it 'retourne nil pour une valeur invalide' do
      champ = double('IntegerNumberChamp', __typename: 'IntegerNumberChamp', int_value: 'abc')
      expect(extractor.send(:normalize_number, champ)).to be_nil
    end
  end

  describe '#normalize_value' do
    context 'avec un champ single_select' do
      it "retourne nil pour une chaîne vide (Baserow rejette '' comme option de select)" do
        champ = double('TextChamp', __typename: 'TextChamp', label: 'Programme', value: '')
        expect(extractor.send(:normalize_value, champ, 'single_select')).to be_nil
      end

      it 'retourne la valeur quand elle est renseignée' do
        champ = double('TextChamp', __typename: 'TextChamp', label: 'Programme', value: '962 01')
        expect(extractor.send(:normalize_value, champ, 'single_select')).to eq('962 01')
      end
    end

    context 'avec un champ multiple_select contenant des valeurs vides' do
      it 'écarte les valeurs vides (Baserow les rejette comme options)' do
        champ = double('MultipleDropDownListChamp',
                       __typename: 'MultipleDropDownListChamp',
                       label: 'Thèmes',
                       values: ['Sport', '', nil])
        expect(extractor.send(:normalize_value, champ, 'multiple_select')).to eq(['Sport'])
      end
    end
  end

  describe '#extract_avis_row' do
    let(:avis_field_metadata) do
      {
        'Avis' => { 'type' => 'text', 'id' => 100, 'primary' => true },
        'Dossier' => { 'type' => 'link_row', 'id' => 101 },
        'Question' => { 'type' => 'long_text', 'id' => 102 },
        'Réponse' => { 'type' => 'long_text', 'id' => 103 },
        'Libellé question' => { 'type' => 'text', 'id' => 104 },
        'Réponse fermée' => { 'type' => 'boolean', 'id' => 105 },
        'Date question' => { 'type' => 'date', 'id' => 106 },
        'Date réponse' => { 'type' => 'date', 'id' => 107 },
        'Email expert' => { 'type' => 'email', 'id' => 108 },
        'Email demandeur' => { 'type' => 'email', 'id' => 109 },
        'Pièces jointes' => { 'type' => 'file', 'id' => 110 }
      }
    end

    let(:expert) { double('Profile', id: 'exp-1', email: 'expert@example.com') }
    let(:claimant) { double('Profile', id: 'cla-1', email: 'demandeur@example.com') }
    let(:attachment) { double('File', filename: 'avis.pdf', url: 'https://md.gp.pf/avis.pdf', byte_size: 5000) }

    let(:avis) do
      double(
        'Avis',
        id: 'QXZpcy0xMjM=',
        question: 'Quel est votre avis ?',
        reponse: 'Favorable',
        question_label: nil,
        question_answer: nil,
        date_question: '2026-05-01T10:00:00Z',
        date_reponse: '2026-05-15T14:30:00Z',
        expert: expert,
        claimant: claimant,
        attachments: [attachment]
      )
    end

    let(:extractor_avis) { described_class.new(avis_field_metadata, {}) }

    # dateReponse = date de dernière modification de l'avis côté Mes-Démarches,
    # renseignée même sans réponse : la recopier donnerait un délai nul.
    it 'vide Date réponse pour un avis en attente' do
      en_attente = double('Avis', id: 'A', question: 'Q ?', reponse: nil, question_label: nil, question_answer: nil,
                                  date_question: '2026-05-01T10:00:00Z', date_reponse: '2026-05-01T10:00:00Z',
                                  expert: expert, claimant: claimant, attachments: [])

      row = extractor_avis.extract_avis_row(en_attente, 42, [])

      expect(row).to have_key('Date réponse')
      expect(row['Date réponse']).to be_nil
    end

    it 'extrait tous les champs présents dans field_metadata' do
      row = extractor_avis.extract_avis_row(avis, 42, [])

      expect(row['Avis']).to eq('QXZpcy0xMjM=')
      expect(row['Dossier']).to eq('42') # sera traduit en [id] côté SyncCoordinator
      expect(row['Question']).to eq('Quel est votre avis ?')
      expect(row['Réponse']).to eq('Favorable')
      expect(row['Date question']).to eq('2026-05-01')
      expect(row['Date réponse']).to eq('2026-05-15')
      expect(row['Email expert']).to eq('expert@example.com')
      expect(row['Email demandeur']).to eq('demandeur@example.com')
      expect(row['Pièces jointes']).to contain_exactly(
        { url: 'https://md.gp.pf/avis.pdf', visible_name: 'avis.pdf' }
      )
    end

    it 'gère expert et claimant absents' do
      allow(avis).to receive(:expert).and_return(nil)
      allow(avis).to receive(:claimant).and_return(nil)

      row = extractor_avis.extract_avis_row(avis, 42, [])

      expect(row).not_to have_key('Email expert')
      expect(row).not_to have_key('Email demandeur')
    end

    it 'skip les colonnes absentes de field_metadata' do
      partial_metadata = { 'Avis' => { 'type' => 'text' }, 'Dossier' => { 'type' => 'link_row' } }
      extractor = described_class.new(partial_metadata, {})

      row = extractor.extract_avis_row(avis, 42, [])

      expect(row.keys).to contain_exactly('Avis', 'Dossier')
    end

    it 'réutilise les PJ déjà uploadées (déduplication par nom+taille)' do
      existing_pjs = [{ 'name' => 'hash_avis', 'visible_name' => 'avis.pdf', 'size' => 5000 }]
      row = extractor_avis.extract_avis_row(avis, 42, existing_pjs)

      expect(row['Pièces jointes']).to contain_exactly(
        { 'name' => 'hash_avis', 'visible_name' => 'avis.pdf' }
      )
    end

    it 'omet "Pièces jointes" quand avis.attachments est vide ET pas d\'existant' do
      allow(avis).to receive(:attachments).and_return([])
      row = extractor_avis.extract_avis_row(avis, 42, [])

      expect(row).not_to have_key('Pièces jointes')
    end

    context 'avec une colonne de type datetime' do
      let(:datetime_metadata) do
        {
          'Avis' => { 'type' => 'text', 'id' => 100 },
          'Date question' => { 'type' => 'datetime', 'id' => 106 }
        }
      end

      it 'normalise la date en ISO8601 UTC via format_datetime' do
        extractor = described_class.new(datetime_metadata, {})
        row = extractor.extract_avis_row(avis, 42, [])

        # 2026-05-01T10:00:00Z is already UTC, format_datetime preserves it
        expect(row['Date question']).to eq('2026-05-01T10:00:00Z')
      end
    end
  end

  describe '#extract_main_table' do
    let(:field_metadata) do
      {
        'Plan de masse' => { 'type' => 'file', 'id' => 10 },
        'Notes' => { 'type' => 'long_text', 'id' => 11 }
      }
    end

    let(:champ_plan) do
      double('PieceJustificativeChamp',
             label: 'Plan de masse',
             __typename: 'PieceJustificativeChamp',
             files: [double('File', filename: 'plan_user.pdf', url: 'https://md/plan_user.pdf', byte_size: 100)])
    end

    let(:annotation_plan_historique) do
      double('PieceJustificativeChamp',
             label: 'Plan de masse',
             __typename: 'PieceJustificativeChamp',
             files: [double('File', filename: 'plan_v1.pdf', url: 'https://md/plan_v1.pdf', byte_size: 50)])
    end

    let(:annotation_notes) do
      double('TextareaChamp',
             label: 'Notes',
             __typename: 'TextareaChamp',
             value: 'note interne')
    end

    let(:dossier) do
      double('Dossier',
             number: 42,
             state: 'en_instruction',
             date_depot: nil,
             date_passage_en_instruction: nil,
             date_traitement: nil,
             usager: nil,
             groupe_instructeur: nil,
             instructeurs: [],
             traitements: [],
             demandeur: nil,
             champs: [champ_plan],
             annotations: [annotation_plan_historique, annotation_notes])
    end

    it 'ignore les annotations homonymes d\'un champ et conserve la valeur du champ' do
      allow(Rails.logger).to receive(:warn)

      result = extractor.send(:extract_main_table, dossier)

      expect(result['Plan de masse']).to contain_exactly(
        { url: 'https://md/plan_user.pdf', visible_name: 'plan_user.pdf' }
      )
      expect(result['Notes']).to eq('note interne')
      expect(Rails.logger).to have_received(:warn).with(/Plan de masse/)
    end
  end
  # Parité avec Grist : « <libellé> – <sous-colonne> », valeur convertie selon
  # le type de la colonne Baserow (cf. ChampsComposites).
  describe 'sous-colonnes des champs composites' do
    let(:dn) do
      double('NumeroDnChamp', __typename: 'NumeroDnChamp', label: 'N° DN', value: '1234567',
                              date_de_naissance: '1980-05-12', numero_dn: '1234567')
    end
    let(:rubrique) do
      double('ReferentielDePolynesieChamp',
             __typename: 'ReferentielDePolynesieChamp', label: 'Rubrique', string_value: '2131-c', value: '2131-c',
             columns: [double(name: 'seuil', value: '12,5'), double(name: 'actif', value: 'non'),
                       double(name: 'note', value: 'environ 20')])
    end
    let(:field_metadata) do
      {
        'N° DN – Date de naissance' => { 'type' => 'date' },
        'Rubrique - seuil' => { 'type' => 'number' },
        'Rubrique - actif' => { 'type' => 'boolean' },
        'Rubrique - note' => { 'type' => 'number' }
      }
    end
    let(:dossier) { double('dossier', number: 616_223, champs: [dn, rubrique], annotations: []) }

    before do
      allow(extractor).to receive(:extract_system_fields).and_return({})
      allow(Rails.logger).to receive(:warn)
    end

    it 'convertit chaque sous-colonne selon le type de la colonne Baserow' do
      data = extractor.send(:extract_main_table, dossier)

      expect(data).to include('N° DN – Date de naissance' => '1980-05-12', 'Rubrique - seuil' => 12.5,
                              'Rubrique - actif' => false)
    end

    it 'vide la cellule et journalise une valeur inconvertible' do
      data = extractor.send(:extract_main_table, dossier)

      expect(data['Rubrique - note']).to be_nil
      expect(Rails.logger).to have_received(:warn).with(/616223.*Rubrique - note.*environ 20/)
    end

    it 'remplit les sous-colonnes des lignes de bloc avec les colonnes de la table du bloc' do
      bloc = double('RepetitionChamp', __typename: 'RepetitionChamp', label: 'Rubriques',
                                       rows: [double('row', champs: [rubrique])])
      block_columns = { 'Rubrique - seuil' => { 'type' => 'number' } }
      extractor = described_class.new(field_metadata, {}, block_columns: ->(label) { block_columns if label == 'Rubriques' })

      rows = extractor.send(:extract_block_rows, double('dossier', number: 616_223), bloc)

      expect(rows.first).to include('Ligne' => 1, 'Rubrique - seuil' => 12.5)
    end
  end
  describe 'métadonnées Instructeurs' do
    let(:field_metadata) { {} }
    let(:dossier) do
      double('Dossier', number: 1, state: 'en_instruction', date_depot: nil, date_passage_en_instruction: nil,
                        date_traitement: nil, usager: nil, groupe_instructeur: nil, demandeur: nil,
                        labels: [double('label', name: 'Urgent', color: 'red')],
                        instructeurs: [double(email: 'zoe.martin@administration.gov.pf')],
                        traitements: [])
    end

    # La liste des instructeurs est un multi-choix comme les Labels : elle ne
    # doit pas effacer les couleurs des labels capturées pour créer les options.
    it 'remplit Instructeurs sans perdre les couleurs des labels' do
      data = extractor.send(:extract_system_fields, dossier)

      expect(data['Instructeurs']).to eq(['zoe.martin'])
      expect(data['Labels']).to eq(['Urgent'])
      expect(extractor.label_colors).to eq('Urgent' => 'red')
    end
  end
  describe 'références de pièces en DLNUF' do
    let(:field_metadata) do
      {
        'RIB' => { 'type' => 'text', 'id' => 1, 'reference_pj' => true },
        'Justificatif' => { 'type' => 'text', 'id' => 2, 'reference_pj' => false },
        'Notes' => { 'type' => 'text', 'id' => 3 }
      }
    end
    let(:extractor) { described_class.new(field_metadata, options, referentiel: :dlnuf) }
    let(:fichier) { double('File', filename: 'rib.pdf', url: 'https://md/rib.pdf', byte_size: 10) }

    def pj(label, id_clair, fichiers: [fichier])
      double('PieceJustificativeChamp', __typename: 'PieceJustificativeChamp', label:,
                                        id: Base64.urlsafe_encode64(id_clair), files: fichiers)
    end

    it 'écrit la référence sur une colonne marquée' do
      data = extractor.send(:extract_fields, [pj('RIB', 'Champ-155122')], 42)

      expect(data['RIB']).to eq('md:42:155122')
    end

    it 'conserve nil pour une pièce supprimée (la cellule sera réinitialisée)' do
      data = extractor.send(:extract_fields, [pj('RIB', 'Champ-155122', fichiers: [])], 42)

      expect(data).to have_key('RIB')
      expect(data['RIB']).to be_nil
    end

    it 'ignore, avec un avertissement, une pièce sur une colonne non marquée' do
      allow(Rails.logger).to receive(:warn)

      data = extractor.send(:extract_fields, [pj('Justificatif', 'Champ-155123')], 42)

      expect(data).not_to have_key('Justificatif')
      expect(Rails.logger).to have_received(:warn).with(/Justificatif/)
    end

    it 'laisse la cellule intacte quand l\'identifiant est inattendu' do
      allow(Rails.logger).to receive(:warn)

      data = extractor.send(:extract_fields, [pj('RIB', 'Dossier-12')], 42)

      expect(data).not_to have_key('RIB')
      expect(Rails.logger).to have_received(:warn).with(/RIB/)
    end

    it 'écrit une référence à quatre segments pour une pièce de bloc répétable' do
      ligne = double('Row', champs: [pj('RIB', 'Champ-155122|01HZX3ABCD')])
      bloc = double('RepetitionChamp', label: 'Bloc', rows: [ligne])
      dossier = double('Dossier', number: 42)

      rows = extractor.send(:extract_block_rows, dossier, bloc)

      expect(rows.first['RIB']).to eq('md:42:155122:01HZX3ABCD')
    end

    it 'garde la copie des fichiers en archive' do
      archive = described_class.new(field_metadata.transform_values { |m| m.merge('type' => 'file') }, options)

      data = archive.send(:extract_fields, [pj('RIB', 'Champ-155122')], 42)

      expect(data['RIB']).to eq([{ url: 'https://md/rib.pdf', visible_name: 'rib.pdf' }])
    end
  end

  describe 'avec mapping' do
    let(:field_metadata) do
      {
        'Représentant nom' => { 'type' => 'text', 'id' => 1 },
        'Service' => { 'type' => 'single_select', 'id' => 2 },
        'Adresse' => { 'type' => 'text', 'id' => 3 },
        'Statuts' => { 'type' => 'text', 'id' => 4, 'reference_pj' => true },
        'Début de mandat' => { 'type' => 'date', 'id' => 5 },
        'Commune' => { 'type' => 'text', 'id' => 6 },
        'Montant' => { 'type' => 'number', 'id' => 7 }
      }
    end
    let(:entree) { MappingColonnes::Entree }
    let(:mapping) do
      instance_double(MappingColonnes, entrees: [
                        entree.new('Représentant nom', 140_066, nil),
                        entree.new('Statuts', 140_102, nil),
                        entree.new('Début de mandat', 140_070, nil),
                        entree.new('Montant', 146_917, nil),
                        entree.new('Service', nil, 'DIREN'),
                        entree.new('Adresse', nil, '{Vide}')
                      ])
    end
    let(:gabarit) { ->(texte) { texte == '{Vide}' ? '' : texte } }
    let(:extractor) { described_class.new(field_metadata, options, referentiel: :dlnuf, mapping:, gabarit:) }
    let(:fichier) { double('File', filename: 'statuts.pdf', url: 'https://md/s.pdf', byte_size: 10) }

    def champ(typename, label, stable_id, **attrs)
      double(typename, __typename: typename, label:, id: Base64.urlsafe_encode64("Champ-#{stable_id}"), **attrs)
    end

    def dossier_avec(*champs)
      double('Dossier', number: 42, champs:, annotations: [champ('TextChamp', 'Commune', 170_000, value: 'Papeete')])
    end

    before do
      allow(extractor).to receive(:extract_system_fields).and_return('Raison sociale' => 'Asso', 'Numéro TAHITI' => 'A12345')
    end

    let(:nom) { champ('TextChamp', 'NOM Président(e)', 140_066, value: 'Teriierooiterai', string_value: 'Teriierooiterai') }
    let(:statuts) { champ('PieceJustificativeChamp', 'Statuts en vigueur', 140_102, files: [fichier]) }
    let(:homonyme) { champ('TextChamp', 'Commune', 150_000, value: 'Faaa', string_value: 'Faaa') }

    it 'écrit la valeur du champ désigné par son stable_id sous le nom canonique' do
      data = extractor.extract_all(dossier_avec(nom))[:main_table]

      expect(data['Représentant nom']).to eq('Teriierooiterai')
      expect(data).not_to have_key('NOM Président(e)')
    end

    it 'vide la colonne quand le champ est absent du dossier (masqué par une condition)' do
      data = extractor.extract_all(dossier_avec)[:main_table]

      expect(data).to include('Représentant nom' => nil, 'Début de mandat' => nil)
    end

    it 'écrit la constante, et nil pour un gabarit qui s\'instancie à vide' do
      data = extractor.extract_all(dossier_avec(nom))[:main_table]

      expect(data).to include('Service' => 'DIREN', 'Adresse' => nil)
    end

    it 'garde les métadonnées système' do
      data = extractor.extract_all(dossier_avec(nom))[:main_table]

      expect(data).to include('Raison sociale' => 'Asso', 'Numéro TAHITI' => 'A12345')
    end

    it 'n\'écrit ni un champ homonyme d\'une colonne non mappée, ni une annotation' do
      data = extractor.extract_all(dossier_avec(nom, homonyme))[:main_table]

      expect(data).not_to have_key('Commune')
    end

    it 'écrit une annotation privée déclarée par stable_id' do
      montant = champ('IntegerNumberChamp', 'Montant accordé', 146_917, int_value: 3_500_000)
      dossier = double('Dossier', number: 42, champs: [nom], annotations: [montant])

      expect(extractor.extract_all(dossier)[:main_table]['Montant']).to eq(3_500_000)
    end

    it 'écrit en DLNUF la référence d\'une pièce mappée, avec le stable_id source' do
      data = extractor.extract_all(dossier_avec(statuts))[:main_table]

      expect(data['Statuts']).to eq('md:42:140102')
    end

    it 'ne produit aucun bloc répétable' do
      bloc = double('RepetitionChamp', __typename: 'RepetitionChamp', label: 'Bloc', rows: [],
                                       id: Base64.urlsafe_encode64('Champ-1'))

      expect(extractor.extract_all(dossier_avec(nom, bloc))[:repetable_blocks]).to eq({})
    end
  end

  it 'lit un champ « Date et heure », qui n\'expose que datetime_value' do
    champ = double('DatetimeChamp', __typename: 'DatetimeChamp', label: 'Visite', datetime_value: '2026-03-01T08:30:00-10:00')

    expect(described_class.new({}).send(:normalize_value, champ, 'date')).to eq('2026-03-01')
  end
end
# rubocop:enable Metrics/BlockLength
