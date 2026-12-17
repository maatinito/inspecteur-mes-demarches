# Base commune des subventions dans Grist — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Alimenter une table Grist unique, une ligne par demande de subvention, depuis huit démarches aux libellés différents.

**Architecture:** La classe `Mapping` de Baserow devient commune aux deux moteurs (`MappingColonnes`) et admet les annotations privées. `grist_sync` reçoit le bloc `mapping:`, avec la même extraction exclusive que Baserow. Une tâche rake rejoue la seule synchro Grist pour la reprise initiale.

**Tech Stack:** Ruby on Rails 7.2, RSpec, GraphQL Mes-Démarches, API REST Grist.

**Spec:** `docs/superpowers/specs/2026-12-16-base-subventions-financeurs-grist-design.md`

## Global Constraints

- Sans `mapping:`, comportement inchangé dans les deux moteurs.
- Ne pas incrémenter `version` de `GristSync` ni de `BaserowSync`.
- Ajouter `grist_sync` à une démarche ne relance rien. Modifier ensuite son `mapping:` relance toutes les tâches `when_ok` des dossiers déjà passés par cette synchro (la version d'une tâche dépend de ses paramètres). Arrêter donc le mapping d'une démarche (type de subvention, montant accordé) avant de la publier.
- Premier contrôle en réel : après la reprise de la 4113 (un dossier, sans montant accordé), la cellule « Montant accordé » doit être vide, pas à 0.
- Garde-fous non destructifs : entrée écartée, avertissement journalisé, rien de bloqué.
- Ni courriel, ni téléphone, ni IBAN, ni pièce jointe dans la table `SUBVENTIONS` (décision du 16/12/2026 : elle remplace `Demandes` partout dans ce plan ; étapes 1, 2, 4 et 5 de la tâche 5 faites).
- La table de démo `SUBVENTIONS` n'est pas modifiée.
- Avant chaque commit : `bundle exec rubocop -A <fichiers modifiés>` puis `bundle exec rake lint`.
- L'arbre de travail contient des modifications étrangères au chantier : `git add` fichier par fichier, jamais `-A`.
- Travail sur une branche `grist-mapping` issue de `dev`. Pousser sur `dev`, publier un YAML et écrire dans Grist demandent l'accord de Christian.

## Review Focus

1. Montant accordé effacé par l'agent : la cellule Grist se vide, elle ne garde pas l'ancien montant (tâche 2).
2. Montant accordé à 0 : 0 est écrit, pas une cellule vide (tâche 2).
3. Colonne renommée dans le document partagé : elle est ignorée avec un avertissement, les autres sont écrites (tâche 3).
4. « Type de subvention » non rempli à la DIREN : cellule vide, pas un choix vide ajouté à la liste (tâche 2).
5. Un dossier en erreur pendant la reprise : les suivants sont traités et l'erreur est listée (tâche 4).

## Fichiers

| Fichier | Rôle |
|---|---|
| `app/lib/mapping_colonnes.rb` (créé, remplace `mes_demarches_to_baserow/mapping.rb`) | Lecture et contrôle du bloc `mapping:`, commun aux deux moteurs |
| `app/lib/mes_demarches_to_baserow/{sync_coordinator,data_extractor}.rb`, `app/lib/baserow_sync.rb` | Utilisent la classe commune, lisent les annotations |
| `app/lib/mes_demarches_to_grist/{sync_coordinator,data_extractor}.rb`, `app/lib/grist_sync.rb` | Reçoivent le mapping |
| `app/lib/mes_demarches_to_grist/reprise.rb` (créé), `lib/tasks/grist.rake` | Reprise initiale |
| `docs/financeurs/creer_table_demandes.rb` (créé) | Création de la table |
| `docs/CONFIGURATION_GUIDE.md`, `app/lib/mes_demarches_to_baserow/README.md` | Documentation |

---

### Task 1 : Mapping commun, annotations admises (Baserow)

**Files:**
- Create: `app/lib/mapping_colonnes.rb` (par `git mv` de `app/lib/mes_demarches_to_baserow/mapping.rb`)
- Modify: `app/lib/baserow_sync.rb:8,54` ; `app/lib/mes_demarches_to_baserow/sync_coordinator.rb:126-150` ; `app/lib/mes_demarches_to_baserow/data_extractor.rb:193-218`
- Test: `spec/lib/mapping_colonnes_spec.rb` (par `git mv` de `mapping_spec.rb`), `spec/lib/mes_demarches_to_baserow/data_extractor_spec.rb:665`

**Interfaces:**
- Produces:
  - `MappingColonnes.erreurs_de_config(config) -> Array<String>` (inchangé)
  - `MappingColonnes.new(config, colonnes:, types_gabarit:, champs:, annotations:, types: {})` ; `colonnes` = `{ libellé => type }`
  - `MappingColonnes.pour_demarche(config, demarche_number, colonnes:, types_gabarit:, moteur:) -> MappingColonnes` : lit les révisions, journalise les avertissements sous `"#{moteur} mapping: démarche #{demarche_number}, …"`, lève si la démarche est illisible
  - `#entrees -> Array<Entree(colonne, stable_id, gabarit)>`, `#avertissements`
  - `MappingColonnes.index_par_stable_id(champs) -> Hash{Integer => champ}`

- [ ] **Step 1 : écrire les tests**

Dans `mapping_colonnes_spec.rb`, l'assistant `mapping(config)` construit désormais l'objet avec `colonnes: { 'Service' => 'single_select', 'Représentant nom' => 'text', 'Statuts' => 'text', 'Début de mandat' => 'date' }` et `types_gabarit: %w[text long_text single_select email url]`. Ajouter `160_001 => 'RepetitionChampDescriptor'` à `types` et `160_001 => 'Versements'` à `annotations`. Remplacer le test « ignore un stable_id d'annotation privée » par :

```ruby
it 'retient un stable_id d\'annotation privée' do
  m = mapping('Représentant nom' => 160_000)
  expect(m.entrees.map(&:stable_id)).to eq([160_000])
  expect(m.avertissements).to be_empty
end

it 'ignore un bloc répétable en annotation' do
  m = mapping('Représentant nom' => 160_001)
  expect(m.entrees).to be_empty
  expect(m.avertissements.first).to include('RepetitionChampDescriptor')
end
```

Dans le bloc « avec mapping » de `data_extractor_spec.rb`, ajouter un test « écrit une annotation privée déclarée par stable_id » : une annotation de type entier valant `3_500_000`, absente de `dossier.champs`, est écrite dans une colonne `number`.

- [ ] **Step 2 : vérifier l'échec**

Run: `bundle exec rspec spec/lib/mapping_colonnes_spec.rb spec/lib/mes_demarches_to_baserow`
Expected: FAIL, `uninitialized constant MappingColonnes`

- [ ] **Step 3 : implémenter**

- Déplacer et renommer la classe. `TYPES_GABARIT` quitte la classe pour `MesDemarchesToBaserow::SyncCoordinator::TYPES_GABARIT` (mêmes valeurs).
- Déplacer `construire_mapping`, `revisions_demarche` et `descripteurs_par_stable_id` du coordinateur Baserow dans `.pour_demarche`. `types` couvre `champ_descriptors` **et** `annotation_descriptors`. Le coordinateur appelle avec `moteur: 'BaserowSync'`.
- Déplacer `champs_par_stable_id` dans `.index_par_stable_id` ; il ignore `RepetitionChamp` et `TitreIdentiteChamp`. `extract_mapped` l'appelle sur `dossier.champs + dossier.annotations`.
- `#entree_stable_id` : retenir le `stable_id` s'il est dans `champs` ou dans `annotations`.

- [ ] **Step 4 : vérifier**

Run: `bundle exec rspec spec/lib/mapping_colonnes_spec.rb spec/lib/mes_demarches_to_baserow spec/lib/baserow_sync_spec.rb spec/lib/configurations_baserow_spec.rb`
Expected: PASS. `grep -rn "MesDemarchesToBaserow::Mapping\|mes_demarches_to_baserow/mapping" app spec lib` ne rend rien.

- [ ] **Step 5 : commit** — `refactor(sync): mapping commun aux deux moteurs, annotations privées admises`

---

### Task 2 : extraction par mapping dans Grist

**Files:**
- Modify: `app/lib/mes_demarches_to_grist/data_extractor.rb:30-58,118`
- Test: `spec/lib/mes_demarches_to_grist/data_extractor_spec.rb`

**Interfaces:**
- Consumes: `MappingColonnes#entrees`, `MappingColonnes.index_par_stable_id`
- Produces: `DataExtractor.new(field_metadata, options = {}, attachment_metadata: {}, block_columns: nil, mapping: nil, gabarit: nil)` ; `gabarit` = `->(String) { String }`. Avec un mapping, `extract_all` rend `main_table` = métadonnées système + colonnes déclarées, et `repetable_blocks` = `{}`.

- [ ] **Step 1 : écrire les tests**, dans un bloc `describe 'avec mapping'`

Colonnes : « Montant accordé » (`Int`), « Type de subvention » (`Choice`), « Service » (`Choice`), « Coût total » (`Int`). Mapping : `146_917`, `160_942`, `'DIREN'`, `154_342`.

| Test | Assertion sur `extract_all(dossier)[:main_table]` |
|---|---|
| annotation entière à 3 500 000 | `['Montant accordé']` vaut `3_500_000` |
| annotation entière à 0 | vaut `0` |
| annotation vidée (`int_value` nil) | clé présente, valeur `nil` |
| liste non remplie (`value` = `''`) | `['Type de subvention']` vaut `nil` |
| constante | `['Service']` vaut `'DIREN'` |
| champ absent du dossier | clé « Coût total » présente, valeur `nil` |
| champ homonyme d'une colonne non déclarée | clé absente |
| dossier avec un bloc répétable | `extract_all(dossier)[:repetable_blocks]` vaut `{}` |

- [ ] **Step 2 : vérifier l'échec** — `bundle exec rspec spec/lib/mes_demarches_to_grist/data_extractor_spec.rb` ; Expected: FAIL, `unknown keyword: :mapping`

- [ ] **Step 3 : implémenter** `extract_mapped(dossier) -> Hash`, sur le modèle de `MesDemarchesToBaserow::DataExtractor#extract_mapped`. Extraire de `extract_fields` la conversion selon le type de colonne (branche `Attachments` comprise) dans `valeur_pour(champ, colonne)`, utilisée par les deux chemins. `CHAMP_READ_ERRORS` : cellule laissée intacte, avertissement `GristSync mapping: …`.

- [ ] **Step 4 : vérifier** — même commande ; Expected: PASS

- [ ] **Step 5 : commit** — `feat(grist_sync): extraction par mapping`

---

### Task 3 : bloc `mapping:` dans `grist_sync`

**Files:**
- Modify: `app/lib/grist_sync.rb:27-80`, `app/lib/mes_demarches_to_grist/sync_coordinator.rb:15-78`
- Modify: `docs/CONFIGURATION_GUIDE.md:917-950`, `app/lib/mes_demarches_to_baserow/README.md`
- Test: `spec/lib/grist_sync_spec.rb`, `spec/lib/mes_demarches_to_grist/sync_coordinator_spec.rb`

**Interfaces:**
- Consumes: `MappingColonnes.pour_demarche`, `MappingColonnes.erreurs_de_config`, `DataExtractor.new(…, mapping:, gabarit:)`
- Produces: `SyncCoordinator.new(demarche_number, grist_config, options = {}, mapping: nil, gabarit: nil)` ; `SyncCoordinator::TYPES_GABARIT = %w[Text Choice]` ; `GristSync#mapping? -> Boolean`

- [ ] **Step 1 : écrire les tests**

`grist_sync_spec.rb` :
- `authorized_fields` contient `:mapping` ;
- `mapping: 'x'` produit une erreur commençant par `grist_sync : ` ;
- le coordinateur est construit avec `mapping:` et un `gabarit` de type `Proc` (reprendre `baserow_sync_spec.rb:251-262`) ; sans mapping, il est construit sans ces deux arguments.

`sync_coordinator_spec.rb`, bloc « avec un mapping » (révisions bouchonnées comme dans `mes_demarches_to_baserow/sync_coordinator_spec.rb:54-100`) :
- `{ 'Importateur' => 146_917, 'Colonne renommée' => 154_342 }` : `importateur` est écrit, et `Rails.logger` reçoit une seule fois `/GristSync mapping: démarche 1536.*Colonne renommée/` pour deux dossiers ;
- un gabarit sur une colonne `ChoiceList` est écarté ;
- sans mapping, la révision de la démarche n'est pas lue.

- [ ] **Step 2 : vérifier l'échec** — `bundle exec rspec spec/lib/grist_sync_spec.rb spec/lib/mes_demarches_to_grist/sync_coordinator_spec.rb` ; Expected: FAIL

- [ ] **Step 3 : implémenter**, en reprenant la forme de `BaserowSync` (`options_mapping`, `coordinator_for`). `colonnes` = libellé → type, depuis `@field_metadata_by_label`. `moteur: 'GristSync'`.

- [ ] **Step 4 : documenter.** Guide : la section mapping vaut pour `baserow_sync` et `grist_sync` ; les annotations sont admises ; types admis pour un gabarit dans Grist : Texte et Choix ; mise en garde sur la publication d'une annotation dans une table partagée entre services. Retirer la mention du refus des annotations (guide et README).

- [ ] **Step 5 : vérifier** — `bundle exec rspec spec/lib` ; Expected: PASS

- [ ] **Step 6 : commit** — `feat(grist_sync): bloc mapping, parité avec baserow_sync`

---

### Task 4 : reprise initiale

**Files:**
- Create: `app/lib/mes_demarches_to_grist/reprise.rb`
- Modify: `lib/tasks/grist.rake`
- Test: `spec/lib/mes_demarches_to_grist/reprise_spec.rb`

**Interfaces:**
- Consumes: `VerificationService.procedures_for(numero)`, `InspectorTask.create_tasks(config)`, `DossierActions.on_dossiers(numero, since)`, `GristSync#mapping?`
- Produces: `MesDemarchesToGrist::Reprise.new(demarche_number).call -> { traites: Integer, erreurs: Hash{Integer => String} }` ; `rake "grist:recopier[3399]"`

- [ ] **Step 1 : écrire les tests**
- seules les tâches `GristSync` avec mapping reçoivent `process` ; une autre tâche `when_ok` du même bloc n'est jamais appelée ;
- `Demarche#checked_at` et le nombre de `Check` sont inchangés ;
- deux dossiers, le premier lève `'panne'` : le second est traité, le résultat vaut `{ traites: 1, erreurs: { 1 => 'panne' } }` ;
- aucune tâche concernée : lève `ArgumentError` avec le numéro de la démarche.

- [ ] **Step 2 : vérifier l'échec** — `bundle exec rspec spec/lib/mes_demarches_to_grist/reprise_spec.rb` ; Expected: FAIL

- [ ] **Step 3 : implémenter.** `since` = `VerificationService::EPOCH`. Les dossiers supprimés par l'usager (`date_suppression_par_usager` présente) sont sautés. La tâche rake affiche le nombre traité, liste les erreurs et sort en code 1 s'il y en a.

- [ ] **Step 4 : vérifier** — `bundle exec rspec spec/lib` ; Expected: PASS

- [ ] **Step 5 : commit** — `feat(grist): reprise des dossiers existants par la seule synchro Grist`

---

### Task 5 : table et configuration

**Files:**
- Create: `docs/financeurs/creer_table_demandes.rb`
- Modify (hors Git) : `storage/configurations/ignored/djs_subvention_sport.yml`, `storage/configurations/dlnuf_financeurs.yml`

- [ ] **Step 1 : écrire le script** `creer_table_demandes.rb`, lancé par `rails runner`. Il s'arrête si `Demandes` existe déjà, sinon appelle `Grist::Config.client.create_tables('irYQodVUenjUA18Lb8P3my', …)`.

| Libellé | Id | Type |
|---|---|---|
| Dossier | `Dossier` | Int |
| Statut | `statut` | Choice |
| Date de dépôt / de passage en instruction / de traitement | `date_de_depot`, `date_de_passage_en_instruction`, `date_de_traitement` | `DateTime:Pacific/Tahiti` |
| Numéro TAHITI, Raison sociale | `numero_tahiti`, `raison_sociale` | Text |
| Service, Démarche | `service`, `demarche` | Choice |
| Type de subvention | `type_de_subvention` | Choice (Fonctionnement, Investissement) |
| Intitulé du projet, Description du projet | `intitule_du_projet`, `description_du_projet` | Text |
| Coût total, Montant demandé, Montant accordé | `cout_total`, `montant_demande`, `montant_accorde` | Int |
| Montant attribué | `montant_attribue` | Int, formule `None if $statut in ("refuse", "sans_suite") else $montant_accorde` |
| Année | `annee` | Int, formule `$date_de_depot.year + (1 if $date_de_depot.month >= 9 else 0) if $date_de_depot else None` |
| N° TAHITI entreprise | `numero_tahiti_entreprise` | Text, formule `($numero_tahiti or "")[:6]` |

- [ ] **Step 2 : avec l'accord de Christian, créer la table**, puis relire ses colonnes par l'API : 18 colonnes, aucune « Email usager ».

- [ ] **Step 3 : écrire les YAML.** Partir de la version de `deployment/robot-mes-demarches-staging/configurations/` si elle diffère de `storage/`. Ancre commune par fichier :

```yaml
demandes_grist: &demandes_grist
  etat_du_dossier: [en_construction, en_instruction, accepte, sans_suite, refuse]
  grist:
    doc_id: irYQodVUenjUA18Lb8P3my
    table_id: SUBVENTIONS
```

Pas de `continuer_si_erreur` : l'erreur remonte, `VerificationService#apply_task` la limite à cette tâche et le dossier est repris plus tard. Ajouter en dernière position de `when_ok` une tâche `grist_sync` pour 3337, 3399, 3485, 4113, 4046, 3742, 4016 et 3238, avec les identifiants du tableau de la spec. Valeurs de « Démarche » : les noms de ce tableau, par exemple `Sport-Invest (3399)`. Valeurs de « Service » : Sport, DIREN, SPAJ, Santé, DSFE. « Type de subvention » = Fonctionnement pour 4016 et 3238 ; ne pas le déclarer pour 4046 et 3742. Ne pas déclarer « Coût total » pour 3337.

**SPAJ (4046, 3742) et DSFE (3238) : ne pas les lancer** avant d'avoir le type de subvention du SPAJ et l'annotation du montant accordé de la DSFE.

- [ ] **Step 4 : essai local** — `bundle exec rake "grist:recopier[4016]"` (Santé) ; Expected : 61 traités (ou le nombre de dossiers du jour), 0 erreur, aucun avertissement `GristSync mapping` dans le journal.

- [ ] **Step 5 : commit** du script — `docs(financeurs): script de création de la table Demandes`

---

### Task 6 : mise en service en staging

Chaque étape attend l'accord de Christian.

- [ ] **Step 1** : fusionner `grist-mapping` dans `dev`, pousser, attendre la CI verte et le redéploiement du robot de staging.
- [ ] **Step 2** : copier les deux YAML dans `deployment/robot-mes-demarches-staging/configurations/`, vérifier avec `mc diff`, lancer `deployment/mirror_staging.sh`.
- [ ] **Step 3** : sur le robot de staging, lancer `grist:recopier` pour les autres démarches lancées (3337, 3399, 3485, 4113).
- [ ] **Step 4 : contrôler** chaque démarche : nombre de lignes = nombre de dossiers Mes-Démarches ; somme de « Montant accordé » identique ; « Montant attribué » vide sur tous les refusés et sans suite.
- [ ] **Step 5** : dans Grist, créer deux tableaux croisés sur « Montant attribué » : par service et type, et par « N° TAHITI entreprise ».
- [ ] **Step 6** : modifier un montant accordé sur un dossier d'essai et vérifier sa mise à jour au passage suivant.

Suites, hors de ce plan : type de subvention du SPAJ, de la Santé et de la DSFE ; annotation du montant accordé dans la 3238 ; règle de purge à 3 ou 5 ans dans Grist.
