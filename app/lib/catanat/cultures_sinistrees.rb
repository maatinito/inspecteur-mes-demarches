# frozen_string_literal: true

module Catanat
  # Prépare l'indemnisation des cultures sinistrées (DAG, déclaration de
  # sinistre CATANAT) à partir du bloc du formulaire où l'agriculteur déclare
  # une ligne par culture (culture, bio, surface détruite).
  #
  # bloc_indemnisation reçoit une ligne par famille de cultures sinistrée :
  # Famille de cultures et « Souscrit et déclaré Cultures », une zone de texte qui met
  # côte à côte ce que l'inscription (3335) a souscrit pour la famille et ce
  # qui est déclaré sinistré, par mode (la famille, déjà dans la colonne voisine,
  # n'est pas répétée) :
  #
  #   **** Souscrit : ****
  #    - 5000 m² au total, dont 2500 m² en bio
  #   **** Endommagé : ****
  #    - Bio (2000 m²) : tomate (1200 m²), concombre (800 m²)
  #    - Non bio (1500 m²) : patate (1500 m²)
  #    - Dégâts tomate : plants couchés ; fruits tombés
  #
  # La description des dégâts saisie par l'usager sur chaque ligne suit, une
  # ligne par culture qui en a une.
  #
  # Les surfaces déclarées de la famille sont aussi écrites en chiffres
  # (« m² déclarés non bio », « m² déclarés bio ») : les formules de synthèse
  # de la démarche les reprennent.
  #
  # Les m² retenus (bio, non bio) saisis par l'instructeur et les formules du
  # barème et du plafond, calculées sur la ligne de la famille, ne sont pas
  # touchés.
  #
  # Le souscrit vient de `champ_souscrit`, le bloc « Cultures par famille » du
  # dossier d'inscription lié (Famille, Cultures écrites « tomate (75 m² bio) »
  # par CulturesParFamille). Une inscription ancienne, sans surfaces, est
  # reprise telle quelle. Seules les familles sinistrées sont affichées.
  #
  # La famille vient de la colonne « famille » du référentiel de la liste des
  # cultures, que l'API expose pour une liste à choix unique. Si `familles`
  # (les options des listes Famille des annotations) est donné, elle est ramenée
  # à l'option qui ne diffère que par les accents ou la ponctuation.
  class CulturesSinistrees < PertesRegroupees
    REFERENTIEL_COLUMN_ID = /\.referentiel\.data\.row\.(\w+)\z/
    COLONNES = ['Famille de cultures', 'Souscrit et déclaré Cultures', 'm² déclarés non bio', 'm² déclarés bio'].freeze
    RETENUS = ['m² retenus non bio', 'm² retenus bio'].freeze
    MODES = ['Bio', 'Non bio'].freeze
    # « tomate (2500 m² bio) », « pépinière maraichère, aromatique (1500 m² non bio) », « patate (1000 m²) »
    CULTURE_SOUSCRITE = /(?<culture>.+?) \((?<surface>\d+) m²(?: (?<mode>[^)]*))?\)(?:, |\z)/

    def version
      super + 10
    end

    def required_fields
      super + %i[champ bloc_indemnisation]
    end

    def authorized_fields
      super + %i[champ_culture champ_bio champ_surface champ_degats familles champ_souscrit]
    end

    private

    def bloc_destination = @params[:bloc_indemnisation]

    def lignes
      souscriptions = cultures_souscrites
      declarations.group_by { it[:famille] }.map do |famille, liste|
        [famille, souscrit_et_endommage([souscrit(souscriptions, famille)], endommage(liste)), *surfaces_declarees(liste)]
      end
    end

    def champ_culture = @params[:champ_culture] || 'Culture'
    def champ_bio = @params[:champ_bio] || 'Culture bio ?'
    def champ_surface = @params[:champ_surface] || 'Surface détruite (m²)'
    def champ_degats = @params[:champ_degats] || 'Description des dégâts'

    def declarations
      lignes_du_bloc(@params[:champ]).filter_map do |row|
        culture = champ(row, champ_culture)
        next if culture&.string_value.blank?

        {
          culture: culture.string_value,
          famille: famille(culture),
          mode: champ(row, champ_bio)&.checked ? 'Bio' : 'Non bio',
          surface: champ(row, champ_surface)&.int_value.to_i,
          degats: valeur(row, champ_degats)
        }
      end
    end

    # [non bio, bio]
    def surfaces_declarees(cultures)
      cultures.partition { it[:mode] == 'Non bio' }.map { |liste| liste.sum { it[:surface] } }
    end

    # Une ligne par mode, « Bio (2000 m²) : tomate (1200 m²), concombre (800 m²) »,
    # la même culture déclarée deux fois étant additionnée.
    def endommage(cultures)
      par_mode = cultures.group_by { it[:mode] }
      MODES.filter_map { |mode| par_mode[mode] && mode_declare(mode, par_mode[mode]) } +
        cultures.group_by { it[:culture] }.filter_map { |culture, liste| textes_usager("Dégâts #{culture}", liste.pluck(:degats)) }
    end

    def mode_declare(mode, cultures)
      surfaces = cultures.group_by { it[:culture] }.transform_values { |l| l.sum { it[:surface] } }
      "#{mode} (#{surfaces.values.sum} m²) : #{surfaces.map { |culture, surface| "#{culture} (#{surface} m²)" }.join(', ')}"
    end

    def souscrit(souscriptions, famille)
      texte = souscriptions[option_equivalente(famille, souscriptions.keys)]
      return 'aucune culture de cette famille' if texte.blank?

      cultures = texte.scan(CULTURE_SOUSCRITE)
      return texte if cultures.empty?

      total = cultures.sum { |_culture, surface, _mode| surface.to_i }
      bio = cultures.sum { |_culture, surface, mode| mode == 'bio' ? surface.to_i : 0 }
      "#{total} m² au total, dont #{bio} m² en bio"
    end

    # famille => cultures souscrites (texte), lues dans l'inscription liée
    def cultures_souscrites
      lignes_du_bloc(@params[:champ_souscrit]).to_h do |row|
        [valeur(row, 'Famille').to_s, valeur(row, 'Cultures').to_s]
      end
    end

    # L'API ne donne pas le nom des colonnes du référentiel, seulement leur id :
    # un identifiant Base64 dont la fin est « .referentiel.data.row.<colonne> ».
    # Cela dépend d'un détail interne de mes-demarches : si le format change,
    # la colonne n'est plus trouvée, la famille reste vide et un avertissement
    # le signale.
    def famille(culture)
      return '' unless culture.respond_to?(:columns) && culture.columns

      column = culture.columns.find { |c| Base64.decode64(c.id)[REFERENTIEL_COLUMN_ID, 1]&.casecmp?('famille') }
      unless column
        Rails.logger.warn("Dossier #{@dossier.number} : colonne « famille » introuvable dans le référentiel de '#{culture.string_value}'")
        return ''
      end
      option_equivalente(column.string_value.to_s, @params[:familles])
    end
  end
end
