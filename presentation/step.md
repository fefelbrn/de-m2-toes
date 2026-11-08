# Les consignes du projet, étape par étape, et où on en est

Checklist fidèle aux 11 consignes du prof (livrables, emplacements exacts,
critères « Done when », pièges signalés), vérifiée dans le repo le 2026-11-07.
Les consignes complètes sont sur le site du cours (contenu réservé aux inscrits,
non redistribuable : elles ne sont donc pas recopiées ici).

Légende : ✅ fait et prouvé · 🟡 partiel ou écart documenté · ⬜ pas fait.

**Règles valables à chaque étape** : chaque membre pousse au moins un commit ;
le travail arrive par au moins une PR relue par un autre membre ; le schéma de
`docs/architecture.md` est noté et doit montrer, à la soutenance, la plateforme
réellement construite.

---

## Étape 1 · Démarrer la plateforme (avant la séance 2)

Créer le repo depuis le template `de-platform-template` : propriétaire = son
propre compte, nom `de-<cohorte>-<groupe>` **en minuscules**, **privé** ; ajouter
chaque membre et le prof `Charlestng` (invitations valables 7 jours) ; envoyer
l'adresse et les noms au prof par mail, objet
`MSA-DAT09-02 | L01-REPO | <cohorte> | <groupe>`. Ne pas supprimer, renommer,
rendre public le repo ni retirer d'accès avant la publication des notes.

| # | Livrable | Où | État |
|---|---|---|---|
| 1 | L'équipe (noms et pseudos GitHub) | `README.md` | ✅ les cinq, avec leur pseudo |
| 2 | Les flux de données : source, données, consommateur, fréquence, format ; et les 3 réponses (flux avec données personnelles, consommateurs qui lisent un système client, chiffre calculé deux fois) | `docs/data-flows.md` | ✅ |
| 3 | ADR : entrepôt, lac, deux niveaux ou lakehouse ; les 4 options, au moins 4 critères, conséquences | `docs/adr/0001-target-architecture.md` | ✅ |
| 4 | Contexte (3 à 5 phrases), schéma, tableau des couches bronze/silver/gold | `docs/architecture.md` | ✅ mis à jour le 2026-11-07 : contexte en 5 phrases, schéma de ce qui tourne, couches avec ce qu'elles garantissent, les 10 ADR, journal L01 à L10 |
| 5 | Esquisse de l'étoile : processus, grain en une phrase, dimensions, faits | `docs/model/star-daily-demand.md` | ✅ |

**Done when** : repo privé, tous les membres **et le prof** ont accepté, adresse
envoyée · chaque membre a poussé un commit · flux complets · ADR-0001 avec
options, critères, conséquences · schéma et garanties des couches · grain en une
phrase · au moins une PR relue.

⚠️ **Prof : invitation toujours en attente. Mail non envoyé. Nom avec majuscules
(`de-M2-toes`).** Attention, la consigne dit aussi de ne pas renommer le repo
après l'envoi : si on renomme, c'est **avant** le mail.

---

## Étape 2 · La couche bronze (avant la séance 3)

Promesse à tenir : « bronze holds what arrived, unchanged » : pas de nettoyage,
pas de dédoublonnage, pas de colonne retirée.

