# Ce qu'il reste à faire, consigne par consigne

Vérifié le 2026-11-08 sur GitHub (invitations, PR et revues, auteurs des commits)
et dans le repo, contre les 11 consignes (détail livrable par livrable : [step.md](step.md)).
Soutenance le 2026-11-10 : **2 jours**. Tout ce qui pouvait se faire depuis le repo
est fait ; ce qui reste demande **vos comptes à vous** ou **vous à l'écran**.

## 🔴 Bloquant : la note en dépend directement

| # | Quoi | Consigne | Qui | Comment |
|---|---|---|---|---|
| 1 | **Le prof n'a pas accepté l'invitation au repo** (`Charlestng`, envoyée le 2026-10-27, toujours en attente) | 1.2 : le prof doit avoir accès au repo privé | Féliz | Une invitation expire après 7 jours : la supprimer et la **renvoyer** (Settings → Collaborators). Sans accès, le repo (40 % de la note) ne peut pas être lu |
| 2 | **Le mail au prof n'est pas parti** | 1.2 : objet `MSA-DAT09-02 \| L01-REPO \| <cohorte> \| <groupe>`, adresse du repo, les cinq noms | Féliz | Maintenant, puisque le repo a son nom définitif (`de-m2-toes`, point 11). Y ajouter les deux demandes en attente (points 9 et 18) |
| 3 | **Ugo n'a aucun commit ; Nicolas et Côme n'ont que des merges** (sur `dev` : Féliz 69 commits, Thomas 2) | « Every member has pushed at least one commit, through a reviewed pull request » (étapes 1, 8, 9, 10, 11) | Ugo, Nicolas, Côme, Thomas | Chacun : une PR à lui, depuis son compte. Le plus simple : chacun ajoute une ligne `- **Claimed by:** <prénom>` sous `Co-authors` dans ses deux ADR (la répartition est dans `docs/defence.md`) |
| 4 | **Seulement deux PR approuvées en tout** (#83 et #84, par Thomas), aucune depuis l'étape 8 | « through a reviewed pull request » | tous | Sur chaque PR du point 3 : un **autre** membre clique **Review → Approve** avant le merge |
| 5 | **La vidéo** (5–8 min, chacun parle, le pipeline qui tourne vraiment) | 11.2 : lien dans `README.md`, non répertoriée, pas privée | tous | Plan minute par minute dans [04-soutenance.md](04-soutenance.md). **Ne jamais commenter l'écran de quelqu'un d'autre ni un pipeline qu'on n'a pas lancé : c'est éliminatoire** |
| 6 | **Un run du DAG vert sur l'image `toes-dbt:15c0437`** | 7 et 9.2 : l'image reconstruite le 2026-11-08 n'a tourné qu'à la main (`PASS=51 WARN=1`) | celui qui a Airflow | `git pull`, la boutique lancée (`docker compose up` dans `albert-marketplace/`), puis **Trigger** sur `toes_daily`. Le plus simple : pendant la vidéo (point 5), c'est la séquence de Thomas |
| 7 | **Le pitch répété une fois au chronomètre** | 11.3 : tient en 10 minutes, contient un échec | tous | Script dans [04-soutenance.md](04-soutenance.md) |
| 8 | **Les questions croisées** | 11.1 : un membre interrogé par un autre sur un ADR qu'il n'a pas écrit | tous | Paires dans `docs/defence.md` ; noter le résultat en commentaire de l'issue #72 (aucun pour l'instant) |

## 🟠 En attente d'une réponse

