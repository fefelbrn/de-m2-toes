# Tout relancer après un `git pull`

Testé le 2026-11-07 sur un clone vierge de `main` : installation, `dbt build`
(`PASS=51 WARN=1`), `terraform plan` (*No changes*), Airflow démarré et `toes_daily`
chargé sans erreur. Non refait ce jour-là : un run complet du DAG, qui demande le
simulateur de la boutique (le dernier run vert date du 2026-11-04).

Dans l'ordre. Chaque bloc dit ce qu'on doit voir ; si ce n'est pas le cas,
arrêtez-vous là. Toutes les commandes partent de la racine du repo, sauf mention.

## 0 · Une fois par machine

Outils : Docker Desktop, `gcloud`, Python 3.13, `git`, `gh`, Terraform 1.17.

```bash
git clone https://github.com/fefelbrn/de-m2-toes.git && cd de-m2-toes
gcloud auth login                                  # votre compte de l'école
gcloud auth application-default login              # le même, pour Python, dbt et Terraform
gcloud config set project data-engineering-i2
gcloud auth configure-docker europe-west1-docker.pkg.dev
cp .env.example .env                               # à remplir : voir ci-dessous
cp orchestration/.env.example orchestration/.env   # à remplir aussi
python3.13 -m venv .venv                           # dbt, et les scripts d'exercice (poison_row, erasure)
.venv/bin/pip install -r transform/requirements.txt pyarrow==25.0.1
python3.13 -m venv .venv-ingestion                 # seulement pour lancer l'ingestion hors Docker
.venv-ingestion/bin/pip install -r ingestion/requirements.txt
```

**Deux venvs, pas un** : `dbt-bigquery 1.12.1` exige `google-cloud-storage < 3.2`,
l'ingestion épingle `3.17.1`. Installés ensemble, pip s'arrête sur
`ResolutionImpossible` (constaté le 2026-11-07 sur un clone vierge). En
production, chacun tourne dans sa propre image : le conflit n'existe que sur un
portable.

`.env` (racine) : `GCP_PROJECT_ID=data-engineering-i2`, `GCP_REGION=europe-west1`,
`BUCKET=data-engineering-i2-toes-futcn`,
`DATABASE_URL=postgresql://postgres:postgres@localhost:5432/marketplace`.

`orchestration/.env` : `AIRFLOW_JWT_SECRET=$(openssl rand -hex 32)`,
`TOES_DATABASE_URL=postgresql://postgres:postgres@host.docker.internal:5432/marketplace`,
`TOES_ADC_HOST_PATH=/Users/<vous>/.config/gcloud/application_default_credentials.json`,
et pour l'alerte un jeton GitHub (Issues en lecture et écriture, ce repo seulement).

**Si le venv a été déplacé avec le dossier**, la commande `dbt` ne marche plus
(chemin cassé) : appelez `.venv/bin/python3 -m dbt.cli.main …` à la place de `dbt …`,
ou recréez le venv.

## À chaque séance

```bash
git switch dev && git pull
source .venv/bin/activate               # le venv de dbt
gcloud auth application-default login   # si BigQuery répond "Reauthentication is needed"
```

## 1 · La boutique (la source)

Dans le dossier du simulateur fourni par le cours (`albert-marketplace/`, à côté du repo) :

```bash
docker compose up
```

À voir : PostgreSQL sur `localhost:5432` (base `marketplace`, `postgres`/`postgres`),
Kafka sur `localhost:9092`, de nouvelles commandes qui arrivent. Vérifier :

```bash
psql postgresql://postgres:postgres@localhost:5432/marketplace -c "select max(order_date), count(*) from orders"
```

## 2 · Vérifier que GCP répond

```bash
bq ls --project_id=data-engineering-i2 | grep toes          # toes_bronze, toes_silver, toes_gold, toes_warehouse
gcloud storage ls gs://data-engineering-i2-toes-futcn/bronze/ | head
```

## 3 · Transformer : silver et gold

```bash
cd transform
dbt build --profiles-dir .        # ou : python3 -m dbt.cli.main build --profiles-dir .
cd ..
```

À voir : `Done. PASS=51 WARN=1 ERROR=0 … TOTAL=52`, en ~25 s (vérifié sur un clone vierge de `main`, 2026-11-07). Le seul avertissement
(`ac7_no_unexplained_free_sale`) est connu et documenté.

