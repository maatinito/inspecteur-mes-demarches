# frozen_string_literal: true

module Catanat
  # Zone « Souscrit et déclaré Apiculture » de la déclaration de sinistre
  # CATANAT (3893) : les ruches souscrites dans l'inscription (3335) liée,
  # puis les ruches et ruchettes perdues.
  #
  #   **** Souscrit : ****
  #    - 52 ruches
  #   **** Endommagé : ****
  #    - 5 ruches et ruchettes avec colonies (bio)
  #
  # Une tâche plutôt qu'un set_field : le gabarit ternaire de set_field prend
  # le « ? » du libellé « Apiculture bio ? » pour son opérateur.
  #
  # Paramètres :
  #   champ_destination : annotation texte qui reçoit la zone
  # Paramètres facultatifs (défauts entre parenthèses) :
  #   champ_souscrit (« N° du dossier d'inscription CATANAT.Nombre de ruches (copie) »)
  #   champ_ruches (« Nombre de ruches et ruchettes avec colonies perdues »)
  #   champ_bio (« Apiculture bio ? »)
  class ApicultureSinistree < FieldChecker
    include SouscritDeclare

    def version
      super + 2
    end

    def required_fields
      super + %i[champ_destination]
    end

    def authorized_fields
      super + %i[champ_souscrit champ_ruches champ_bio]
    end

    def process(demarche, dossier)
      super
      return unless must_check?(dossier)

      texte = souscrit_et_endommage([souscrit], [endommage])
      dossier_updated(@dossier) if SetAnnotationValue.set_value(@dossier, @demarche.instructeur, @params[:champ_destination], texte)
    end

    private

    def souscrit
      ruches = champs_to_values(object_field_values(@dossier, champ_souscrit, log_empty: false)).first
      ruches.present? ? "#{ruches} ruches" : 'aucune ruche souscrite'
    end

    def endommage
      perdues = object_field_values(@dossier, champ_ruches, log_empty: false).first&.int_value.to_i
      return 'aucune ruche déclarée' unless perdues.positive?

      bio = object_field_values(@dossier, champ_bio, log_empty: false).first&.checked
      "#{perdues} ruches et ruchettes avec colonies#{' (bio)' if bio}"
    end

    def champ_souscrit = @params[:champ_souscrit] || "N° du dossier d'inscription CATANAT.Nombre de ruches (copie)"
    def champ_ruches = @params[:champ_ruches] || 'Nombre de ruches et ruchettes avec colonies perdues'
    def champ_bio = @params[:champ_bio] || 'Apiculture bio ?'
  end
end
