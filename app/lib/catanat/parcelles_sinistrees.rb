# frozen_string_literal: true

module Catanat
  # Zone « Souscrit et déclaré Parcelles » de la déclaration de sinistre
  # CATANAT (3893) : les parcelles et la surface souscrites dans l'inscription
  # (3335) liée, puis les parcelles sinistrées sélectionnées sur la carte Te
  # Fenua et le total des surfaces détruites déclarées par culture.
  #
  #   **** Souscrit : ****
  #    - Parcelle A2218 (HIVA OA) - 1496 m² - Hiva Oa - ATUONA
  #    - Surface cultivée : 350 m² dont 0 m² en bio
  #   **** Endommagé : ****
  #    - Parcelle RH26 (MOOREA-MAIAO) - 7203 m² - Moorea - HAAPITI
  #    - Surfaces endommagées : 1865 m² dont 100 m² en bio
  #
  # Paramètres :
  #   champ : carte Te Fenua des parcelles sinistrées
  #   champ_destination : annotation texte qui reçoit la zone
  # Paramètres facultatifs :
  #   composition : résumé d'une parcelle, comme pour te_fenua_parcelles
  #   parcelles_souscrites : bloc de l'inscription (colonne « Parcelle »)
  #   surface_souscrite : champ texte de l'inscription (« 350 m² dont 0 m² en bio »)
  #   champ_cultures : bloc des cultures déclarées (« Culture bio ? »,
  #     « Surface détruite (m²) »)
  class ParcellesSinistrees < TeFenuaParcelles
    include SouscritDeclare

    def version
      super + 2
    end

    def required_fields
      %i[champ champ_destination]
    end

    def authorized_fields
      super + %i[champ_destination parcelles_souscrites surface_souscrite champ_cultures]
    end

    private

    def ecrit_parcelles(parcelles)
      texte = souscrit_et_endommage(souscrit, endommage(parcelles))
      dossier_updated(@dossier) if SetAnnotationValue.set_value(@dossier, @demarche.instructeur, @params[:champ_destination], texte)
    end

    def souscrit
      parcelles = lignes_du_bloc(@params[:parcelles_souscrites]).filter_map { valeur(it, 'Parcelle').presence }
      surface = champs_to_values(object_field_values(@dossier, @params[:surface_souscrite], log_empty: false)).first
      [*(parcelles.presence || ['aucune parcelle souscrite']), *("Surface cultivée : #{surface}" if surface.present?)]
    end

    def endommage(parcelles)
      titres = parcelles.map { |parcelle| @params[:composition].present? ? compose(parcelle) : parcelle[:titre] }
      [*(titres.presence || ['aucune parcelle sélectionnée sur la carte']), *surfaces_endommagees]
    end

    # « Surfaces endommagées : 1865 m² dont 100 m² en bio », absente sans culture déclarée
    def surfaces_endommagees
      cultures = lignes_du_bloc(@params[:champ_cultures])
      return [] if cultures.empty?

      surface = ->(row) { champ(row, 'Surface détruite (m²)')&.int_value.to_i }
      bio = cultures.select { champ(it, 'Culture bio ?')&.checked }.sum(&surface)
      ["Surfaces endommagées : #{cultures.sum(&surface)} m² dont #{bio} m² en bio"]
    end
  end
end
