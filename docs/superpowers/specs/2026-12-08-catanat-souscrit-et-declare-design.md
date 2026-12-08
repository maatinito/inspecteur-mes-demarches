# Sinistre CATANAT (3893) : une zone « Souscrit et déclaré » par partie

Date : 2026-12-08 — Tâche lexi-hoe #1111 (élargie) — Décidé avec Jean-Michel Mayan.

## Intention

La page d'instruction de la démarche 3893 (déclaration de sinistre CATANAT) est
trop longue. Pour chaque partie, le souscrit (repris de l'inscription 3335 liée)
et le déclaré occupent des blocs séparés. Le 2026-12-07, on les a réunis dans une
zone de texte pour les cultures (une ligne par famille) et les équipements et
bâtiments (une ligne par catégorie). Le 2026-12-08, Jean-Michel étend la même
approche à toutes les parties : parcelles, élevage, apiculture. Cette décision
remplace celles du 2026-12-07 (« élevage et apiculture inchangés », « Parcelles
cultivées (souscrit) et Surface cultivée (souscrit) conservés »).

Succès : l'instructeur lit, pour chaque partie, une seule zone qui met côte à côte
ce qui a été souscrit et ce qui est endommagé, et la page est nettement plus
courte.

## Format commun (déjà en place pour cultures et équipements, non commité)

Méthode `rubrique(titre, elements)` de `Catanat::PertesRegroupees` :

```
Souscrit :
 - <élément>
 - <élément>
Endommagé :
 - <élément>
```

Le titre « Endommagé » remplace « Déclaré » (choix de Jean-Michel). Une rubrique
vide affiche un élément explicite (« aucune culture de cette famille », etc.).

## Ce qui change dans le brouillon de la 3893 (annotations privées)

| Partie | Supprimé | Ajouté / renommé |
|---|---|---|
| Parcelles (en tête de la partie Cultures) | Sections « Parcelles », « Souscrit », « Déclaré » ; « Parcelles cultivées (souscrit) » (bloc), « Surface cultivée (souscrit) », « Parcelles sinistrées » (bloc), « Surfaces endommagées » | Zone **« Souscrit et déclaré Parcelles »** (Textarea), placée juste avant la section « Indemnisation » des cultures, même condition d'affichage (« Dégâts sur les cultures » = oui) |
| Cultures | — | Colonne « Souscrit et déclaré » de « Cultures indemnisées » renommée **« Souscrit et déclaré Cultures »** |
| Élevage | Section « Souscrit » et bloc « Élevages (souscrit) » ; colonnes « Animaux déclarés non bio » et « Animaux déclarés bio » de « Élevages indemnisés » | Colonne **« Souscrit et déclaré Élevage »** (Textarea) dans « Élevages indemnisés », après « Catégorie d'animaux » |
| Apiculture | Les deux sections « Apiculture » en double et leur contenu de souscrit / déclaré : « Nombre de ruches (souscrit) » (les deux, Textarea et IntegerNumber), « Ruches déclarées » (les deux), la section « Souscrit » | Zone **« Souscrit et déclaré Apiculture »** (Textarea) dans la section Apiculture qui reste, avant « Apiculture bio ». Restent : « Apiculture bio », « Ruches retenues » et les formules |
| Équipements et bâtiments | — | Colonne « Souscrit et déclaré » renommée **« Souscrit et déclaré Équipements et bâtiments »** (choix de Claude : nom de la section). « Montant déclaré (F) » est conservé |

Contrainte : la 3893 n'est pas publiée (que des dossiers de test) : on modifie le
brouillon directement, par l'API GraphQL de mes-démarches (mutations
`demarcheModifierChamp`, `demarcheAjouterChamp`, suppression de champ), comme le
2026-12-07. La 3335 est publiée : ni sa démarche ni sa configuration ne sont
touchées.

