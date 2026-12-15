# frozen_string_literal: true

module Catanat
  # Regroupe par type d'animal les pertes d'élevage déclarées (une ligne par
  # élevage sinistré) et les recopie dans un bloc d'annotations, une ligne par
  # type : Catégorie d'animaux et « Souscrit et déclaré Élevage », une zone de
  # texte qui met côte à côte les animaux souscrits dans l'inscription (3335)
  # pour ce type et les animaux perdus, par mode :
  #
  #   **** Souscrit : ****
  #    - 154 animaux, dont 154 en bio
  #   **** Endommagé : ****
  #    - Bio : 10 animaux
  #    - Non bio : 5 animaux
  #    - Observations : enclos emporté ; animaux noyés
  #
  # Les observations saisies par l'usager sur les lignes du type suivent.
  #
  # Les animaux déclarés du type sont aussi écrits en chiffres (« Animaux
  # déclarés non bio », « Animaux déclarés bio ») : les formules de synthèse de
  # la démarche les reprennent.
  #
  # Le souscrit vient de `champ_souscrit`, le bloc « Elevage » du dossier
  # d'inscription lié (Type d’élevage, Effectif, Bio) ; le type y est rapproché
  # de celui de la déclaration en ignorant accents et ponctuation.
  #
  # Le barème bio de l'annexe 2/4 diffère selon le type (pas de majoration
  # uniforme) : bio et non bio restent sur la même ligne, que le plafond
  # couvre entière. Les animaux retenus saisis par l'instructeur et les
  # formules ne sont pas touchés.
  class ElevagesSinistres < PertesRegroupees
    COLONNES = ["Catégorie d'animaux", 'Souscrit et déclaré Élevage', 'Animaux déclarés non bio', 'Animaux déclarés bio'].freeze
    RETENUS = ['Animaux retenus non bio', 'Animaux retenus bio'].freeze
    MODES = { 'Bio' => true, 'Non bio' => false }.freeze

    def version
      super + 5
    end

    def required_fields
      super + %i[champ bloc_destination]
    end

    def authorized_fields
      super + %i[champ_type champ_bio champ_nombre champ_observations champ_souscrit]
    end

    private

    def champ_type = @params[:champ_type] || "Type d'élevage"
    def champ_bio = @params[:champ_bio] || 'Élevage bio ?'
    def champ_nombre = @params[:champ_nombre] || "Nombre d'animaux perdus"
    def champ_observations = @params[:champ_observations] || 'Observations'

    def lignes
      souscrits = elevages_souscrits
      pertes.group_by { it[:type] }.map do |type, liste|
        du_type = souscrits.select { option_equivalente(it[:type], [type]) == type }
        [type, souscrit_et_endommage([souscrit(du_type)], endommage(liste)), *animaux_declares(liste)]
      end
    end

    def pertes
      lignes_du_bloc(@params[:champ]).filter_map do |row|
        type = champ(row, champ_type)
        next if type.nil? || champ_value(type).blank?

        { type: champ_value(type), bio: champ(row, champ_bio)&.checked, nombre: champ(row, champ_nombre)&.int_value.to_i,
          observations: valeur(row, champ_observations) }
      end
    end

    # lignes du bloc de l'inscription liée ({ type:, effectif:, bio: })
    def elevages_souscrits
      return [] if @params[:champ_souscrit].blank?

      lignes_du_bloc(@params[:champ_souscrit]).map do |row|
        { type: valeur(row, 'Type d’élevage'), effectif: valeur(row, 'Effectif').to_i, bio: valeur(row, 'Bio') == 'true' }
      end
    end

    def souscrit(elevages)
      return 'aucun élevage de ce type' if elevages.blank?

      "#{animaux(elevages.sum { it[:effectif] })}, dont #{elevages.select { it[:bio] }.sum { it[:effectif] }} en bio"
    end

    def endommage(pertes)
      MODES.filter_map do |mode, bio|
        perdus = pertes.select { bio ? it[:bio] : !it[:bio] }
        "#{mode} : #{animaux(perdus.sum { it[:nombre] })}" if perdus.any?
      end + [textes_usager('Observations', pertes.pluck(:observations))].compact
    end

    # [non bio, bio]
    def animaux_declares(pertes)
      pertes.partition { !it[:bio] }.map { |liste| liste.sum { it[:nombre] } }
    end

    def animaux(nombre) = "#{nombre} #{nombre == 1 ? 'animal' : 'animaux'}"
  end
end
