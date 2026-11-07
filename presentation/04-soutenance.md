# La soutenance, session 12

**15 minutes : 10 de pitch, 5 de questions.** Les questions viennent du prof et
des autres groupes ; chaque membre est interrogé sur **une décision qu'il n'a pas
choisie**. Ce qui est noté à l'oral : savoir **pourquoi**, pas décrire **quoi**.
Tout le monde a construit les mêmes briques ; ce qui distingue un groupe, ce sont
ses choix, leur coût, et ce qui l'a fait changer d'avis.

Les trois règles du prof, à respecter à la lettre :

1. **Le milieu du pitch (4 minutes) est le pitch** : deux décisions en profondeur,
   avec les alternatives et le coût. Pas une visite de chaque brique.
2. **Raconter un échec.** Un groupe qui annonce dix semaines sans accroc ment ou
   ne regardait pas.
3. **Chaque réponse sur une décision dit ce qui nous ferait changer d'avis** : un
   seuil, un volume, un nouveau besoin. Sans ça, c'est une description, pas une défense.

## Le pitch, minute par minute (10 min)

Répartition proposée ; à ajuster. Répétez **une fois avec un chronomètre** et
coupez ce qui déborde : sans répétition, on finit à 14 minutes et on est coupé
avant la partie intéressante.

### 0:00–1:00 · Le problème, sans architecture (Féliz)

> La boutique tourne sur une seule base PostgreSQL, et les analystes l'interrogent
> directement. Résultat : trois rapports, trois chiffres d'affaires, parce que la
> source duplique des commandes. Aucune histoire : ce qui change est écrasé. Les
> cartes et les mots de passe sont dans les tables qu'ils lisent. Et l'équipe ML
> attend les ventes par produit, par pays et par jour, chaque jour : rien ne les
> calcule. Notre travail : une seule version des chiffres, chaque jour, sans
> donnée sensible là où elle n'a rien à faire.

### 1:00–3:00 · Ce qu'on a construit, au niveau du schéma (Thomas)

Montrer le schéma ([01-architecture.md](01-architecture.md)), de gauche à droite :

> Trois sources : la base, le clickstream Kafka, un export historique. Tout arrive
> sans modification dans un bucket, en Parquet : c'est bronze, notre preuve de ce
> qui est arrivé. BigQuery lit bronze ; dbt construit silver, une ligne par fait,
> doublons retirés, et gold, la table de demande quotidienne. Airflow lance tout
> chaque nuit et ouvre une issue GitHub si ça casse. Terraform décrit
> l'infrastructure ; chaque ressource porte nos labels de coût ; chaque colonne a
> une classe de sensibilité.

Une phrase par brique, pas plus. **Ne pas** détailler les commandes.

### 3:00–5:00 · Décision 1 : relancer un jour ne duplique jamais (Ugo, ADR-0007)

> Un pipeline quotidien sera relancé : un retry, une correction, un back-fill. Et
> BigQuery n'impose aucune unicité. On avait trois options : supprimer puis
> réinsérer, faire un MERGE sur une clé, ou remplacer. On a choisi de remplacer
> partout : l'extracteur réécrit le fichier du jour au même nom, le staging garde
> une ligne par clé, les tables au-dessus sont reconstruites entières.
>
> La preuve : un back-fill de quatre jours, avec les comptes écrits avant de le
> lancer ; ils sont tombés juste, silver et gold inchangés.
>
> Ce que ça coûte : chaque run reconstruit tout, donc le coût suit l'historique,
> pas le jour. Et c'est sûr en séquence, pas en parallèle : notre back-fill a lancé
> quatre builds en même temps, trois sont tombés sur le même seed.
>
> Ce qui nous ferait changer : `int_order_lines` au-delà d'une minute ou de 10 GB
> par build ; on passerait en incrémental sur `order_id`, et il faudrait définir
> ce que « nouveau » veut dire pour une commande dont la copie arrive plus tard.

