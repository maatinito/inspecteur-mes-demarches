# Base commune des subventions des financeurs, dans Grist

Date : 16/12/2026 — conception courte, validée le 16/12/2026.

Reprend et remplace, pour la partie « annotations admises dans `mapping:` », la conception du
10/12 (`2026-12-10-baserow-sync-mapping-generalise-design.md`).

## Intention

Les services financeurs du projet « Dites-le-nous une fois » (DLNUF) instruisent leurs demandes
de subvention dans des démarches séparées. Une table Grist commune répertorie, pour chaque
demande et chaque association, ce qui a été demandé, ce qui a été accordé et où en est le
dossier.

## Buts

1. Une seule table Grist, une ligne par dossier, alimentée par le robot depuis toutes les
   démarches du périmètre, quels que soient les libellés des champs sources.
2. `grist_sync` accepte le même bloc `mapping:` que `baserow_sync`, avec la même syntaxe et les
   mêmes règles (parité Baserow / Grist).
3. Dans les deux moteurs, une annotation privée peut être déclarée par son `stable_id`.
4. Les synchros existantes gardent leur comportement sans modification de leur YAML.

## Hors périmètre

- DIREN 3190 (ancienne démarche) et 3626 (brouillon jamais publié, aucun dossier).
- Jeunesse (3382, 3422). Papeete (3340, 3353) : en attente.
- Lecture d'un champ de bloc répétable dans le mapping : seules la 3190, la 3626 et la Jeunesse
  en auraient besoin.
- Historique antérieur aux démarches (import Monituru de la DJS).
- Toute lecture de cette table par le robot : Mes-Démarches reste la source, Grist est une copie.

## Ce qu'il ne faut pas faire

- Publier dans la table partagée un courriel, un téléphone, un IBAN ou une pièce jointe.
- Compter comme attribué un montant saisi sur un dossier refusé ou classé sans suite.
- Attendre l'acceptation du dossier pour compter un montant : il peut être accordé et versé alors
  que le dossier reste en instruction, dans l'attente des justificatifs (cas réel : les 23
  dossiers de la 3742).
- Retraiter les dossiers existants des autres tâches (fiches navettes, Baserow) pour remplir la
  table.

## Approches considérées

1. **Étendre `grist_sync` avec le `mapping:` de Baserow — retenue (Christian, 16/12/2026).** Une
   seule table tenue par le robot, et la parité entre les deux moteurs. Demande du code.
2. Une table Grist par démarche, réunies par des formules : presque pas de code, mais Grist ne
   fusionne pas des tables, les totaux par association seraient pénibles à maintenir.
3. Consolider dans Baserow puis recopier vers Grist : deux bases et une seconde synchro à
   surveiller.

## La table

Document existant « Subventions », organisation `financeurs-pf` (`irYQodVUenjUA18Lb8P3my`), dans
la table de démo **`SUBVENTIONS`**, adaptée le 16/12/2026 pour garder les vues et graphiques de
Christian (une table neuve `Demandes` avait d'abord été créée, puis supprimée). Les 19 lignes de
démo et les colonnes inutilisées ont été effacées, après sauvegarde du document dans
`storage/sauvegardes/` (hors Git). S'y ajoutent Forme juridique, Libellé NAF et la formule `A`.
Les vues affichent « Montant attribué » ; « Montant accordé » n'y est pas montré.

| Colonne | Type | Origine |
|---|---|---|
| Dossier | Entier | métadonnée (clé) |
| Statut | Choix | métadonnée |
| Date de dépôt, Date de passage en instruction, Date de traitement | Date et heure | métadonnées |
| Numéro TAHITI, Raison sociale | Texte | métadonnées |
| Service | Choix | constante |
| Démarche | Choix | constante |
| Type de subvention | Choix : Fonctionnement, Investissement | constante, ou annotation (DIREN) |
| Intitulé du projet | Texte | mapping |
| Description du projet | Texte | mapping |
| Coût total | Entier | mapping |
| Montant demandé | Entier | mapping |
| Montant accordé | Entier | mapping, recopié tel que saisi par l'agent |
| Montant attribué | Formule | « Montant accordé », vide si Statut = refuse ou sans_suite |
| Année | Formule | année de (date de dépôt + 4 mois) : une demande déposée à partir du 1er septembre, heure de Tahiti, compte pour l'année suivante |
| N° TAHITI entreprise | Formule | 6 premiers caractères du numéro TAHITI |

Les métadonnées s'écrivent dès que la colonne existe : ne pas créer la colonne « Email usager »
suffit à ne pas publier le courriel. Les totaux par association et par service sont des tableaux
croisés Grist, fondés sur « Montant attribué » et « N° TAHITI entreprise ».

## Mapping par démarche

`(a)` = annotation privée. Identifiants et taux de remplissage vérifiés le 16/12/2026.

| Démarche | Type | Intitulé | Description | Coût total | Demandé | Accordé |
|---|---|---|---|---|---|---|
| Sport-Fonct (3337) | Fonctionnement | constante « Fonctionnement de l'association » | 146901 (a) | — | 148905 | 146917 (a) |
| Sport-Invest (3399) | Investissement | 154335 | 154339 | 154342 | 148905 | 146917 (a) |
| Sport-Spécifiques (3485) | Fonctionnement | 160429 | 122433 | 160430 | 148905 | 146917 (a) |
| DIREN-AAP 2027 (4113) | 160942 (a) | 202136 | 176357 (a) | 202146 | 202145 | 157450 (a) |
| SPAJ-AAP 2027 (4046) | **à confirmer** | 178422 | 179671 | 179688 | 179689 | 157450 (a) |
| SPAJ-AAP 2026 (3742) | **à confirmer** | 178422 | 179671 | 179688 | 179689 | 157450 (a) |
| Santé-AAP 2027 (4016) | Fonctionnement | 152154 | 155106 (a) | 152155 | 152156 | 155105 (a) |
| DSFE-PAS 2027 (3238) | Fonctionnement | 140104 | 140105 | 140117 | 140118 | **à créer** |

- **DIREN** : « Type de subvention » reste vide tant que l'agent ne l'a pas rempli. La
  description vient de l'annotation, car le formulaire a deux champs « Description du projet »
  selon le type de projet.
- **Santé, DSFE** : toujours du fonctionnement, confirmé par les deux services.
- **SPAJ** : type de subvention en attente. 4046 et 3742 ne sont pas lancées avant la réponse.
- **DSFE** : aucune annotation ne porte le montant accordé. Il faut l'ajouter à la 3238, qui n'est
  pas lancée avant. Un
  dossier clos ne reçoit pas une annotation ajoutée ensuite : les 26 déjà acceptés resteront
  sans montant dans Mes-Démarches. Plus l'ajout est tardif, plus ce nombre grandit (57 dossiers
  sont en instruction).

