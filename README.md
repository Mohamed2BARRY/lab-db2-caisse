# Lab Db2 : qualité des données d'une caisse de compensation

Un Db2 12.1 Community Edition en conteneur Docker, un modèle de données
inspiré d'une caisse de compensation AVS suisse, des anomalies de qualité
cachées dans les données, des requêtes SQL qui les détectent, et un job
ETL (Talaxie, fork communautaire de Talend Open Studio 8) qui en
reproduit une.

Toutes les données sont **fictives** : les numéros AVS et IDE sont
inventés et ne respectent pas la clé de contrôle des vrais numéros.

## Environnement de réalisation

Le lab a été monté et testé sur **macOS, sur un Mac Apple Silicon** :

| Composant | Version |
|---|---|
| Machine | MacBook Air, puce Apple Silicon (arm64) |
| Système | macOS 27.0.1 |
| Conteneurs | Docker Desktop, émulation x86_64 par Rosetta |
| Base de données | Db2 12.1.6.0 Community Edition (image x86_64, émulée) |
| Pilote JDBC | IBM JCC 4.39.19 (`db2jcc4.jar`) |
| ETL | Talaxie 9.1.0 (fork de Talend Open Studio 8), JDK 21 Temurin |
| Client SQL | DBeaver |

Sur un PC Linux ou un Mac Intel, l'image Db2 tourne nativement, sans
émulation, et l'initialisation est plus rapide ; ces configurations
n'ont pas été testées. Les scripts du dossier `scripts/` sont en bash :
sous Windows, il faut les lancer depuis WSL ou Git Bash.

## Contenu

```
docker-compose.yml        Db2 Community Edition (image x86_64)
.env.example              mot de passe de l'instance, à copier en .env
sql/
  00_purge.sql            supprime tout ce que créent 01, 02 et 03
  01_schema_et_donnees.sql  modèle, commentaires de catalogue, données
  02_exploration.sql      catalogue, contraintes, profilage, anomalies,
                          spécificités Db2, plans d'exécution
  03_table_rejets.sql     table alimentée par le job ETL
scripts/
  attendre_db2.sh         attend la fin de l'initialisation de Db2
  executer_sql.sh         exécute un script SQL dans le conteneur
  charger.sh              déroule 01, 02 et 03 et affiche un bilan
  reinitialiser.sh        purge et recharge (ou réinstalle tout)
talaxie/
  README.md               configuration et procédure d'import du job
  LAB_DB2_rejet_contrat.zip  export du job ETL, à importer dans Talaxie
docs/
  depannage.md            erreurs rencontrées et leurs solutions
  execution_job_talaxie.png  capture de l'exécution du job
```

## Prérequis

* **Docker Desktop**, lancé (la baleine doit être visible dans la barre
  de menus), avec au moins 6 Go de RAM et 20 Go de disque alloués
  (Settings → Resources). Avec Colima à la place de Docker Desktop,
  installer aussi le plugin Compose : `brew install docker-compose`.
* **Mac Apple Silicon** : l'image Db2 n'existe qu'en x86_64 et tourne
  sous émulation. Installer Rosetta, puis activer *Use Rosetta for
  x86_64/amd64 emulation* dans les réglages de Docker Desktop :
  ```bash
  softwareupdate --install-rosetta --agree-to-license
  ```
* **Réseau et disque** : le premier lancement télécharge une image de
  plusieurs Go, puis initialise Db2 en 10 à 20 minutes sous émulation.
* **Port 50000 libre**, et aucun autre conteneur nommé `db2` sur la
  machine (`docker ps -a`).
* Pour la partie ETL : Talaxie et un JDK 21 (voir `talaxie/README.md`).

## Démarrage

### 1. Récupérer le dépôt

```bash
git clone https://github.com/Mohamed2BARRY/lab-db2-caisse.git
cd lab-db2-caisse
```

Toutes les commandes qui suivent se lancent depuis ce dossier. Si le
dépôt a été récupéré par *Download ZIP* plutôt que par `git clone`, les
scripts peuvent perdre leur droit d'exécution (`permission denied`) :
```bash
chmod +x scripts/*.sh
```

### 2. Créer le fichier `.env`

Le mot de passe de l'instance Db2 n'est pas versionné : le fichier
`.env` est exclu par le `.gitignore`, et un `git clone` ne le récupère
donc pas. Il faut le créer à partir du modèle fourni :

