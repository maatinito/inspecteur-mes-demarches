# frozen_string_literal: true

# Crée la table « Demandes » (base commune des subventions) dans le document Grist des financeurs.
# Usage : bundle exec rails runner docs/financeurs/creer_table_demandes.rb [--creer]
# Sans --creer, affiche les colonnes sans rien écrire. S'arrête si la table existe déjà.

DOC = 'irYQodVUenjUA18Lb8P3my'
TABLE = 'Demandes'
DATE_HEURE = 'DateTime:Pacific/Tahiti'

# Les libellés des métadonnées (Statut, Date de dépôt…) sont ceux que le robot remplit. La table est
# partagée entre services : ne pas y ajouter de colonne « Email usager », le robot la remplirait.
COLONNES = [
  ['Dossier', 'Dossier', 'Int'],
  ['Statut', 'statut', 'Choice'],
  ['Date de dépôt', 'date_de_depot', DATE_HEURE],
  ['Date de passage en instruction', 'date_de_passage_en_instruction', DATE_HEURE],
  ['Date de traitement', 'date_de_traitement', DATE_HEURE],
  ['Numéro TAHITI', 'numero_tahiti', 'Text'],
  ['Raison sociale', 'raison_sociale', 'Text'],
  ['Service', 'service', 'Choice'],
  ['Démarche', 'demarche', 'Choice'],
  ['Type de subvention', 'type_de_subvention', 'Choice', { choices: %w[Fonctionnement Investissement] }],
  ['Intitulé du projet', 'intitule_du_projet', 'Text'],
  ['Description du projet', 'description_du_projet', 'Text', { wrap: true }],
  ['Coût total', 'cout_total', 'Int'],
  ['Montant demandé', 'montant_demande', 'Int'],
  ['Montant accordé', 'montant_accorde', 'Int']
].freeze

# Une demande déposée à partir du 1er septembre (heure de Tahiti) compte pour l'année suivante.
FORMULES = [
  ['Montant attribué', 'montant_attribue', 'Int', 'None if $statut in ("refuse", "sans_suite") else $montant_accorde'],
  ['Année', 'annee', 'Int', '$date_de_depot.year + (1 if $date_de_depot.month >= 9 else 0) if $date_de_depot else None'],
  ['N° TAHITI entreprise', 'numero_tahiti_entreprise', 'Text', '($numero_tahiti or "")[:6]']
].freeze

colonnes = COLONNES.map do |label, id, type, options|
  fields = { label:, type: }
  fields[:widgetOptions] = options.to_json if options
  { id:, fields: }
end
colonnes += FORMULES.map { |label, id, type, formula| { id:, fields: { label:, type:, isFormula: true, formula: } } }

client = Grist::Config.client
tables = client.list_tables(DOC)['tables'].pluck('id')
puts "Tables du document : #{tables.join(', ')}"
abort "La table #{TABLE} existe déjà, rien n'est créé." if tables.include?(TABLE)

if ARGV.include?('--creer')
  client.create_tables(DOC, { tables: [{ id: TABLE, columns: colonnes }] })
  puts "Table #{TABLE} créée."
  client.list_columns(DOC, TABLE)['columns'].each { |c| puts "  #{c['id']} : #{c['fields'].values_at('label', 'type', 'isFormula', 'formula').inspect}" }
else
  puts "#{colonnes.size} colonnes à créer (relancer avec --creer) :"
  colonnes.each { |c| puts "  #{c[:id]} : #{c[:fields].values_at(:label, :type, :formula).compact.inspect}" }
end