Chaque synchro est une tâche `when_ok` de plus dans le bloc existant de la démarche
(`djs_subvention_sport.yml`, `dlnuf_financeurs.yml`) : un second bloc sur la même démarche serait
affamé, le curseur étant partagé.

```yaml
- grist_sync:
    etat_du_dossier: [en_construction, en_instruction, accepte, sans_suite, refuse]
    grist:
      doc_id: irYQodVUenjUA18Lb8P3my
      table_id: SUBVENTIONS
    mapping:
      Service: Sport
      Démarche: Sport-Invest (3399)
      Type de subvention: Investissement
      Intitulé du projet: 154335
      Description du projet: 154339
      Coût total: 154342
      Montant demandé: 148905
      Montant accordé: 146917      # annotation privée
```

## Comportement du mapping (les deux moteurs)

- **Sans `mapping:`** : inchangé.
- **Avec `mapping:`** : seules les métadonnées système et les colonnes déclarées sont écrites. Ni
  appariement par libellé, ni blocs répétables.
- **Entier** = `stable_id` d'un champ usager **ou d'une annotation privée**, valeur typée selon la
  colonne. Champ connu de la démarche mais absent du dossier : cellule vidée.
- **Texte** = constante ou gabarit `{…}`, admis dans Grist sur les colonnes Texte et Choix.
- **Garde-fous** : ceux de Baserow, non destructifs (entrée écartée, avertissement journalisé).
  Seul disparaît le refus des annotations ; il reste pour les types jamais synchronisés, y compris
  quand ils sont en annotation.

## Suppressions

La table est une archive : un dossier supprimé ou purgé dans Mes-Démarches garde sa ligne, sinon
l'historique des montants disparaîtrait avec la durée de conservation des dossiers. C'est la
règle des tables d'archive côté Baserow. Conséquence acceptée : une demande supprimée par
l'usager avant instruction reste listée avec son dernier statut connu.

La purge à 3 ou 5 ans sera une règle propre à la table, posée dans Grist, hors de ce chantier. Une
ligne effacée dans Grist est recréée si le robot retraite le dossier : la règle devra viser des
dossiers clos depuis longtemps.

## Pannes

Une panne de Grist ne doit ni bloquer les autres tâches du dossier (fiche navette, socle DLNUF),
ni faire perdre la mise à jour : le dossier est repris à un passage suivant. À vérifier :
`continuer_si_erreur: true`, utilisé dans la démo, absorbe l'erreur dans `grist_sync`, donc le
dossier n'est peut-être jamais repris.

## Mise en service

1. Code livré, image de staging déployée, puis YAML publié (jamais l'inverse).
2. Table `SUBVENTIONS` adaptée et Santé (4016) recopiée : fait le 16/12/2026, 61 dossiers.
3. Reprise initiale des dossiers existants par la seule synchro Grist, sans reculer le curseur des
   démarches.
4. Contrôle par démarche : nombre de lignes = nombre de dossiers, total des montants accordés
   identique à celui de Mes-Démarches.
5. Lancement du SPAJ (type de subvention) et de la DSFE (montant accordé) après réponse des services.

## Laissé au réalisateur

- Emplacement de la classe `Mapping` partagée et façon de distinguer les types de colonnes des
  deux moteurs.
- Forme de la reprise initiale.
- Ne pas incrémenter `version` de `GristSync` ni de `BaserowSync` : cela retraiterait tous les
  dossiers des autres démarches.
- Tests : annotation typée (nombre, choix) dans les deux moteurs ; annotation absente du dossier ;
  constante sur Texte et Choix ; garde-fous ; non-régression sans `mapping:`.
- Documentation : `docs/CONFIGURATION_GUIDE.md` et le README de `mes_demarches_to_baserow`.

## Décisions de Christian (16/12/2026)

1. La 3742 (SPAJ 2026) est gardée : elle permet de voir la table se remplir.
2. Le robot n'efface pas la ligne d'un dossier supprimé. La durée de conservation (3 ou 5 ans, à
   fixer) est une règle de la table, posée dans Grist.
3. Les totaux écartent seulement les dossiers refusés et classés sans suite. Un montant accordé sur
   un dossier encore en instruction compte.
4. Une colonne « Année » permet de choisir les demandes d'une année donnée (date de dépôt + 4 mois).
5. La Santé est lancée en premier ; le SPAJ et la DSFE attendent leurs réponses.
6. « Montant octroyé en millions ? » ne sert qu'à écrire « de francs » ou « francs » dans les arrêtés :
   les montants sont déjà en francs.