```bash
cp .env.example .env
```

Puis ouvrir `.env` et remplacer `ChangezMoi2026` par le mot de passe de
votre choix :

```
DB2INST1_PASSWORD=VotreMotDePasse
```

Ce mot de passe est celui de l'utilisateur `db2inst1`. C'est lui qu'il
faudra saisir dans DBeaver et au lancement du job Talaxie.

Il n'est appliqué qu'à la **création** de l'instance, au premier
démarrage du conteneur. Modifier `.env` ensuite ne change pas le mot de
passe d'une instance existante : il faut la recréer avec
`./scripts/reinitialiser.sh --complet`.

Sans fichier `.env`, `docker compose up -d` s'arrête avec le message
`Definissez DB2INST1_PASSWORD dans le fichier .env`.

### 3. Lancer Db2 et charger les données

```bash
docker compose up -d
./scripts/charger.sh          # attend Db2, puis déroule 01, 02 et 03
```

`charger.sh` attend d'abord la fin de l'initialisation de Db2 (10 à 20
minutes au premier lancement), puis exécute dans l'ordre :

| Script | Rôle |
|---|---|
| `01_schema_et_donnees.sql` | crée le schéma `CAISSE`, les tables, les commentaires et les données |
| `02_exploration.sql` | catalogue, contraintes, profilage, anomalies, spécificités Db2, plans d'exécution |
| `03_table_rejets.sql` | crée la table `REJET_CONTRAT` alimentée par le job ETL |

Un script se rejoue aussi seul :
`./scripts/executer_sql.sh sql/02_exploration.sql`.

Chaque script affiche son nombre d'erreurs et d'avertissements, et écrit
son résultat complet dans `logs/`. Sur une base fraîchement chargée,
les trois scripts doivent passer **sans erreur**. Rejouer 02 seul sans
réinitialiser produit deux erreurs attendues : les tables d'EXPLAIN et
l'index `IX_SAL_ANNEE` existent déjà. Pour tout rejouer proprement,
utiliser `./scripts/reinitialiser.sh`.

