# frozen_string_literal: true

module Catanat
  # Base des tâches qui regroupent les pertes déclarées dans un bloc du
  # formulaire (cultures, élevages, équipements) et les recopient dans un bloc
  # d'annotations, une ligne par groupe.
  #
  # Une sous-classe définit :
  #   COLONNES : colonnes écrites, dans l'ordre des valeurs de `lignes`
  #   RETENUS : colonnes saisies par l'instructeur, jamais écrites
  #   lignes : les lignes à écrire (une valeur par colonne)
  # Elle peut redéfinir `bloc_destination`, et `ecrit_pertes` pour des
  # écritures complémentaires (en appelant `ecrit_lignes`).
  class PertesRegroupees < FieldChecker
    include EcritureBloc
    include SouscritDeclare

    def process(demarche, dossier)
      super
      return unless must_check?(dossier)

      dossier_updated(@dossier) if ecrit_pertes
    end

    private

    def bloc_destination = @params[:bloc_destination]

    # Retourne un booléen de statut : vrai si une annotation a changé.
    def ecrit_pertes = ecrit_lignes(lignes)

    def ecrit_lignes(lignes)
      recopie(bloc_destination, lignes, self.class::COLONNES) do |row, ligne|
        ligne ? vider_retenus_si_autre_groupe(row, ligne.first) : avertir_ligne_retiree(row)
      end
    end

    # Les lignes sont réutilisées dans l'ordre : quand une ligne change de
    # groupe (famille, type, catégorie), les saisies de l'instructeur faites pour
    # l'ancien groupe ne valent plus pour le nouveau. On les remet à zéro et on
    # le signale. Retourne vrai si une annotation a changé.
    def vider_retenus_si_autre_groupe(row, groupe) # rubocop:disable Naming/PredicateMethod
      avant = valeur(row, self.class::COLONNES.first).to_s
      return false if avant.blank? || avant == groupe.to_s

      saisies = self.class::RETENUS.select { |label| valeur(row, label).to_i.positive? }
      return false if saisies.empty?

      Rails.logger.warn("Dossier #{@dossier.number} : une ligne de '#{bloc_destination}' passe de « #{avant} » à " \
                        "« #{groupe} » : saisie de l'instructeur remise à zéro (#{saisies.join(', ')})")
      saisies.map { |label| ecrit(row, bloc_destination, label, nil) }.any?
    end

    # Une ligne qui n'a plus de perte déclarée est vidée, sauf les colonnes de
    # l'instructeur : on le signale s'il y avait saisi quelque chose.
    def avertir_ligne_retiree(row)
      saisies = self.class::RETENUS.select { |label| valeur(row, label).to_i.positive? }
      return if saisies.empty?

      Rails.logger.warn("Dossier #{@dossier.number} : une ligne de '#{bloc_destination}' n'a plus de perte déclarée " \
                        "mais garde une saisie de l'instructeur (#{saisies.join(', ')})")
    end
  end
end
