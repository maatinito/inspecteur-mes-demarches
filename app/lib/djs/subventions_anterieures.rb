# frozen_string_literal: true

module Djs
  # Recopie dans un bloc répétable d'annotations de la fiche association les
  # montants accordés par la DJS les trois années précédant la campagne : une
  # ligne par année, la plus récente d'abord, 0 quand rien n'a été accordé.
  # Le modèle Lexpol des demandes de subvention reprend ce bloc en tableau.
  #
  # La campagne d'une fiche est l'année de sa date de dépôt + 4 mois, la même
  # règle que la colonne « Année » de la table Baserow des subventions. Les
  # années ne dépendent donc pas de la date du passage du robot.
  #
  # Les dossiers sans suite ou refusés sont ignorés. Une association est
  # reconnue aux 6 premiers caractères de son numéro TAHITI, quel que soit
  # l'établissement.
  #
  # Paramètres :
  #   bloc_destination : bloc répétable (colonnes Année, Fonctionnement, Investissement)
  #   baserow : { table_id, token_config } de la table des subventions
  class SubventionsAnterieures < FieldChecker
    include EcritureBloc

    COLONNES = %w[Année Fonctionnement Investissement].freeze
    TYPES = %w[fonctionnement investissement].freeze
    STATUTS_IGNORES = %w[sans_suite refuse].freeze
    NOMBRE_ANNEES = 3
    TAILLE_PAGE = 200

    def version
      super + 1
    end

    def required_fields
      super + %i[bloc_destination baserow]
    end

    def process(demarche, dossier)
      super
      return unless must_check?(dossier)

      numero = numero_tahiti
      if numero.blank?
        Rails.logger.warn("Dossier #{dossier.number} sans numéro TAHITI : subventions antérieures non reprises")
        return
      end

      dossier_updated(dossier) if recopie(@params[:bloc_destination], lignes(subventions(numero)), COLONNES)
    end

    private

    def numero_tahiti
      demandeur = @dossier.demandeur
      demandeur.siret.to_s.delete('- ').upcase.first(6) if demandeur.respond_to?(:siret)
    end

    def campagne
      (Time.zone.parse(@dossier.date_depot) + 4.months).year
    end

    def lignes(subventions)
      (1..NOMBRE_ANNEES).map do |recul|
        annee = campagne - recul
        [annee, *TYPES.map { |type| total(subventions, annee, type) }]
      end
    end

    def total(subventions, annee, type)
      subventions.sum do |ligne|
        retenue = ligne['Année'].to_i == annee && choix(ligne['Type de subvention']).to_s.downcase == type
        retenue ? ligne['Montant accordé'].to_i : 0
      end
    end

    def subventions(numero)
      # « contient » est le seul filtre partiel de l'API : le début est vérifié ici
      filtre = { filter_type: 'AND', filters: [{ field: 'Numéro TAHITI', type: 'contains', value: numero }] }
      reponse = table.list_rows('filters' => filtre.to_json, 'user_field_names' => true, 'size' => TAILLE_PAGE)
      raise "Plus de #{TAILLE_PAGE} subventions pour le numéro TAHITI #{numero}" if reponse['next']

      reponse['results'].select do |ligne|
        ligne['Numéro TAHITI'].to_s.upcase.start_with?(numero) && STATUTS_IGNORES.exclude?(choix(ligne['Statut']))
      end
    end

    def choix(valeur)
      valeur.is_a?(Hash) ? valeur['value'] : valeur
    end

    def table
      Baserow::Config.table(@params[:baserow]['table_id'], @params[:baserow]['token_config'], 'Subventions')
    end
  end
end