Ensuite, pour la partie ETL, voir [Le flux ETL](#le-flux-etl-talaxie). Pour une session interactive :

```bash
docker exec -ti db2 bash -c "su - db2inst1"
db2 connect to testdb
db2 "SELECT * FROM CAISSE.CONTRAT"
```

### Connexion depuis un client (DBeaver, Talaxie…)

| Paramètre | Valeur |
|---|---|
| Hôte / port | `localhost` / `50000` |
| Base | `TESTDB` |
| Utilisateur | `db2inst1` |
| Mot de passe | celui du fichier `.env` |
| URL JDBC | `jdbc:db2://localhost:50000/TESTDB:currentSchema=CAISSE;` |
| Classe du pilote | `com.ibm.db2.jcc.DB2Driver` |

## Le modèle

| Table | Contenu |
|---|---|
| `AFFILIE` | employeurs affiliés (état A actif, S suspendu, R radié) |
| `ASSURE` | personnes, identifiées par leur numéro AVS |
| `CONTRAT` | rattachement d'un assuré à un employeur, avec période |
| `SALAIRE_ANNONCE` | salaire déclaré par contrat et par année |
| `COTISATION` | cotisations par employeur, année et branche (AVS, AI, APG, AF) |
| `REJET_CONTRAT` | rejets écrits par le job ETL |

La documentation du catalogue est volontairement partielle : seules
quelques colonnes portent un `COMMENT ON` (colonne `REMARKS` de
`SYSCAT.COLUMNS`), comme sur un socle ancien.

## Résultats attendus du script 02

| Requête | Ce qu'elle trouve |
|---|---|
| C1 | `REF_INTERNE` rempli à 12,5 % (champ abandonné) |
| C2 | codes `CO_TYPE` non documentés : `AUX`, `XXX` |
| D1 | contrat 5005 : date de fin antérieure au début |
| D2 | contrats 5002 et 5003 qui se chevauchent (même assuré, même employeur) |
| D3 | deux assurés sans date de naissance ou sans sexe |
| D4 | deux « Sophie Benoit » sous deux numéros AVS |
| D5 | salaire à 0 (5008/2025) et à 8,1 millions (5011/2025) |
| D6 | contrat 5006 actif après la radiation de l'employeur 1003 |
| D7 | contrat 5014 : **faux positif** (clos en 2019, avant les annonces chargées) |
| D7bis | contrat 5012 : vrai trou de déclaration en 2024 (règle bornée dans le temps) |
| D8 | assuré 756.1357.2468.02 sans aucun contrat |
| D9 | salaires 2024 annoncés pour les contrats 5002 et 5005, hors de leur période |
| E4 | 1 contrat avec le piège des `NULL`, 11 sans |
| F | `TBSCAN` maintenu malgré l'index : sur 20 lignes, l'index ne paie pas |

## Le flux ETL (Talaxie)

Le dépôt fournit l'export du job dans
`talaxie/LAB_DB2_rejet_contrat.zip`. Le job lit `CAISSE.CONTRAT`, garde
les contrats dont la date de fin précède la date de début (le contrôle
D1, cette fois en ETL) et les écrit dans `CAISSE.REJET_CONTRAT`.

```
JDBCInput ──> tMap (filtre) ──> JDBCOutput
```

En résumé, une fois Db2 chargé :

1. Installer Talaxie et un JDK 21, puis créer un projet local vide au
   premier lancement de Talaxie (l'import se fait dans un projet ouvert).
2. Récupérer le pilote JDBC dans le conteneur :
   `docker cp db2:/opt/ibm/db2/V12.1/java/db2jcc4.jar ~/drivers_db2/`
3. Importer l'archive dans Talaxie (*Job Designs* → *Import items*).
4. Lancer le job et saisir, quand Talaxie le demande, le mot de passe
   du fichier `.env`. Puis vérifier :
   `SELECT * FROM CAISSE.REJET_CONTRAT` doit contenir une seule ligne,
   le contrat 5005.

Exécution réussie du job dans Talaxie 9.1.0 (Java 21) : 14 contrats
lus, 1 rejet écrit (le contrat 5005), code de sortie 0.

![Exécution du job LAB_DB2_rejet_contrat dans Talaxie](docs/execution_job_talaxie.png)

La procédure détaillée, la configuration de chaque composant et les
raisons des choix techniques (composants JDBC génériques, Java 21) sont
dans [`talaxie/README.md`](talaxie/README.md).

## Refaire le test

```bash
./scripts/reinitialiser.sh             # purge CAISSE et redéroule 01 à 03 (~1 min)
./scripts/reinitialiser.sh --complet   # détruit conteneur et volume, réinstalle Db2, redéroule 01 à 03
```

Les deux variantes se terminent par `charger.sh`, qui redéroule 01, 02
et 03. La purge douce supprime le schéma `CAISSE` et les tables
d'EXPLAIN ; la base `TESTDB` reste en place. Pour ne vider
que la table de rejets avant de relancer le job ETL :

```bash
docker exec db2 su - db2inst1 -c "db2 connect to testdb && db2 'DELETE FROM CAISSE.REJET_CONTRAT'"
```

Pour arrêter le lab sans rien perdre : `docker compose stop`. Le
conteneur redémarre seul avec Docker Desktop (`restart: unless-stopped`) ;
si Docker Desktop est fermé ou le Mac a redémarré, relancer Docker
Desktop puis `./scripts/attendre_db2.sh`.

Pour tout supprimer : `docker compose down -v`.

## Points propres à Db2 LUW rencontrés

* `LABEL ON` n'existe que sur Db2 for z/OS et Db2 for i ; sur LUW, seul
  `COMMENT ON` est disponible.
* Un nom de table non qualifié se résout dans le schéma de l'utilisateur
  connecté (`DB2INST1`), d'où le `currentSchema` dans l'URL JDBC.
* `DROP SCHEMA ... RESTRICT` exige un schéma vide.
* Les tables d'EXPLAIN sont créées dans `SYSTOOLS` ; `db2exfmt` met un
  plan en forme.
* Le pilote JCC 4 de Db2 12.1 n'a plus besoin de licence pour une base
  LUW ; la licence Db2 Connect (`db2jcc_license_cisuz.jar`) reste
  nécessaire pour z/OS et IBM i.

Le détail des erreurs et de leurs solutions est dans
[`docs/depannage.md`](docs/depannage.md).
