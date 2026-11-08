# Ce qu'il reste à faire, consigne par consigne

Vérifié le 2026-11-07 sur GitHub (issues, PR, collaborateurs, auteurs des commits)
et dans le repo, contre les 11 consignes (détail livrable par livrable : [step.md](step.md)). Soutenance le 2026-11-10 : **3 jours**. Classé par urgence.

## 🔴 Bloquant : la note en dépend directement

| # | Quoi | Consigne | Qui | Comment |
|---|---|---|---|---|
| 1 | **Le prof n'a pas accepté l'invitation au repo** (`Charlestng`, toujours en attente) | 1.2 : le prof doit avoir accès au repo privé | Féliz | Relancer l'invitation (Settings → Collaborators) ; elle expire après 7 jours. Sans accès, le repo (40 % de la note) ne peut pas être lu |
| 2 | **Le mail au prof n'est pas parti** | 1.2 : objet `MSA-DAT09-02 \| L01-REPO \| <cohorte> \| <groupe>`, adresse du repo, les cinq noms | Féliz | Par mail au prof. Y ajouter les deux demandes en attente (point 9) |
| 3 | **Ugo n'a aucun commit ; Nicolas et Côme n'ont que des merges** | « Every member has pushed at least one commit, through a reviewed pull request » (étapes 1, 8, 9, 10, 11) | Ugo, Nicolas, Côme, Thomas | Chacun : une PR à lui, relue et **approuvée** par un autre. Le plus simple : chacun ajoute son nom à la ligne `Claimed by` de ses deux ADR (point 5) |
| 4 | **Aucune PR approuvée** depuis l'étape 8 | « through a reviewed pull request » | tous | Sur chaque nouvelle PR : un autre membre clique **Review → Approve** avant le merge |
| 5 | ~~ADR-0006 manquant~~ **écrit** (Ugo et Féliz), et chaque ADR a maintenant un auteur et au moins deux co-auteurs (lignes `Author` et `Co-authors`), répartis pour que chacun soit sur cinq ou six | 6.3 et 11.1 | Ugo | Ugo le relit et le pousse dans sa propre PR : ça règle aussi son commit manquant (point 3) |
| 6 | **La vidéo** (5–8 min, chacun parle, le pipeline qui tourne vraiment) | 11.2 : lien dans `README.md`, non répertoriée, pas privée | tous | Plan minute par minute dans [04-soutenance.md](04-soutenance.md). **Ne jamais commenter l'écran de quelqu'un d'autre ni un pipeline qu'on n'a pas lancé : c'est éliminatoire** |
| 7 | **Le pitch répété une fois au chronomètre** | 11.3 : tient en 10 minutes, contient un échec | tous | Script dans [04-soutenance.md](04-soutenance.md) |
| 8 | **Les questions croisées** | 11.1 : un membre interrogé par un autre sur un ADR qu'il n'a pas écrit | tous | Paires dans `docs/defence.md` ; noter le résultat dans l'issue #72 |

## 🟠 Important : visible dans le repo, facile à corriger