### 5:00–7:00 · Décision 2 : l'accès se décide par la classe de la colonne (Côme, ADR-0010)

> Chaque colonne de l'entrepôt a une classe : publique, interne, pseudonyme,
> contact, ou non classée pour le texte libre, parce qu'on ne sait pas ce qu'un
> client y a écrit. On aurait pu faire une vue par consommateur, un dataset par
> niveau, ou faire confiance. On a choisi de taguer la colonne : une règle qui
> survit à la table suivante.
>
> Ce que ça coûte, et on l'a vu : un tag peut ne protéger rien, en silence. Nos
> deux colonnes taguées ne nous ont rien refusé, parce que le rôle de lecteur est
> donné à tous les étudiants au niveau du projet. Et BigQuery a refusé de taguer
> le téléphone dans bronze : table externe simple. D'où une deuxième ligne qui ne
> dépend pas des tags : gold, la seule couche que lisent les analystes et le ML,
> ne contient aucune colonne personnelle.
>
> Ce qui nous ferait changer : si les tags échouent encore en silence, un dataset
> séparé pour les colonnes sensibles. Plus grossier, mais il tient.

### 7:00–9:00 · Ce qui a mal tourné, et ce qu'on a fait (Nicolas)

Deux histoires, pas plus, racontées avec les chiffres :

> **Notre quality gate était une alarme, pas un verrou.** On a injecté une ligne
> fausse : `dbt run` puis `dbt test` a publié gold d'abord et testé ensuite ;
> 99 990 € de chiffre d'affaires qui n'existait pas ont atteint la table des
> analystes avant que le test sonne. On est passé à `dbt build` : chaque modèle
> testé juste après sa construction ; refait, 29 nœuds sautés, gold intact.
>
> **Notre script d'effacement RGPD a failli effacer un autre client.** En le
> testant sur un vrai client, on a vu que quatre de ses événements existaient aussi
> sous un autre client, dans la même session. En suivant la session, on aurait
> effacé l'autre personne. On l'a corrigé avant de lancer. Et le test nous a appris
> qu'Airbyte avait déposé des dates d'expiration de carte que notre documentation
> disait jamais ingérées.

### 9:00–10:00 · Ce qu'on ferait avec un mois de plus (Féliz)

> Bronze en tables BigLake, pour que les tags protègent enfin le téléphone et
> l'adresse. Des labels sur chaque requête dbt, pour attribuer notre premier poste
> de coût. Un registre d'images à nous, avec une politique de rétention. Et
> surtout : retirer les rôles larges du projet, pour que les accès qu'on a écrits
> dans Terraform soient les seuls qui comptent.

## La vidéo (11.2) : 5–8 minutes, chacun parle

**Obligatoire à l'écran :** le pipeline qui s'exécute vraiment, un run du DAG qui
passe au vert, les données qui arrivent, une requête qui renvoie des lignes qui
n'existaient pas avant. **Interdit, éliminatoire :** commenter l'écran de
quelqu'un d'autre, ou un pipeline qu'on n'a pas lancé. **Garder les erreurs** :
une panne diagnostiquée à l'écran vaut mieux qu'un parcours parfait.

| Temps | Qui | À l'écran | Quoi dire |
|---|---|---|---|
| 0:00–1:00 | Féliz | Le schéma | Ce que fait la plateforme, pour qui |
| 1:00–2:30 | Thomas | Airflow, `toes_daily`, **Trigger** ; les tâches qui passent au vert | Ce que fait chaque tâche pendant qu'elle tourne ; le jour de boutique = date du run − 39 |
| 2:30–3:30 | Ugo | `gcloud storage ls -l …/bronze/extract_day/orders/` : le fichier du jour, son heure | Les données arrivent ; le fichier est remplacé si on relance |
| 3:30–4:30 | Nicolas | BigQuery : la requête du rapport sur `fct_daily_demand` | Les lignes du nouveau jour, qui n'étaient pas là avant le run |
| 4:30–6:00 | Côme | La ligne empoisonnée : `poison_row.py add`, `dbt build` rouge, gold intact ; `remove` | Ce qui protège le pipeline ; ou un `terraform plan` à *No changes* |
| 6:00–6:30 | Féliz | — | Le mois suivant |

