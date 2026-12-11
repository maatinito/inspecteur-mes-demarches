# frozen_string_literal: true

module Catanat
  # Regroupe par catégorie du barème les équipements et bâtiments endommagés
  # déclarés dans un ou plusieurs blocs du formulaire et les recopie dans un
  # bloc d'annotations, une ligne par catégorie sinistrée : Catégorie
  # d'équipement, Souscrit et déclaré Équipements et bâtiments, Montant déclaré
  # (F) (somme des devis / factures). La zone de texte met côte à côte les
  # éléments souscrits dans l'inscription (3335) et les éléments déclarés de la
  # catégorie (la catégorie, déjà dans la colonne voisine, n'est pas répétée) :
  #
  #   **** Souscrit : ****
  #    - pompe / P1 (2010) – valeur à neuf 300000 F
  #   **** Endommagé : ****
  #    - pompe (P2) – devis 100000 F
  #      Dégâts : moteur noyé
  #    - tuyaux – devis 50000 F
  #
  # Chaque élément endommagé est suivi de la description des dégâts saisie par
  # l'usager. L'année et la valeur à neuf viennent du gabarit de `champs_source`.
  #
  # Le montant retenu saisi par l'instructeur et les formules de plafond ne
  # sont pas touchés.
  #
  # Paramètres :
  #   champs_source : bloc source => gabarit de description d'un élément, ex.
  #     { "Moyen matériel endommagé": "{Matériel agricole}{ (;Référence et caractéristique;)}" }
  #   bloc_destination : bloc d'annotations
  # Paramètres facultatifs :
  #   souscrits : bloc de l'inscription liée => gabarit d'un élément souscrit, ex.
  #     { "N° du dossier d'inscription CATANAT.Moyens matériels (copie)":
  #         "{Matériel agricole disponible}{ – valeur à neuf ;Valeur à neuf; F}" }
  #   champ_categorie : liste de la catégorie dans les blocs source et souscrits (défaut « Catégorie »)
  #   champ_montant : montant du devis / facture dans les blocs source
  #   champ_degats : description des dégâts dans les blocs source (défaut « Description des dégâts »)
  class EquipementsSinistres < PertesRegroupees
    COLONNES = ["Catégorie d'équipement", 'Souscrit et déclaré Équipements et bâtiments', 'Montant déclaré (F)'].freeze
    RETENUS = ['Montant retenu (F)'].freeze

    def version
      super + 7
    end

    def required_fields
      super + %i[champs_source bloc_destination]
    end

    def authorized_fields
      super + %i[champ_categorie champ_montant champ_degats souscrits]
    end

    private

    def champ_categorie = @params[:champ_categorie] || 'Catégorie'
    def champ_montant = @params[:champ_montant] || 'Montant du devis / facture de réparation ou remplacement (F)'
    def champ_degats = @params[:champ_degats] || 'Description des dégâts'

    def lignes
      souscrits = elements(@params[:souscrits]).group_by { it[:categorie] }
      elements(@params[:champs_source]).group_by { it[:categorie] }.map do |categorie, liste|
        souscrit = souscrits[option_equivalente(categorie, souscrits.keys)]
        [categorie, souscrit_et_endommage(souscrit_texte(souscrit), endommage(liste)), liste.sum { it[:montant] }]
      end
    end

    def souscrit_texte(elements)
      descriptions = Array(elements).map { it[:description] }.compact_blank
      descriptions.empty? ? ['aucun élément de cette catégorie'] : descriptions
    end

    def endommage(elements)
      elements.map do |e|
        ligne = [e[:description].presence, "devis #{e[:montant]} F"].compact.join(' – ')
        degats = textes_usager('Dégâts', [e[:degats]])
        degats ? "#{ligne}\n   #{degats}" : ligne
      end
    end

    def elements(blocs)
      blocs.to_h.flat_map do |bloc, gabarit|
        lignes_du_bloc(bloc.to_s).filter_map do |row|
          categorie = champ(row, champ_categorie)
          next if categorie.nil? || champ_value(categorie).blank?

          { categorie: champ_value(categorie), description: instanciate(gabarit.to_s, row).strip,
            montant: champ(row, champ_montant)&.int_value.to_i, degats: valeur(row, champ_degats) }
        end
      end
    end
  end
end