| # | Quoi | Consigne | Comment |
|---|---|---|---|
| 9 | Le refus d'une colonne taguée n'a pas été vu | 10 : « enforcement is verified by being refused » | La requête d'un coéquipier (en attente) ; sinon demander au prof de la lancer depuis un compte sans Fine-Grained Reader. Compléter le tableau « Was it refused? » de `docs/governance.md` |
| 10 | ~~`docs/architecture.md` en retard~~ **mis à jour** le 2026-11-07 (schéma de ce qui tourne, couches, 10 ADR, journal L05 à L10) | 11.3 | À relire par le groupe avant la vidéo : c'est le schéma montré en ouverture |
| 11 | Le repo s'appelle `de-M2-toes` | 1.2 : nom en minuscules ; mais la même consigne interdit de renommer après l'envoi au prof | Renommer en `de-m2-toes` **avant** le mail du point 2, jamais après (Settings → General ; GitHub redirige l'ancienne adresse) |
| 12 | ~~Côme n'a pas son pseudo GitHub dans le README~~ **ajouté** (`@comebonneviale07-web`) | 1.3 | Fait |
| 13 | ~~ADR-0002 dit encore que `customer` et `payment_details` ne sont « pas déposés » (Airbyte les a déposés)~~ **note datée ajoutée en bas de l'ADR**, le texte d'origine reste. Le dictionnaire de données est **corrigé** (2026-11-07) | 10 | Fait. À l'oral : c'est un exemple de « ce qui a mal tourné », trouvé par nous |
| 13 bis | ~~`fct_order_items` manquant~~ **ajouté** le 2026-11-07 (gold, une ligne par ligne de commande, testé, 209 112 lignes = total de `fct_daily_demand`) | 5.4 | Fait : sur `main`, et dans l'image du DAG `toes-dbt:15c0437` (point 14) |
| 13 ter | Les emplacements diffèrent de la consigne : `models/gold/` au lieu de `models/marts/`, `staging/_sources.yml` au lieu de `models/sources.yml`, `docs/model/acceptance-criteria.md` et `docs/model/lineage.md` au lieu de `docs/` | 5 | Fait : le README donne ces chemins (« Where the brief's paths differ from ours ») |
| 14 | ~~L'image `toes-dbt` du DAG (`f56c098`) n'a pas les tests regroupés de la 9.2~~ **reconstruite** le 2026-11-08 : `toes-dbt:15c0437`, testée (`PASS=51 WARN=1`), le DAG pointe dessus | 9.2 : l'optimisation dans le pipeline | Fait. Reste : un run du DAG vert sur ce tag |

## 🟡 Reliquats des étapes 1 à 7 (relecture finale prévue)

| # | Quoi | Étape |
|---|---|---|
| 15 | ~~Transcription de la reproduction~~ **faite** le 2026-11-07 dans `docs/reproduce.md` (rmi, pull par tag, même résultat, empreintes côte à côte) | 6.2 |
| 16 | ~~`.dockerignore` à la racine~~ **ajouté** | 6.1–6.2 |
| 17 | README : installation « Docker et rien d'autre » **écrite** ; reste à la faire tester par quelqu'un d'un autre groupe | 6.2 |
| 18 | 6.3 toujours 🟡 : la suppression d'image n'a jamais pu être faite (`tags.delete` refusé) ; demande au prof non envoyée | 6.3 |
| 19 | Le venv cassé par le déplacement du dossier : le noter dans le runbook | 7.4 |

## 🟢 Fait (pour mémoire, avec la preuve)

| Étape | Preuve |
|---|---|
| 2 à 5 : bronze, ingestion, entrepôt, dbt | `docs/progress.md`, ADR 0002 à 0005 |
| 7 : DAG, idempotence, quality gate, back-fill, runbook | `docs/orchestration.md`, `docs/runbooks/failed-run.md`, ADR-0007 |
| 8 : Terraform, CI, dérive, state distant | `docs/infra.md`, `infra/README.md`, ADR-0008 |
| 9 : labels, budget, plus gros coût, optimisation, registre | `docs/costs.md`, ADR-0009 |
| 10 : classification, matrice, tags, accès réduit, effacement testé | `docs/governance.md`, `docs/runbooks/erasure.md`, ADR-0010 |
| 11 : plan de défense | `docs/defence.md` |

## Ordre conseillé d'ici au 10/11

1. **Aujourd'hui** : points 1, 2 (invitation et mail), 5 (Ugo commence l'ADR-0006), 10 (schéma).
2. **Demain** : point 3/4 (chacun sa PR approuvée), 6 (tourner la vidéo), 9 si la réponse arrive.
3. **Veille** : 7 et 8 (pitch chronométré, questions croisées), relecture de `docs/defence.md`.
4. **Si le temps le permet** : 14, puis 15 à 19.
