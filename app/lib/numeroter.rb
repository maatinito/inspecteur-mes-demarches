# frozen_string_literal: true

# Attribue un numéro d'ordre annuel à un dossier (ex. numéro de carte professionnelle).
#
#   - numeroter:
#       champ: Carte professionnelle   # annotation entière à remplir
#       annee: Début de validité       # annotation date : la série repart à 1 chaque année
#
# N'agit que si `champ` est vide et `annee` renseignée. Aucun compteur n'est conservé : le plus
# haut numéro de l'année est relu dans Mes-Démarches par une requête qui ne remonte que ces deux
# annotations, une seule fois par passage du robot et seulement s'il y a un numéro à attribuer,
# puis incrémenté en mémoire pour les dossiers suivants du même passage.
# La série est propre à la démarche. Un numéro saisi à la main pendant le passage peut créer un
# doublon : la tâche ne garantit pas l'unicité.
class Numeroter < FieldChecker
  TOUS_LES_ETATS = %w[en_construction en_instruction accepte sans_suite refuse].freeze

  Queries = MesDemarches::Client.parse <<-GRAPHQL
    query Numeros($demarche: Int!, $after: String, $champ: ID!, $annee: ID!) {
      demarche(number: $demarche) {
        dossiers(first: 100, after: $after) {
          pageInfo { endCursor hasNextPage }
          nodes {
            number
            numero: annotations(id: $champ) { stringValue }
            annee: annotations(id: $annee) { ... on DateChamp { dateValue: value } }
          }
        }
      }
    }
  GRAPHQL

  def version
    super + 1
  end

  def required_fields
    %i[champ annee]
  end

  def initialize(params)
    super
    @states = Set.new(TOUS_LES_ETATS) if @params[:etat_du_dossier].blank?
    @dernier_numero = {}
  end

  def process(demarche, dossier)
    super
    return unless must_check?(dossier)

    cible = param_annotation(:champ, warn_if_empty: false)
    date = param_annotation(:annee, warn_if_empty: false)
    if cible.nil? || date.nil?
      Rails.logger.error("Dossier #{dossier.number} : annotation '#{@params[:champ]}' ou '#{@params[:annee]}' absente, numeroter ignoré.")
      return
    end
    annee = annee_de(date)
    return if annee.nil? || cible.string_value.present?

    numero = suivant(dossier.number, cible.id, date.id, annee)
    return unless SetAnnotationValue.set_value(@dossier, @demarche.instructeur, @params[:champ], numero)

    @dernier_numero[annee] = numero
    dossier_updated(@dossier)
  end

  private

  def annee_de(annotation)
    valeur = annotation.respond_to?(:date_value) ? annotation.date_value : nil
    valeur.present? ? Date.iso8601(valeur.to_s[0, 10]).year : nil
  rescue Date::Error
    nil
  end

  def suivant(numero_dossier, id_champ, id_annee, annee)
    @dernier_numero[annee] ||= plus_haut_numero(numero_dossier, id_champ, id_annee, annee)
    @dernier_numero[annee] + 1
  end

  # Les numéros non numériques (anciennes saisies « DEROG-002 ») valent 0 et sont donc ignorés.
  def plus_haut_numero(numero_dossier, id_champ, id_annee, annee)
    plus_haut = 0
    curseur = nil
    loop do
      resultat = MesDemarches.query(Queries::Numeros, variables: { demarche: @demarche.id, after: curseur, champ: id_champ, annee: id_annee })
      raise StandardError, "numeroter : #{resultat.errors.messages.values.join(',')}" if resultat.errors.present?

      page = resultat.data.demarche.dossiers
      page.nodes.each do |d|
        next if d.number == numero_dossier || annee_de(d.annee.first) != annee

        plus_haut = [plus_haut, d.numero.first&.string_value.to_s[/\A\s*\d+\s*\z/].to_i].max
      end
      break unless page.page_info.has_next_page

      curseur = page.page_info.end_cursor
    end
    plus_haut
  end
end