| # | Livrable | Où | État |
|---|---|---|---|
| 1 | Bronze en Parquet partitionné, un bucket de groupe en europe-west1 | `gs://data-engineering-i2-toes-futcn` | ✅ |
| 2 | ADR de la disposition : clé de partition, format, codec ; au moins une autre clé et CSV comme options ; **nos propres mesures** ; conséquences | `docs/adr/0002-bronze-layout.md` | ✅ |
| 3 | Dictionnaire v1 : chaque colonne, type, sens, **donnée personnelle ou non** | `docs/data-dictionary.md` | ✅ corrigé le 2026-11-07 : section « Tables holding secrets » avec une colonne « In bronze? » (noms, e-mail, téléphone, expiration de carte et adresse de facturation déposés par Airbyte ; `pwd`, `card_no`, `cvv` non) |
| 4 | Cycle de vie et accès en fichiers | `infra/lifecycle.json`, `infra/iam.md` | ✅ (vérifiés avec `gcloud storage buckets describe` / `get-iam-policy`) |
| 5 | Coût mensuel, prix publiés **avec leur date**, et « si les données étaient ×100 » | `docs/costs.md` | ✅ |
| 6 | Schéma mis à jour : le bucket, sa région, sa disposition, qui peut le lire | `docs/architecture.md` | ✅ (fait à l'époque) |

**Done when** : Parquet partitionné et bronze non modifié · ADR fondé sur nos
mesures · chaque colonne personnelle marquée · fichiers d'infra conformes à la
réalité · prix datés · schéma avec le bucket · un commit par membre · une PR relue.

Piège signalé : « A committed file that no longer matches the bucket is worse
than no file ».

---

## Étape 3 · Trois chemins vers bronze (avant la séance 4)

| # | Livrable | Où | État |
|---|---|---|---|
| 1 | Connecteur PostgreSQL → bronze, incrémental (ou CDC), avec les 7 tables `orders`, `order_items`, `review`, `product_reviews`, `product`, `customer_shipping`, `shipping_details` ; `pwd`, `card_no`, `cvv` **désélectionnés dans la connexion** ; preuve (export ou capture) | `ingestion/airbyte/` | ✅ captures |
| 2 | Extracteur écrit à la main : SQL brut, incrémental avec curseur qui survit au redémarrage, identifiants depuis l'environnement, réessais avec délai croissant | `ingestion/extract_orders.py` | ✅ |
| 3 | Consommateur Kafka → Parquet partitionné ; horodatage de partition justifié ; garantie de livraison en une phrase dans la docstring, et le code conforme | `ingestion/consume_clickstream.py` | ✅ `emitted_at`, au moins une fois |
| 4 | JSON Schema de l'événement, validé dans le consommateur selon `schema_version` | `ingestion/clickstream.schema.json` | ✅ |
| 5 | File des rejets : ligne, raison, heure ; un événement cassé envoyé exprès, le flux continue | `bronze/_dlq/` | ✅ testé le 2026-10-30 |
| 6 | Liste des modes de défaillance (nouvelles lignes, mises à jour, suppressions, source en panne, ligne malformée, changement de schéma, doublon après redémarrage, identifiant expiré), avec au moins un « not handled » honnête ; où vivent les identifiants | `docs/ingestion-failure-modes.md` | ✅ |
| 7 | ADR : quel mode pour quelle source, un mode rejeté, nos mesures, conséquences | `docs/adr/0003-ingestion-modes.md` | ✅ |
| 8 | Dictionnaire étendu au clickstream (`buyer_id` et `session_id` avec une réponse) et aux colonnes `_airbyte_*` | `docs/data-dictionary.md` | ✅ |
| 9 | Schéma : trois flèches vers bronze | `docs/architecture.md` | ✅ |

**Done when** : trois chemins sans humain · colonnes secrètes exclues au
connecteur, preuve dans le repo · extracteur incrémental, avec réessais,
identifiants en environnement · garantie énoncée et respectée · schéma appliqué ·
événement cassé dans la DLQ · au moins un « not handled » · ADR sur nos mesures ·
champs personnels du clickstream marqués · aucun identifiant dans le repo · un
commit par membre · une PR relue. Plus : supprimer les slots de réplication
inutilisés ; noter les clés longue durée (HMAC) **avec la commande de révocation**
(✅ dans `ingestion-failure-modes.md`).

---

## Étape 4 · L'entrepôt, optimisé et plafonné (avant la séance 5)

| # | Livrable | Où | État |
|---|---|---|---|
| 1 | Tables natives pour le jeu de travail ; dire lesquelles et lesquelles restent externes, avec la raison | `toes_warehouse`, `docs/warehouse-tuning.md` | ✅ |
| 2 | Partitionnement et clustering, une ligne par table : changement, requête, octets **traités** avant/après (cache désactivé, et le dire), ratio ; y compris ce qui n'a rien apporté | `docs/warehouse-tuning.md` | ✅ |
| 3 | Vue matérialisée de la demande quotidienne, et le ratio de compression lignes / (produit, jour) qui la justifie | `warehouse/`, même doc | ✅ |
| 4 | Trois requêtes analytiques : SQL, octets, coût à 7,50 $/TiB, ratio optimisé/non optimisé | `docs/warehouse-tuning.md` | ✅ |
| 5 | ADR : à la demande ou capacité ; charge en chiffres, calcul du point de bascule, coût du choix, seuil qui ferait changer | `docs/adr/0004-warehouse-pricing.md` | ✅ |
| 6 | Runbook « requête lente » : étapes ordonnées, ce que chacune exclut, où cliquer, quand escalader ; doit trouver filtre de partition perdu, table trop grosse pour son grain, étape dominante, asymétrie, forme des données changée, **comparaison avec un résultat en cache** | `docs/runbooks/slow-query.md` | ✅ |
| 7 | `maximum_bytes_billed` posé, où, quelle valeur et pourquoi, **et le message d'erreur d'une requête plafonnée** | `docs/warehouse-tuning.md` | ✅ message capturé |

Évalué sur : chiffres réels (octets traités, cache désactivé) · décisions avec
raisons, y compris les inutiles · ratio vérifié · ADR fait d'arithmétique ·
runbook utilisable à 23 h · plafond posé, situé, vu en action.

Note : les 4 tables de référence non optimisées ont été supprimées à l'étape 9.2
(`02_native_baseline.sql` les recrée).

---

## Étape 5 · Silver, gold et leurs tests (avant la séance 6)

Le livrable qui compte : **les critères d'acceptation, en tests**.

| # | Livrable | Où (consigne) | Chez nous | État |
|---|---|---|---|---|
| 1 | Projet dbt qui se construit depuis un checkout propre, sans étape manuelle ; `packages.yml` et `package-lock.yml` commités (si paquets), pas `target/` ni `dbt_packages/` | `transform/` | `transform/` | ✅ (aucun paquet) |
| 2 | Sources déclarées, fraîcheur sur celles chargées à heure fixe, **une phrase par seuil** disant ce qui l'a décidé | `transform/models/sources.yml` | `transform/models/staging/_sources.yml` | ✅ (nom de fichier différent) |
| 3 | Un modèle de staging par source, chacun corrigeant un défaut **nommé en commentaire d'en-tête**, rattaché au dictionnaire | `transform/models/staging/` | idem | ✅ |
| 4 | Gold en étoile ; **au minimum `fct_order_items`, `fct_daily_demand`, `dim_product`, `dim_date`** ; le grain en anglais dans la description | `transform/models/marts/` | `transform/models/gold/` | ✅ `fct_order_items` ajouté le 2026-11-07 : une ligne par ligne de commande, grain (`order_line_id`) dans la description, test d'unicité, relations vers `dim_date`, `dim_product`, `dim_country` ; 209 112 lignes, même total que `fct_daily_demand` |
| 5 | Un test d'unicité par grain déclaré, et des `relationships` dans l'étoile ; traiter le fan-out (filtrer ou agréger), **ne jamais supprimer un test qui échoue** | même YAML | idem | ✅ |
| 6 | Critères d'acceptation : chacun relié au test qui le vérifie, et ceux qu'on ne peut pas tester nommés avec la raison | `docs/acceptance-criteria.md` | `docs/model/acceptance-criteria.md` | ✅ (emplacement différent) |
| 7 | Graphe de lignage et un paragraphe : « si la source la plus en amont changeait de forme demain » | `docs/lineage.md` | `docs/model/lineage.md` | ✅ |
| 8 | ADR des matérialisations : les 4 options, et ce qui ferait changer | `docs/adr/0005-materialisations.md` | idem | ✅ |

Évalué sur : se construit depuis un checkout propre · défauts nommés, un seul
endroit chacun · grain en anglais et en YAML · fan-out traité, pas supprimé ·
critères exécutables · seuils défendus.

Les emplacements différents (`gold/` au lieu de
`marts/`, `docs/model/…`) : une phrase dans le README suffit pour que le
correcteur les trouve.

---

## Étape 6 · Des images qui reproduisent (avant la séance 7)

| # | Livrable | Où | État |
|---|---|---|---|
| 1 | Un Dockerfile par job, épinglé **aux deux bouts** (image de base exacte, dépendances exactes) | `ingestion/`, `transform/` | ✅ base par empreinte, `requirements.lock` |
| 2 | Un `.dockerignore` excluant `.env` et le virtualenv, **à la racine du repo**, avant le premier build | racine | ✅ `.dockerignore` à la racine (`.env`, `.venv`, clés, state, données), en plus de ceux de `ingestion/` et `transform/` |
| 3 | Les deux images poussées, taguées date ou commit, **jamais `latest`** | Artifact Registry `dataeng` | ✅ tag = commit |
| 4 | Reproduction depuis rien, **en transcription** : un run et son résultat, `docker rmi`, `docker images` qui ne la montre plus, pull par tag, nouveau run identique, **empreintes du push et du pull côte à côte** | `docs/reproduce.md` | ✅ transcription du 2026-11-07 sur `toes-dbt:f56c098` : run (208 216 lignes), `docker rmi`, `docker images` sans elle, pull par tag, nouveau run identique ; empreinte du push, du registre et du pull côte à côte (`sha256:efb288d1…`) |
| 5 | Notes d'installation pour une machine vide : **supposer Docker et rien d'autre** ; les faire tester par quelqu'un d'un autre groupe | `README.md` | 🟡 section « with Docker and nothing else » écrite (gcloud dans un conteneur, connexion au registre, pull et run) ; **reste : la faire tester par quelqu'un d'un autre groupe** |
| 6 | ADR des tags : quoi dans un tag, quel registre et pourquoi, **les commandes exactes de retour arrière**, ce qui ferait changer | `docs/adr/0006-image-tags.md` | ✅ écrit (Ugo et Féliz) : tag = commit, registre `dataeng`, 4 commandes de retour arrière, ce qui ferait changer |
| 7 | Politique de rétention **et la preuve qu'elle a été appliquée** (la commande de suppression et sa sortie) | même ADR | 🟡 politique écrite dans l'ADR-0006 (garder le tag qui tourne et le précédent) ; suppression de `e0f52c1` tentée et refusée (`tags.delete`), sortie dans `progress.md` |

Évalué sur : épinglé aux deux bouts · aucun secret dans l'image, `.dockerignore`
structurel · non-root · des tags qui nomment un build, `latest` nulle part ·
transcription avec deux empreintes identiques · rétention exécutée.

---

## Étape 7 · Le pipeline planifié (avant la séance 8)

| # | Livrable | Où | État |
|---|---|---|---|
| 1 | Un DAG de bout en bout qui lance nos images ; fichier de structure seulement ; la période passée par `{{ data_interval_start \| ds }}` | `orchestration/dags/` | ✅ `toes_daily` |
| 2 | Chaque tâche idempotente, **le mécanisme nommé** par tâche d'écriture | `docs/orchestration.md` | ✅ |
| 3 | Réessais avec un délai adapté ; alerte sur `on_failure_callback` (pas `on_retry`) ; qui la voit, quoi faire | le DAG, `docs/orchestration.md` | ✅ issue GitHub assignée |
| 4 | Quality gate déclenché avec une ligne empoisonnée ; ce qui a atteint les marts ; si c'était une alarme, passer à `dbt build` et **consigner les deux états** | `docs/orchestration.md` | ✅ |
| 5 | Un back-fill réellement lancé, **prédiction écrite avant**, comptes avant/après | `docs/orchestration.md` | ✅ |
| 6 | Runbook : comment savoir, quoi regarder, les 3 pannes de la semaine, « est-ce sûr de relancer ? », qui prévenir | `docs/runbooks/failed-run.md` | ✅ |
| 7 | ADR idempotence : un mécanisme par tâche et l'alternative écartée ; celui dont on est le moins sûr | `docs/adr/0007-idempotency.md` | ✅ |

**Done when** : DAG sur planning sans étape manuelle · mécanisme par tâche ·
alerte reçue par une personne nommée · gate déclenché, ce qui a atteint les marts
consigné · back-fill avec prédiction · runbook qui répond « relancer ? » · ADR ·
un commit par membre, PR relue.

---

## Étape 8 · La plateforme déclarée (avant la séance 9)

| # | Livrable | Où | État |
|---|---|---|---|
| 1 | Bucket, datasets **et compte de service** déclarés ; **adopter avec des blocs `import`**, viser *No changes* ; les accès au niveau des ressources | `infra/terraform/` | 🟡 pas de compte de service (création refusée), écrit dans `docs/infra.md` ; 25 accès déclarés |
| 2 | State dans un backend `gcs`, versioning activé | `versions.tf` | ✅ |
| 3 | Provider épinglé, `.terraform.lock.hcl` commité, `.gitignore` vérifié, aucun state dans l'historique | idem | ✅ |
| 4 | `fmt -check`, `init -backend=false`, `validate` sur chaque PR touchant `infra/` | `.github/workflows/` | ✅ montré rouge puis vert (PR #100) |
| 5 | Une dérive provoquée et rattrapée, sortie du `plan` collée, adopter ou écraser, et ce qu'on ferait en incident | `docs/infra.md` | ✅ |
| 6 | Une ligne par ressource : pourquoi elle existe, faite à la main ou non (bucket du state compris) | `docs/infra.md` | ✅ |
| 7 | ADR state distant : 3 options, **qui peut lire le bucket**, **que se passe-t-il si on supprime le state** | `docs/adr/0008-remote-state.md` | ✅ |

---

## Étape 9 · Attribuable, et une économie mesurée (avant la séance 10)

| # | Livrable | Où | État |
|---|---|---|---|
| 1 | Chaque ressource Terraform porte la convention de labels | `infra/terraform/` | ✅ `default_labels` |
| 2 | La convention écrite et justifiée ; « les labels ne valent qu'à partir du moment où ils sont posés » ; ce qui est déjà inattribuable | `docs/costs.md` | ✅ |
| 3 | Une alerte budget, **le nom de la personne** qui la reçoit, et une ligne avec « **does not stop** » | `docs/costs.md` | 🟡 budget impossible à créer ou voir ; ligne « does not stop » écrite ; seuil et destinataire à demander au prof |
| 4 | Le plus gros coût : SKU et forme (parmi les cinq) ; en unités si la facture est à zéro ; `INFORMATION_SCHEMA.JOBS` en repli, en le disant ; les jours vides | `docs/costs.md` | ✅ |
| 5 | Une optimisation avant/après, en unités, **et ce qui aurait montré qu'on avait tort** | `docs/costs.md` | ✅ deux (tests regroupés, tables supprimées) |
| 6 | Le registre : une ligne par ressource, ce qui fait son coût, prix unitaire publié, **date de lecture**, estimation | `docs/costs.md` | ✅ |
| 7 | ADR d'attribution : 4 options, **ce qu'on ferait avec dix équipes** | `docs/adr/0009-cost-attribution.md` | ✅ |

---

## Étape 10 · Classé, restreint, effaçable (avant la séance 11)

| # | Livrable | Où | État |
|---|---|---|---|
| 1 | Classification : **chaque colonne**, sa classe, son propriétaire ; le texte libre marqué `unclassified` | `docs/governance.md` | ✅ |
| 2 | Matrice d'accès rôle × classe, **et une voie de recours pour chaque « non »** | `docs/governance.md` | ✅ |
| 3 | Au moins **deux colonnes** classées et appliquées par taxonomie et tags, **vérifié par un refus** ; au moins **un accès réduit, la raison dans le commit** ; les écarts écrits ; les labels conservés ; l'audit avant d'appliquer | `infra/terraform/`, `docs/governance.md` | 🟡 tags posés, **refus pas encore vu** (rôle donné au niveau du projet) ; accès réduit ✅ (commit `9b3e5b3`) ; écarts ✅ |
| 4 | Runbook d'effacement : retrouver la personne, silver et gold (commande dbt), bronze (honnêtement, durée), **les copies qui survivent** (versions, time travel, rétention), la preuve ; **testé une fois sur un vrai identifiant** | `docs/runbooks/erasure.md` | ✅ |
| 5 | ADR : pourquoi la classification plutôt que vue par consommateur, dataset par niveau, ou confiance ; **argumenter, pas décrire** | `docs/adr/0010-data-classification.md` | ✅ |

---

## Étape 11 · Prêts à défendre (avant la séance 12)

| # | Livrable | Où | État |
|---|---|---|---|
| 1 | Chaque ADR revendiqué par un membre nommé ; **au moins deux chacun, jamais un ADR écrit seul** ; pour chacun : décision et alternatives, coût, ce qui ferait changer | `docs/adr/` | 🟡 chaque ADR a trois auteurs ou plus (lignes `Author` et `Co-authors` : Féliz 10, Thomas 6, Côme 6, Ugo 5, Nicolas 5) ; revendications dans `docs/defence.md` (Féliz 0001 et 0006, Thomas 0002 et 0007, Ugo 0003 et 0008, Nicolas 0004 et 0009, Côme 0005 et 0010) ; reste : chacun confirme par son propre commit, et les questions croisées |
| 2 | La vidéo, 5 à 8 min, **chaque membre parle**, le pipeline qui tourne vraiment (DAG au vert, données qui arrivent, requête avec des lignes nouvelles), lien **non répertorié** (pas privé) | `README.md` | ⬜ |
| 3 | Le pitch de 10 minutes, répété une fois au chronomètre, avec un échec raconté | — | ⬜ script dans `04-soutenance.md` |

Proportions du pitch : 1 min problème (sans architecture) · 2 min ce qu'on a
construit · **4 min deux décisions en profondeur** · 2 min ce qui a mal tourné ·
1 min la suite.

**Done when** : deux ADR chacun, aucun écrit seul · alternative, coût et seuil
pour chacun · un membre interrogé par un autre · vidéo liée dans le README,
pipeline qui tourne · tout le monde parle · pitch chronométré sous 10 min · un
échec dans le pitch.

**Éliminatoire** : commenter l'écran de quelqu'un d'autre, ou montrer un pipeline
qu'on n'a pas lancé.

**Session 12** : 10 min de pitch + 5 min de questions (prof et autres groupes) ;
chaque membre interrogé sur une décision qu'il n'a pas choisie ; note = repo 40 %,
oral 40 %, délibération individuelle 10 %, pairs 10 %.
