# frozen_string_literal: true

module Catanat
  # Mise en forme des zones « Souscrit et déclaré <partie> » de la déclaration
  # de sinistre (3893) : ce que l'inscription (3335) a souscrit, puis ce qui
  # est endommagé, un élément par ligne.
  #
  #   **** Souscrit : ****
  #    - 350 m² au total, dont 0 m² en bio
  #   **** Endommagé : ****
  #    - Bio (100 m²) : choux fleur (100 m²)
  module SouscritDeclare
    private

    def souscrit_et_endommage(souscrit, endommage)
      "#{rubrique('Souscrit', souscrit)}\n#{rubrique('Endommagé', endommage)}"
    end

    def rubrique(titre, elements)
      "**** #{titre} : ****\n#{elements.map { " - #{it}" }.join("\n")}"
    end
  end
end
