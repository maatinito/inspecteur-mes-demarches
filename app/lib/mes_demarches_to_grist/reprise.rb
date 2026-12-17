# frozen_string_literal: true

module MesDemarchesToGrist
  # Recopie dans Grist tous les dossiers existants d'une démarche, par ses seules tâches
  # `grist_sync` avec `mapping:`. Les autres tâches de la configuration ne sont pas rejouées,
  # et ni le curseur de la démarche ni les contrôles ne bougent.
  class Reprise
    def initialize(demarche_number)
      @demarche_number = demarche_number
    end

    # @return [Hash] { traites: Integer, erreurs: { numéro de dossier => message } }
    def call
      taches = taches_a_rejouer
      demarche = Demarche.find(@demarche_number)
      resultat = { traites: 0, erreurs: {} }

      DossierActions.on_dossiers(@demarche_number, VerificationService::EPOCH) do |dossier|
        next if dossier.date_suppression_par_usager.present?

        concernees = taches.select { |tache| tache.must_check?(dossier) }
        next if concernees.empty?

        concernees.each { |tache| tache.process(demarche, dossier) }
        resultat[:traites] += 1
      rescue StandardError => e
        resultat[:erreurs][dossier.number] = e.message
      end
      resultat
    end

    private

    def taches_a_rejouer
      taches = VerificationService.procedures_for(@demarche_number).flat_map do |_nom, procedure|
        InspectorTask.create_tasks(procedure['when_ok'])
      end
      taches = taches.grep(GristSync).select(&:mapping?)
      raise ArgumentError, "Aucune tâche grist_sync avec mapping pour la démarche #{@demarche_number}" if taches.empty?

      erreurs = taches.flat_map(&:errors)
      raise ArgumentError, erreurs.join(' ; ') if erreurs.any?

      taches
    end
  end
end