| # | Quoi | Consigne | Comment |
|---|---|---|---|
| 9 | Le refus d'une colonne taguée n'a pas été vu | 10 : « enforcement is verified by being refused » | La requête d'un coéquipier (demandée, pas de réponse) ; sinon demander au prof de la lancer depuis un compte sans Fine-Grained Reader. Puis compléter le tableau « Was it refused? » de `docs/governance.md` |
| 10 | `docs/architecture.md`, **mis à jour** le 2026-11-07 (schéma de ce qui tourne, couches, 10 ADR, journal L01 à L10) | 11.3 | À relire par le groupe avant la vidéo : c'est le schéma montré en ouverture |
| 17 | README : installation « Docker et rien d'autre » **écrite** | 6.2 | À faire tester par quelqu'un d'un autre groupe |
| 18 | 6.3 toujours 🟡 : la suppression d'anciennes images n'a jamais pu être faite (`tags.delete` refusé, nos comptes n'ont que le rôle Writer) ; d'après ADR-0006, `e0f52c1` est à supprimer, et `769b4d9` aussi dès que le DAG a tourné une semaine en vert sur `15c0437` | 6.3 | Demande au prof, dans le mail du point 2 |

## 🟢 Fait depuis le 2026-11-07

| # | Quoi | Consigne |
|---|---|---|
| 11 | Repo **renommé** `de-m2-toes` (minuscules) le 2026-11-08, avant le mail ; liens du repo mis à jour. **Ne plus jamais le renommer** | 1.2 |
| 12 | Pseudo GitHub de Côme **ajouté** au README (`@comebonneviale07-web`) | 1.3 |
| 13 | ADR-0002 : **note datée** en bas (Airbyte a déposé `customer` et `payment_details`, sans `pwd`, `card_no`, `cvv`) ; le texte d'origine reste. Dictionnaire de données corrigé. À l'oral : un exemple de « ce qui a mal tourné », trouvé par nous | 10 |
| 13 bis | `fct_order_items` **ajouté** (gold, une ligne par ligne de commande, testé, 209 112 lignes = total de `fct_daily_demand`) | 5.4 |
| 13 ter | Fichiers du step 5 **déplacés** aux chemins de la consigne : `transform/models/marts/`, `transform/models/sources.yml`, `docs/acceptance-criteria.md`, `docs/lineage.md` (le dataset reste `toes_gold`) | 5 |
| 14 | Image `toes-dbt` **reconstruite** : `15c0437`, avec `fct_order_items` et les tests regroupés de la 9.2 ; même empreinte au build, au push et dans le registre ; le DAG pointe dessus | 6, 9.2 |
| 15 | Transcription de la reproduction dans `docs/reproduce.md` (rmi, pull par tag, même résultat, empreintes côte à côte) | 6.2 |
| 16 | `.dockerignore` à la racine | 6.1–6.2 |
| 19 | Venv cassé par un dossier déplacé : noté dans `docs/runbooks/failed-run.md` (« Also seen, less often ») | 7.4 |
| 20 | ADR-0006 écrit (Ugo, Féliz, Thomas) ; chaque ADR a un auteur et au moins deux co-auteurs, chacun de nous est sur cinq ADR ou plus | 6.3, 11.1 |
| 21 | Installation testée depuis un clone vierge de `main` : deux venvs (dbt et l'ingestion n'acceptent pas la même version de `google-cloud-storage`), `dbt build` vert, `terraform plan` sans changement, Airflow démarre avec `toes_daily` | 11 |

## 🟢 Les étapes, pour mémoire, avec la preuve

| Étape | Preuve |
|---|---|
| 2 à 5 : bronze, ingestion, entrepôt, dbt | `docs/progress.md`, ADR 0002 à 0005 |
| 6 : images, reproduction, tags | `docs/reproduce.md`, ADR-0006 |
| 7 : DAG, idempotence, quality gate, back-fill, runbook | `docs/orchestration.md`, `docs/runbooks/failed-run.md`, ADR-0007 |
| 8 : Terraform, CI, dérive, state distant | `docs/infra.md`, `infra/README.md`, ADR-0008 |
| 9 : labels, budget, plus gros coût, optimisation, registre | `docs/costs.md`, ADR-0009 |
| 10 : classification, matrice, tags, accès réduit, effacement testé | `docs/governance.md`, `docs/runbooks/erasure.md`, ADR-0010 |
| 11 : plan de défense | `docs/defence.md`, [04-soutenance.md](04-soutenance.md) |

## Ordre conseillé d'ici au 10/11

1. **Aujourd'hui (08/11)** : points 1 et 2 (renvoyer l'invitation, envoyer le mail) ; points 3 et 4 (chacun ouvre sa PR `Claimed by`, un autre l'approuve).
2. **Demain (09/11)** : point 5 (la vidéo), qui fait aussi le point 6 (le run vert) ; relire le schéma (point 10) juste avant.
3. **Veille au soir** : points 7 et 8 (pitch chronométré, questions croisées), relecture de `docs/defence.md`.
4. **Si la réponse arrive** : point 9 ; points 17 et 18 seulement si le temps le permet.