Formules et conditions (vérifié le 2026-12-08 par `FormuleChampDescriptor.expression`,
que l'API expose) : aucune formule ni condition d'affichage du brouillon n'utilise
un champ supprimé. L'élevage et l'apiculture ne dépendent que de « Animaux
retenus … », « Ruches retenues » et « Apiculture bio ». Relire les expressions
juste avant les suppressions, au cas où le brouillon aurait changé entre-temps.
Mutations disponibles : `demarcheAjouterChamp` (`parentStableId`,
`apresStableId`), `demarcheModifierChamp`, `demarcheSupprimerChamp`,
`demarcheDeplacerChamp`, `demarcheDefinirCondition`.

## Ce que le robot écrit

### Parcelles — nouvelle tâche `catanat/parcelles_sinistrees`

```
Souscrit :
 - Parcelle A2218 (HIVA OA) - 1496 m² - Hiva Oa - ATUONA
 - Parcelle BE19 (NUKU HIVA) - 109292 m² - Nuku Hiva - TAIOHAE
 - Surface cultivée : 350 m² dont 0 m² en bio
Endommagé :
 - Parcelle RH26 (MOOREA-MAIAO) - 7203 m² - Moorea - HAAPITI
 - Surfaces endommagées : 1865 m² dont 100 m² en bio
```

- Souscrit : chaque ligne du bloc « Parcelles cultivées » de l'inscription liée
  (colonne « Parcelle », déjà composée par la 3335), puis « Surface cultivée
  (copie) » de l'inscription.
- Endommagé : les parcelles sélectionnées sur la carte « Parcelle(s)
  sinistrée(s) », composées comme aujourd'hui par `te_fenua_parcelles`
  (`["{titre}", "{Surface (en m²)} m²", "{Ile}", "{Commune associée}"]`), puis
  le total des surfaces détruites du bloc « Culture sinistrée » (« N m² dont M m²
  en bio », calcul actuel de `CulturesSinistrees#ecrit_surfaces`).
- Réutiliser le code de `TeFenuaParcelles` (calcul de surface, composition,
  chargement des géométries) sans dupliquer : extraire ce qu'il faut ou
  composer, au choix du builder. `TeFenuaParcelles` sert à d'autres démarches
  (dont la 3335) : son comportement ne change pas.
- Le paramètre `champ_surfaces` de `CulturesSinistrees` et son écriture
  disparaissent (seule la 3893 l'utilise).
- Vides : « aucune parcelle souscrite », « aucune parcelle sélectionnée sur la
  carte » ; une surface absente n'ajoute pas sa ligne.

### Élevage — `catanat/elevages_sinistres` étendue

Une ligne par type d'animal sinistré (inchangé) ; colonnes écrites :
« Catégorie d'animaux », « Souscrit et déclaré Élevage ».

```
Souscrit :
 - 12 animaux, dont 0 en bio
Endommagé :
 - Bio : 10 animaux
 - Non bio : 5 animaux
```

- Souscrit : lignes du bloc « Elevage » de l'inscription liée dont le « Type
  d’élevage » (apostrophe typographique dans la 3335) correspond au type, via
  `option_equivalente` ; somme de « Effectif », et des effectifs dont « Bio » est
  coché. Aucune ligne : « aucun élevage de ce type ». Nouveau paramètre,
  comme `champ_souscrit` des cultures.
- Endommagé : une ligne par mode présent, bio d'abord.
- « Animaux retenus non bio / bio » (saisis par l'instructeur) ne sont jamais
  écrits, comme aujourd'hui.

### Apiculture — `set_field`, sans nouveau code

```
Souscrit :
 - 12 ruches
Endommagé :
 - 5 ruches et ruchettes avec colonies (bio)
```

- Souscrit : « N° du dossier d'inscription CATANAT.Nombre de ruches (copie) ».
- Endommagé : « Nombre de ruches et ruchettes avec colonies perdues », suivi de
  « (bio) » si « Apiculture bio ? » est coché.
- Le `set_field` qui recopie « Apiculture bio ? » dans « Apiculture bio » reste.
- Si le gabarit de `set_field` ne sait pas produire ce texte (retours à la
  ligne, condition bio), une petite tâche Catanat est acceptable.

### Cultures et équipements

Seuls les noms de colonnes changent (`COLONNES`). Monter `version` de chaque
tâche dont la sortie change.

## Configuration `dag_catanat_sinistre.yml`

- Retirer : `daf/copy_order` vers « Parcelles cultivées (souscrit) »,
  `set_field` « Surface cultivée (souscrit) », `te_fenua_parcelles` vers
  « Parcelles sinistrées », `daf/copy_order` vers « Élevages (souscrit) », les
  `set_field` « Nombre de ruches (souscrit) » et « Ruches déclarées ».
- Ajouter : `catanat/parcelles_sinistrees`, le souscrit d'élevage, le
  `set_field` de « Souscrit et déclaré Apiculture ».
- Mettre à jour les commentaires d'en-tête.
- `publipostage_v3` (fiche de contrôle terrain) : remplacer `sau_souscrite`,
  `parcelles_souscrites`, `parcelles_sinistrees`, `surfaces_endommagees`,
  `elevages_souscrits`, `ruches_souscrites`, `ruches_declarees` par
  `souscrit_declare_parcelles` et `souscrit_declare_apiculture` ; colonnes de
  `cultures_indemnisees`, `elevages_indemnises` et `equipements_indemnises`
  renommées. `apiculture_bio` reste.
- Copier le YAML dans `deployment/robot-mes-demarches-staging/configurations/`
  (règle du projet). La copie de production reste désactivée (`demarches: []`,
  2026-12-08) jusqu'à la fin de la recette.

## Fiche de contrôle terrain (modèle Word)

`storage/models/dag/catanat/fiche_controle_terrain.docx` : remplacer les champs
de fusion supprimés par les deux zones (texte multiligne), renommer les colonnes
des tableaux. Le tableau des parcelles sinistrées (une ligne « Constat – À
remplir sur place » par parcelle) devient la zone Parcelles suivie d'une seule
case « Constat » pour toutes les parcelles (décision de Jean-Michel, 2026-12-08). Après enregistrement : `bin/nettoyer_modele`, puis copie dans
`deployment/robot-mes-demarches-staging/models/dag/catanat/`.

## Non-objectifs

- La 3335 (inscription) : rien ne change.
- La synthèse d'indemnisation, les formules de montant et de plafond, les
  colonnes saisies par l'instructeur : inchangées.
- L'affichage des moyens matériels souscrits sans catégorie (question ouverte
  du 2026-12-07) : traité à part.
- Publication sur staging ou production (mirror, image) : hors de ce chantier.

## Vérification

- Specs : nouvelle tâche parcelles ; élevages avec souscrit ; colonnes
  renommées ; rubocop et `bundle exec rake lint`.
- Recette sur le dossier de test 690725 (rattaché à l'inscription 691240 :
  cultures, équipements ; pas d'élevage ni de ruches souscrits) :
  `rake "dossiers:check[690725]"`, puis relecture des annotations.
- Recette élevage et apiculture : Jean-Michel crée un dossier de test 3893
  rattaché à l'inscription 691250 (acceptée ; porcs 18 non bio, chèvres 120 + 34
  bio, poules 60 bio ; 52 ruches), avec l'élevage et l'apiculture cochés, des
  chèvres bio et non bio, un type non souscrit, « Apiculture bio ? » coché.
- Fiche de contrôle : générée seulement en instruction. Passer un dossier de
  test en instruction (puis le remettre en construction) se demande à
  Jean-Michel au moment de la recette. Le robot de staging, encore sur
  l'ancienne image et l'ancien YAML, peut échouer ou régénérer la fiche avec
  l'ancien modèle : relire la fiche après son passage.

## Approches envisagées

1. **Retenue — une tâche par partie, format commun `rubrique`** : nouvelle tâche
   pour les parcelles, extension d'`elevages_sinistres`, `set_field` pour
   l'apiculture. Chaque partie garde sa logique propre (carte et surfaces,
   regroupement par type) avec une présentation identique.
2. Une tâche générique entièrement décrite dans le YAML : écartée, les parcelles
   (géométrie) et l'élevage (regroupement par type) ont besoin de code ; elle ne
   servirait qu'à l'apiculture.
3. Garder les blocs actuels masqués et composer la zone à partir d'eux :
   écartée, c'est l'inverse de l'objectif (alléger).

## Laissé au builder

Découpage du code entre `TeFenuaParcelles` et la nouvelle tâche ; libellés
exacts des cas vides ; ordre des mutations API ; mise en page des zones dans le
modèle Word.