Le rapport du jour :

```bash
bq query --nouse_legacy_sql "SELECT order_date, SUM(units_sold) AS units, ROUND(SUM(revenue),2) AS revenue
FROM \`data-engineering-i2.toes_gold.fct_daily_demand\` GROUP BY 1 ORDER BY 1 DESC LIMIT 5"
```

## 4 · Orchestrer : Airflow

Les images doivent être sur la machine (Airflow n'a pas de connexion au registre) :

```bash
docker pull europe-west1-docker.pkg.dev/data-engineering-i2/dataeng/toes-ingestion:f56c098
docker pull europe-west1-docker.pkg.dev/data-engineering-i2/dataeng/toes-dbt:15c0437
cd orchestration
docker compose up -d
docker compose ps                 # airflow-apiserver, -scheduler, -dag-processor, airflow-db, docker-proxy : Up
```

Interface : http://localhost:8088 (le port 8080 est laissé au lab L07). Le DAG
`toes_daily` est en pause à la création : l'activer, puis **Trigger**.

À voir : `extract_orders` et `extract_order_items` verts, puis `dbt_build` vert.
Le jour de boutique copié = date du run − 39 jours (`SOURCE_LAG_DAYS`).

Si c'est rouge : [`docs/runbooks/failed-run.md`](../docs/runbooks/failed-run.md).

```bash
docker compose down               # à la fin ; les runs restent dans la base d'Airflow
cd ..
```

## 5 · L'infrastructure : Terraform

```bash
cd infra/terraform
terraform init                    # une fois par machine
terraform plan                    # doit dire : No changes. Your infrastructure matches the configuration.
cd ../..
```

Ne jamais faire `apply` sans un plan relu et enregistré (`plan -out=…`), puis
supprimer le fichier `.tfplan`.

## 6 · Les exercices qui prouvent que ça protège

**Le quality gate (ligne empoisonnée, étape 7.3)** :

```bash
python orchestration/drills/poison_row.py add        # une ligne avec p_id NULL dans bronze (venv de dbt activé)
cd transform && dbt build --profiles-dir . 2>&1 | grep -E "FAIL|Done" ; cd ..
# attendu : FAIL 2 row_checks_stg_order_items_…, ERROR=1, int_order_lines et tout ce qui en dépend sautés : gold non reconstruit
python orchestration/drills/poison_row.py remove     # NE PAS OUBLIER
cd transform && dbt build --profiles-dir . | tail -1 ; cd ..   # retour au vert
```

**La dérive Terraform (étape 8.3)** : déjà faite et documentée dans
[`docs/infra.md`](../docs/infra.md) ; pour la refaire, changer la règle Nearline
à 45 jours avec `gcloud`, `terraform plan` (1 to change), puis `apply` pour revenir à 30.

**Une colonne classée (étape 10.2)** :

```bash
bq query --nouse_legacy_sql --nouse_cache "SELECT COUNT(r_desc) FROM \`data-engineering-i2.toes_warehouse.review\`"
```

Depuis un compte sans « Fine-Grained Reader » au niveau du projet : refusé.
Depuis nos comptes : accepté, parce que ce rôle est donné à tous les étudiants
(écart documenté dans [`docs/governance.md`](../docs/governance.md)).

**Retrouver une personne (étape 10.3, lecture seule)** :

```bash
python scripts/erasure.py find <c_id>             # venv de dbt activé
```

Ne lancez `erase` que pour une vraie demande, en suivant
[`docs/runbooks/erasure.md`](../docs/runbooks/erasure.md).

## 7 · Les coûts (étape 9)

```bash
bq query --nouse_legacy_sql "SELECT l.value AS invocation, COUNT(*) AS jobs, ROUND(SUM(total_bytes_billed)/POW(1024,2)) AS mib_billed
FROM \`region-europe-west1\`.INFORMATION_SCHEMA.JOBS, UNNEST(labels) l
WHERE l.key='dbt_invocation_id' AND creation_time > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 DAY)
GROUP BY 1"
```

Un build ≈ 52 jobs, ≈ 840 MiB facturés (2026-11-07, avec `fct_order_items` ; 753 MiB avant son ajout).
