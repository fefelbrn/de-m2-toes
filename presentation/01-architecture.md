# L'architecture, telle qu'elle tourne le 2026-11-07

## Le problème, en une phrase

La boutique (Albert's Marketplace) tourne sur une seule base PostgreSQL que les
analystes interrogent directement : leurs chiffres d'affaires ne concordent pas
(commandes dupliquées), la base ne garde pas d'historique, les cartes et mots de
passe sont dans les tables qu'ils lisent, et l'équipe ML veut les ventes par
produit, pays et jour, chaque jour, ce que rien ne calcule.

## Le schéma

```mermaid
flowchart LR
  subgraph src[Sources]
    exp[/Export CSV v1.0.0<br/>27 tables, une fois/]
    pg[(PostgreSQL de la boutique<br/>simulateur albert-marketplace)]
    kf[[Kafka<br/>topic clickstream]]
  end

  subgraph ing[Ingestion, images Docker toes-ingestion]
    e1[export_to_bronze.py<br/>étape 2]
    ab[Airbyte<br/>9 tables, incrémental sur l'id]
    ex[extract_orders.py<br/>curseur order_id]
    ed[extract_day.py<br/>un jour de boutique par run]
    cc[consume_clickstream.py<br/>au moins une fois, JSON Schema]
  end

  subgraph gcs["Cloud Storage : gs://data-engineering-i2-toes-futcn"]
    br[(Bronze, Parquet zstd<br/>bronze/TABLE/ingest_date=…<br/>bronze/postgres/…, extract/, extract_day/, clickstream/<br/>Nearline 30 j, Coldline 90 j, Archive 365 j)]
    dlq[(bronze/_dlq/<br/>événements rejetés)]
  end

  subgraph bq["BigQuery, europe-west1"]
    tb[(toes_bronze<br/>tables externes)]
    sv[(toes_silver<br/>8 vues staging, int_order_lines)]
    gd[(toes_gold<br/>fct_order_items, fct_daily_demand, dim_*)]
    wh[(toes_warehouse<br/>copies optimisées de l'étape 4)]
  end

  subgraph orch[Airflow, localhost:8088]
    dag{{toes_daily, @daily<br/>extract_orders + extract_order_items → dbt_build}}
  end

  exp --> e1 --> br
  pg --> ab --> br
  pg --> ex --> br
  pg --> ed --> br
  kf --> cc --> br
  cc --> dlq
  br --> tb
  tb -- "dbt build (images toes-dbt)<br/>tests = quality gate" --> sv --> gd
  tb --> wh
  dag -. lance .-> ed
  dag -. lance .-> sv
  dag -. "échec : issue GitHub" .-> alert[Personne d'astreinte]
  gd --> an[Analystes]
  gd --> ml[Équipe ML : demande quotidienne]

  tf[[Terraform infra/terraform/<br/>bucket, 4 datasets, 25 accès, taxonomie, labels<br/>state : gs://…-toes-tfstate]] -. gère .-> gcs
  tf -. gère .-> bq
```

## Chaque brique, et la décision qui la justifie

| Brique | Ce qu'elle fait | ADR |
|---|---|---|
| Deux niveaux : fichiers + entrepôt | Le brut ne change jamais dans le bucket ; tout ce qui est modélisé est dans BigQuery, reconstructible depuis bronze | [0001](../docs/adr/0001-target-architecture.md) |
| Bronze | Parquet zstd, tout en texte, une partition par jour d'arrivée ; rien n'est modifié à l'arrivée | [0002](../docs/adr/0002-bronze-layout.md) |
| Ingestion | Base : incrémental sur l'id (Airbyte et nos extracteurs). Clickstream : consommateur Kafka, au moins une fois, avec une file des rejets | [0003](../docs/adr/0003-ingestion-modes.md) |
| BigQuery | À la demande, chaque requête plafonnée à 1 GiB | [0004](../docs/adr/0004-warehouse-pricing.md) |
| dbt | Vues en staging, tables à partir des jointures, rien d'incrémental | [0005](../docs/adr/0005-materialisations.md) |
| Images Docker | Taguées avec le commit (`toes-ingestion:f56c098`, `toes-dbt:15c0437`), empreinte notée à côté, dans le registre de la classe `dataeng` | [0006](../docs/adr/0006-image-tags.md) |
| Airflow | Un DAG quotidien ; chaque tâche reçoit son jour (`RUN_DATE`), jamais l'horloge ; relancer un jour est sans danger | [0007](../docs/adr/0007-idempotency.md) |
| Terraform | Le bucket, les datasets, les accès, la taxonomie, en code ; state dans un bucket versionné | [0008](../docs/adr/0008-remote-state.md) |
| Coûts | Labels `team`, `environment`, `layer`, `managed_by` sur chaque ressource | [0009](../docs/adr/0009-cost-attribution.md) |
| Gouvernance | Chaque colonne a une classe ; tags de politique sur les colonnes sensibles ; gold sans colonne personnelle | [0010](../docs/adr/0010-data-classification.md) |

## Le chemin d'une commande, de bout en bout

1. Un client commande sur la boutique : une ligne dans `orders` et `order_items` de PostgreSQL.
2. Chaque nuit, le DAG `toes_daily` lance `extract_day.py` pour un jour de la
   boutique (date du run − 39 jours, l'horloge de la boutique a du retard) :
   un fichier par table et par jour dans `bronze/extract_day/`, remplacé s'il existe déjà.
3. `dbt_build` : les vues de staging relisent bronze, gardent une ligne par clé
   (les doublons d'Airbyte et de l'extracteur disparaissent), `int_order_lines`
   retire les commandes copiées par la source et ajoute le pays, puis
   `fct_daily_demand` agrège par jour, produit et pays.
4. Chaque modèle est testé juste après sa construction ; un test rouge saute tout
   ce qui en dépend : gold n'est pas reconstruit avec une donnée fausse.
5. Les analystes et l'équipe ML lisent `toes_gold.fct_daily_demand`.

## Les chiffres à avoir en tête

| Quoi | Chiffre | Où c'est prouvé |
|---|---|---|
| Un `dbt build` complet | 52 jobs, ~840 MiB facturés depuis l'ajout de `fct_order_items` ; l'optimisation de la 9.2 l'avait fait passer de 1 020 à 753 MiB | `docs/costs.md` |
| Le premier poste de coût | Les requêtes BigQuery : 17,3 GiB facturés en 30 jours, en pics les jours de travail | `docs/costs.md` |
| Le coût total au prix catalogue | ~0,26 $/mois, 0 $ dans le gratuit (partagé par toute la classe) | registre, `docs/costs.md` |
| Un jour de boutique | ~250 commandes, ~450 lignes | `docs/orchestration.md` |
| Le quality gate | ligne empoisonnée : gold non reconstruit, 18 nœuds sautés | `docs/orchestration.md` |
| Un effacement RGPD | 22 fichiers, 32 lignes, 5 min 16 s ; des copies survivent 7 à 14 jours | `docs/runbooks/erasure.md` |
| Terraform | `plan` dit *No changes* après import, dérive, accès, labels, taxonomie | `docs/infra.md` |

## Ce qui ne tourne pas comme le schéma le laisse croire (à dire si on vous le demande)

- Airflow tourne **sur un portable** : pas de run quand le portable est éteint.
- Les jobs tournent avec **les comptes Google de chacun** : on ne peut pas créer de compte de service.
- Tout le monde dans la classe est **éditeur du projet** : nos accès nommés et nos tags existent, mais les rôles du projet passent au-dessus (`docs/governance.md`, écarts).
- Le DAG ne lance une amélioration de dbt qu'après une **reconstruction de l'image** et un changement de tag : c'est ce qu'on a fait le 2026-11-08 (`toes-dbt:15c0437`, avec les tests regroupés de la 9.2 et `fct_order_items`).
