# Sinistre CATANAT (3893) : une zone « Souscrit et déclaré » par partie — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** remplacer, dans les annotations de la 3893, les blocs souscrit / déclaré des parcelles, de l'élevage et de l'apiculture par une zone de texte « Souscrit et déclaré <partie> », renommer les deux zones existantes (cultures, équipements), et adapter le robot, la configuration et la fiche de contrôle terrain.

**Architecture :** un module `Catanat::SouscritDeclare` porte la mise en forme commune (`rubrique`). Chaque partie a sa tâche : `Catanat::ParcellesSinistrees` (nouvelle, hérite de `TeFenuaParcelles` pour la carte), `Catanat::ElevagesSinistres` (étendue avec le souscrit), `Catanat::ApicultureSinistree` (nouvelle, petite), `CulturesSinistrees` et `EquipementsSinistres` (colonnes renommées). Le brouillon de la 3893 est modifié par l'API GraphQL de mes-démarches.

**Tech Stack :** Rails, RSpec, GraphQL Mes-Démarches (mutations `demarche*Champ`), YAML de configuration, modèle Word Sablon (`publipostage_v3`).

**Spec :** `docs/superpowers/specs/2026-12-08-catanat-souscrit-et-declare-design.md`.

## Global Constraints

- Branche `dev` (le travail du matin, non commité, est repris dans la tâche 1). Pas de push sans accord de Jean-Michel.
- Avant chaque commit : `bundle exec rubocop -A` puis `bundle exec rake lint` (CLAUDE.md).
- Format des zones, exact :
  `"Souscrit :\n - a\n - b\nEndommagé :\n - c"` (titre, « : », puis une ligne « ` - `élément » par élément).