**Avant d'enregistrer :** la boutique tourne (`docker compose up` dans
`albert-marketplace/`), Airflow est démarré, les images sont tirées,
`gcloud auth application-default login` est frais. Faire un essai complet sans
enregistrer. Puis : lien non répertorié dans `README.md`, section en haut.

## Les questions probables, et quoi répondre

Chaque réponse : la décision, son coût, ce qui nous ferait changer.

**« Pourquoi avoir partitionné bronze ainsi, et à cent fois le volume ? »** (ADR-0002)
Par jour d'arrivée : marche pareil pour toutes les tables, chaque chargement est
une nouvelle partition, rien n'est écrasé. Le coût : une question par date de
commande lit tout un chargement ; c'est silver qui partitionne par mois. À ×100,
ce qui grossit, ce sont les copies complètes répétées ; l'incrémental (ADR-0003)
les évite déjà. On changerait si les chargements devenaient si fréquents qu'ils
font des milliers de petits fichiers.

**« Votre pipeline relance un intervalle. Prouvez qu'il ne duplique pas. »** (ADR-0007)
Remplacement à chaque étage ; le back-fill de quatre jours, compté avant, tombé
juste. L'exception : deux builds en même temps.

**« Quelqu'un supprime votre fichier de state cet après-midi. Racontez la matinée. »** (ADR-0008)
Personne ne fait `apply` : le plan voudrait tout créer. On restaure la version
précédente (le bucket est versionné), puis `plan` doit dire *No changes*. Si le
bucket a disparu, on réadopte avec les blocs `import`, qu'on a gardés pour ça.

**« Un analyste a besoin de la ville, pas de la rue. Que se passe-t-il ? »** (ADR-0010)
Les deux sont `pii.contact`, dans bronze seulement, qu'aucun analyste ne lit. Il
ouvre une demande ; un ingénieur ajoute la ville à un modèle gold, relu en PR ; la
rue ne quitte jamais bronze. Et on le dit : aujourd'hui, les rôles du projet
laisseraient tout étudiant lire les deux.

**« Quelle est la chose la plus chère, et comment le savez-vous ? »** (ADR-0009, registre)
Les requêtes BigQuery, lues dans `INFORMATION_SCHEMA.JOBS` : un build facturait 3×
ce qu'il lisait, à cause du minimum de 10 MiB par requête ; regrouper les tests
l'a fait passer de 1 020 à 753 MiB. En stockage : nos images Docker, plus lourdes
que toutes nos données.

**« Pourquoi à la demande et pas des slots ? »** (ADR-0004)
0,06 TiB par mois, dans le TiB gratuit ; les slots se paient même sans requête.
Le coût : une requête sans filtre n'a pas de limite dans la console. On
changerait au-delà de 40 TiB par mois.

**« Pourquoi des vues en staging ? »** (ADR-0005)
Le staging n'est lu qu'une fois par build ; le stocker copierait bronze pour rien.
Le coût : gold n'est frais qu'à la dernière exécution. On changerait si une vue de
staging lisait plus de 100 MB.

**« Que se passe-t-il si un test casse à 3 h du matin ? »** (runbook)
`dbt build` saute tout ce qui en dépend, gold reste sur la dernière version juste,
une issue GitHub est ouverte et assignée à la personne d'astreinte ; le runbook
`failed-run.md` dit où regarder et quand ne pas relancer.

## Si on ne sait pas

Dire ce qu'on sait, puis où c'est écrit : « je ne l'ai pas écrit, mais l'ADR-000X
dit … et ce qui nous ferait changer, c'est … ». Ne jamais inventer un chiffre :
tous les chiffres de ce dossier sont mesurés et datés dans le repo.
