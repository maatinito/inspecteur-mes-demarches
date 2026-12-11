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
  #    - Dégâts choux fleur : feuilles arrachées
  module SouscritDeclare
    private

    def souscrit_et_endommage(souscrit, endommage)
      "#{rubrique('Souscrit', souscrit)}\n#{rubrique('Endommagé', endommage)}"
    end

    def rubrique(titre, elements)
      "**** #{titre} : ****\n#{elements.map { " - #{it}" }.join("\n")}"
    end

    # Textes saisis par l'usager (description des dégâts, observations), mis
    # sur une ligne et sans doublon : « Dégâts tomate : plants couchés ; fruits
    # tombés ». nil s'il n'y en a aucun.
    def textes_usager(titre, textes)
      textes = textes.map(&:to_s).map(&:squish).compact_blank.uniq
      "#{titre} : #{textes.join(' ; ')}" if textes.any?
    end
  end
end