- Libellés exacts des annotations : « Souscrit et déclaré Parcelles », « Souscrit et déclaré Cultures », « Souscrit et déclaré Élevage », « Souscrit et déclaré Apiculture », « Souscrit et déclaré Équipements et bâtiments ».
- Monter `version` de chaque tâche dont la sortie change.
- Ne jamais toucher à la 3335 (démarche ni configuration) ni à la configuration de production (désactivée : `demarches: []`).
- Écritures dans mes-démarches : seulement sur le brouillon de la 3893 et ses dossiers de test (690725 et celui que Jean-Michel crée, rattaché à l'inscription 691250).
- `TeFenuaParcelles` garde son comportement (specs existantes vertes sans modification).

## Review Focus

1. Inscription liée sans le bloc ou le champ attendu (ancienne inscription, lien vide) : la zone s'écrit quand même avec « aucune … » plutôt que de lever une exception. Testé dans les tâches 2, 3, 4.
2. Type d'élevage écrit différemment entre 3893 et 3335 (« Type d’élevage », accents, apostrophe) : rapproché par `option_equivalente`. Testé tâche 2.
3. Même type d'élevage sur plusieurs lignes de l'inscription (chèvres 120 + 34 bio sur la 691250) : effectifs additionnés. Testé tâche 2.
4. Carte sans parcelle sélectionnée ou zone dessinée hors cadastre : ligne « aucune parcelle sélectionnée sur la carte » ou « Zone sélectionnée - … m² ». Testé tâche 3.
5. Relance sans changement : aucune écriture (valeur identique), pas de `dossier_updated`. Testé tâches 3 et 4.

---

### Task 1 : module commun, colonnes renommées, surfaces retirées des cultures

**Files :**
- Create : `app/lib/catanat/souscrit_declare.rb`
- Modify : `app/lib/catanat/pertes_regroupees.rb` (retirer `rubrique`, inclure le module, remettre le commentaire « Une ligne qui n'a plus de perte déclarée… » au-dessus de `avertir_ligne_retiree`)
- Modify : `app/lib/catanat/cultures_sinistrees.rb`, `app/lib/catanat/equipements_sinistres.rb`
- Test : `spec/lib/catanat/souscrit_declare_spec.rb`, `spec/lib/catanat/cultures_sinistrees_spec.rb`, `spec/lib/catanat/equipements_sinistres_spec.rb`

**Interfaces :**
- Produces : `Catanat::SouscritDeclare#rubrique(titre, elements) -> String` (privée) et `#souscrit_et_endommage(souscrit, endommage) -> String` = `"#{rubrique('Souscrit', souscrit)}\n#{rubrique('Endommagé', endommage)}"` ; `souscrit` et `endommage` sont des `Array<String>`.

- [ ] **Step 1 : tests.** `souscrit_declare_spec` : `souscrit_et_endommage(['a', 'b'], ['c'])` == `"Souscrit :\n - a\n - b\nEndommagé :\n - c"`. Dans les specs cultures / équipements : remplacer le libellé « Souscrit et déclaré » par `'Souscrit et déclaré Cultures'` / `'Souscrit et déclaré Équipements et bâtiments'` ; dans cultures, supprimer l'exemple « writes the total damaged surface… » (le calcul passe à la tâche 3).
- [ ] **Step 2 :** `bundle exec rspec spec/lib/catanat` → échecs attendus (module absent, libellés).
- [ ] **Step 3 : implémenter.** Module inclus par `PertesRegroupees` ; `COLONNES` renommées ; `CulturesSinistrees` perd `champ_surfaces`, `ecrit_surfaces` et la surcharge d'`ecrit_pertes` ; les deux tâches utilisent `souscrit_et_endommage`. `version` : cultures `super + 7`, équipements `super + 5`.
- [ ] **Step 4 :** `bundle exec rspec spec/lib/catanat` → vert.
- [ ] **Step 5 : commit** (rubocop -A, lint), avec la spec et ce plan (`docs/superpowers/`) : `feat(catanat): sinistre — zone souscrit / endommagé en liste, colonnes nommées par partie` (mentionne #1111).

### Task 2 : élevage — souscrit de l'inscription

**Files :**
- Modify : `app/lib/catanat/elevages_sinistres.rb`
- Test : `spec/lib/catanat/elevages_sinistres_spec.rb`

**Interfaces :**
- Consumes : `souscrit_et_endommage` (tâche 1), `lignes_du_bloc`, `valeur`, `option_equivalente` (`EcritureBloc`).
- Produces : `COLONNES = ["Catégorie d'animaux", 'Souscrit et déclaré Élevage']` ; nouveau paramètre autorisé `champ_souscrit` (bloc de l'inscription, colonnes « Type d’élevage », « Effectif », « Bio »).

- [ ] **Step 1 : tests** (`champ_souscrit: "N° du dossier d'inscription CATANAT.Elevage"`, inscription en double comme `cultures_sinistrees_spec` : lignes chèvres 120 bio, chèvres 34 bio, porcs 18 non bio, avec la colonne « Type d’élevage » en apostrophe typographique et une valeur « Chevres bouclees » pour l'une des lignes) ; pertes : chèvres 10 bio + 5 non bio, bovins 2.
  - ligne chèvres : `"Souscrit :\n - 154 animaux, dont 154 en bio\nEndommagé :\n - Bio : 10 animaux\n - Non bio : 5 animaux"` ;
  - ligne bovins : `"Souscrit :\n - aucun élevage de ce type\nEndommagé :\n - Non bio : 2 animaux"` ;
  - 1 animal au singulier : `" - Non bio : 1 animal"` ;
  - sans `champ_souscrit` ou bloc introuvable : « aucun élevage de ce type » ;
  - « never writes the animals kept by the instructor » conservé.
- [ ] **Step 2 :** rspec → échecs.
- [ ] **Step 3 : implémenter** ; « Bio » souscrit = `valeur(row, 'Bio') == 'true'` ; « Effectif » = `to_i`. `version` `super + 2`.
- [ ] **Step 4 :** rspec vert.
- [ ] **Step 5 : commit** `feat(catanat): sinistre — souscrit et déclaré de l'élevage`.

### Task 3 : parcelles — nouvelle tâche `catanat/parcelles_sinistrees`

**Files :**
- Create : `app/lib/catanat/parcelles_sinistrees.rb`
- Test : `spec/lib/catanat/parcelles_sinistrees_spec.rb`

**Interfaces :**
- Consumes : `TeFenuaParcelles` (hérite : `geo_areas`, `infos`, `compose` ; `@params[:champ]` = la carte, `@params[:composition]`), `Catanat::SouscritDeclare`, `SetAnnotationValue.set_value(dossier, instructeur, label, valeur) -> bool`.
- Produces : `Catanat::ParcellesSinistrees < TeFenuaParcelles`. Paramètres : requis `champ` (carte), `champ_destination` ; facultatifs `composition`, `parcelles_souscrites` (bloc de l'inscription, colonne « Parcelle »), `surface_souscrite` (chemin d'un champ texte), `champ_cultures` (bloc « Culture sinistrée » ; colonnes « Culture bio ? », « Surface détruite (m²) »). `required_fields` ne contient plus `bloc_destination`.

- [ ] **Step 1 : tests** (stub `allow(controle).to receive(:geo_areas).and_return([rh30])`, double de RH30 repris de `te_fenua_parcelles_spec`, composition `["{titre}", "{Surface (en m²)} m²", "{Ile}", "{Commune associée}"]`) ; `SetAnnotationValue.set_value` reçoit pour « Souscrit et déclaré Parcelles » :
  ```
  Souscrit :
   - Parcelle A2218 (HIVA OA) - 1496 m² - Hiva Oa - ATUONA
   - Surface cultivée : 350 m² dont 0 m² en bio
  Endommagé :
   - Parcelle RH30 (MOOREA MAIAO) - 14411 m² - Moorea - HAAPITI
   - Surfaces endommagées : 1865 m² dont 100 m² en bio
  ```
  (cultures : 100 bio + 200 + 1540 + 25 non bio). Cas : aucun souscrit → « aucune parcelle souscrite » (et pas de ligne surface si elle est vide) ; carte vide → « aucune parcelle sélectionnée sur la carte » ; aucune culture → pas de ligne « Surfaces endommagées » ; `set_value` renvoie faux → `dossier_updated?` faux.
- [ ] **Step 2 :** rspec → échecs.
- [ ] **Step 3 : implémenter** `process` (écrit une valeur texte, ne touche aucun bloc). `version` `super + 1`.
- [ ] **Step 4 :** `bundle exec rspec spec/lib/catanat spec/lib/te_fenua_parcelles_spec.rb` → vert.
- [ ] **Step 5 : commit** `feat(catanat): sinistre — souscrit et déclaré des parcelles`.

### Task 4 : apiculture — nouvelle tâche `catanat/apiculture_sinistree`

Le gabarit de `set_field` ne convient pas : le libellé « Apiculture bio ? » contient « ? », que `parse_and_evaluate_ternary` prend pour l'opérateur.

**Files :**
- Create : `app/lib/catanat/apiculture_sinistree.rb`
- Test : `spec/lib/catanat/apiculture_sinistree_spec.rb`

**Interfaces :**
- Produces : `Catanat::ApicultureSinistree < FieldChecker` ; requis `champ_destination` ; facultatifs `champ_souscrit` (défaut `"N° du dossier d'inscription CATANAT.Nombre de ruches (copie)"`), `champ_ruches` (défaut « Nombre de ruches et ruchettes avec colonies perdues »), `champ_bio` (défaut « Apiculture bio ? »).

- [ ] **Step 1 : tests.** 52 souscrites, 5 perdues, bio coché → `"Souscrit :\n - 52 ruches\nEndommagé :\n - 5 ruches et ruchettes avec colonies (bio)"` ; non bio → sans « (bio) » ; souscrit vide → « aucune ruche souscrite » ; perdues vide ou 0 → « aucune ruche déclarée » ; valeur inchangée → pas de `dossier_updated`.
- [ ] **Step 2 :** rspec → échecs.
- [ ] **Step 3 : implémenter.**
- [ ] **Step 4 :** rspec vert.
- [ ] **Step 5 : commit** `feat(catanat): sinistre — souscrit et déclaré de l'apiculture`.

### Task 5 : brouillon de la 3893 (API mes-démarches)

Script jetable dans le scratchpad (non commité), lancé par `bin/rails runner`. Écrit sur mes-démarches : à lancer seulement une fois les tâches 1 à 4 vertes.

- [ ] **Step 1 : relire** les expressions des formules (`FormuleChampDescriptor.expression`) et les conditions du brouillon : aucune ne cite un champ à supprimer. Sinon, s'arrêter et demander à Jean-Michel.
- [ ] **Step 2 : ajouter** (`demarcheAjouterChamp`, Textarea, non obligatoire) : « Souscrit et déclaré Parcelles » avant la section « Indemnisation » des cultures, condition « Dégâts sur les cultures » = oui ; « Souscrit et déclaré Élevage » dans « Élevages indemnisés » après « Catégorie d'animaux » ; « Souscrit et déclaré Apiculture » dans la section Apiculture conservée (celle d'« Apiculture bio »), avant « Apiculture bio », condition « Dégâts sur l'apiculture (ruches) » = oui.
- [ ] **Step 3 : renommer** (`demarcheModifierChamp`) les colonnes « Souscrit et déclaré » de « Cultures indemnisées » et de « Équipements et bâtiments indemnisés ».
- [ ] **Step 4 : supprimer** (`demarcheSupprimerChamp`) : sections « Parcelles », « Souscrit », « Déclaré » des cultures et leurs 4 champs ; section « Souscrit » et bloc « Élevages (souscrit) » ; colonnes « Animaux déclarés non bio / bio » ; la section « Apiculture » en double avec ses deux champs, la section « Souscrit » de l'apiculture et son champ, « Ruches déclarées » restant.
- [ ] **Step 5 : vérifier** `bin/describe_demarche 3893 --brouillon` : la partie annotations correspond au tableau de la spec ; plus de libellé en double.

### Task 6 : configuration `dag_catanat_sinistre.yml`

**Files :** `storage/configurations/dag_catanat_sinistre.yml` (non versionné), copie dans `deployment/robot-mes-demarches-staging/configurations/`.

- [ ] **Step 1 : modifier** selon la section « Configuration » de la spec : retirer les 6 recopies ; ajouter `catanat/parcelles_sinistrees` (`champ: "Parcelle(s) sinistrée(s)"`, `champ_destination: "Souscrit et déclaré Parcelles"`, composition actuelle, `parcelles_souscrites: "N° du dossier d'inscription CATANAT.Parcelles cultivées"`, `surface_souscrite: "N° du dossier d'inscription CATANAT.Surface cultivée (copie)"`, `champ_cultures: "Culture sinistrée"`) après `catanat/cultures_sinistrees` (sans `champ_surfaces`) ; `champ_souscrit: "N° du dossier d'inscription CATANAT.Elevage"` sur `catanat/elevages_sinistres` ; `catanat/apiculture_sinistree` (`champ_destination: "Souscrit et déclaré Apiculture"`) ; `publipostage_v3` : `souscrit_declare_parcelles`, `souscrit_declare_apiculture`, colonnes renommées, retrait des 7 colonnes ; en-tête mis à jour.
- [ ] **Step 2 : vérifier** `ruby -ryaml -e "YAML.load_file('storage/configurations/dag_catanat_sinistre.yml', aliases: true)"` puis `bundle exec rake "dossiers:check[690725]"` : pas d'erreur ; relire les annotations (zones Parcelles, Cultures, Élevage, Équipements).
- [ ] **Step 3 :** copier vers `deployment/robot-mes-demarches-staging/configurations/` ; `diff -q` identique. Ne pas toucher la copie de production.

### Task 7 : fiche de contrôle terrain (Word)

**Files :** `storage/models/dag/catanat/fiche_controle_terrain.docx` (skill `anthropic-skills:docx`), copie dans `deployment/robot-mes-demarches-staging/models/dag/catanat/`.

- [ ] **Step 1 :** remplacer les champs de fusion `sau_souscrite`, `parcelles_souscrites`, `parcelles_sinistrees` (tableau), `surfaces_endommagees`, `elevages_souscrits`, `ruches_souscrites`, `ruches_declarees` par `souscrit_declare_parcelles` (suivi d'une seule case « Constat – À remplir sur place ») et `souscrit_declare_apiculture` ; renommer les colonnes des tableaux cultures, élevages, équipements (les colonnes « Animaux déclarés » deviennent « Souscrit et déclaré Élevage »).
- [ ] **Step 2 :** `bin/nettoyer_modele storage/models/dag/catanat/fiche_controle_terrain.docx` ; copier vers le dossier de staging.

### Task 8 : recette

- [ ] **Step 1 :** 690725 : `rake "dossiers:check[690725]"`, relire toutes les zones.
- [ ] **Step 2 :** dossier de test créé par Jean-Michel (rattaché à 691250) : mêmes vérifications, élevage (chèvres bio et non bio, type non souscrit) et apiculture (bio).
- [ ] **Step 3 :** fiche de contrôle : demander à Jean-Michel de passer un dossier de test en instruction (ou l'accord pour `dossierPasserEnInstruction` puis retour en construction) ; relancer, ouvrir le PDF, vérifier les zones et la case « Constat » unique ; relire après passage éventuel du robot de staging.
- [ ] **Step 4 :** commenter #1111 (résultat, ce qui reste : mirror staging, image dev), mettre à jour sa description (format et périmètre élargi).
