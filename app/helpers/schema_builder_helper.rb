# frozen_string_literal: true

module SchemaBuilderHelper
  TYPES_CHAMP = {
    'TextChampDescriptor' => 'texte',
    'TextareaChampDescriptor' => 'texte long',
    'YesNoChampDescriptor' => 'Oui/Non',
    'CheckboxChampDescriptor' => 'case à cocher',
    'PieceJustificativeChampDescriptor' => 'pièce jointe',
    'DropDownListChampDescriptor' => 'liste déroulante',
    'MultipleDropDownListChampDescriptor' => 'choix multiple',
    'IntegerNumberChampDescriptor' => 'nombre entier',
    'NumberChampDescriptor' => 'nombre entier',
    'DecimalNumberChampDescriptor' => 'nombre décimal',
    'DateChampDescriptor' => 'date',
    'DatetimeChampDescriptor' => 'date et heure'
  }.freeze

  # Libellé lisible d'un type de champ Mes-Démarches (avertissement homonymes).
  def type_champ_libelle(typename)
    TYPES_CHAMP.fetch(typename) { typename.to_s.delete_suffix('ChampDescriptor') }
  end

  def main_table_status_label(target)
    if target.last_synced_at.present? && target.main_table_external_id.present?
      "Sync OK le #{l target.last_synced_at, format: :short}"
    else
      'Jamais sync'
    end
  end

  def main_table_status_class(target)
    target.last_synced_at.present? && target.main_table_external_id.present? ? 'bg-success' : 'bg-secondary'
  end

  def avis_status_label(target)
    if target.last_synced_at.present? && target.avis_table_external_id.present?
      "Sync OK le #{l target.last_synced_at, format: :short}"
    else
      'Jamais sync'
    end
  end

  def avis_status_class(target)
    target.last_synced_at.present? && target.avis_table_external_id.present? ? 'bg-success' : 'bg-secondary'
  end

  def block_status_label(block)
    if block.last_synced_at.present? && block.backend_table_id.present?
      'Sync OK'
    elsif block.backend_table_id.blank?
      'Jamais sync'
    else
      'Erreur'
    end
  end

  def block_status_class(block)
    if block.last_synced_at.present? && block.backend_table_id.present?
      'bg-success'
    elsif block.backend_table_id.blank?
      'bg-secondary'
    else
      'bg-danger'
    end
  end

  # Construit l'URL PATCH d'exclusion pour un champ (table principale ou bloc).
  # Utilisé par le Stimulus controller `exclusion-toggle`.
  def toggle_url_for(target, scope, field, block_id: nil)
    case scope
    when :main_table
      toggle_main_table_field_exclusion_admin_demarche_schema_path(
        demarche_demarche_id: target.demarche_id,
        target: target.target_type,
        field_id: field[:id]
      )
    when :block_field
      toggle_block_field_exclusion_admin_demarche_schema_path(
        demarche_demarche_id: target.demarche_id,
        target: target.target_type,
        block_id: block_id,
        field_id: field[:id]
      )
    end
  end
end
