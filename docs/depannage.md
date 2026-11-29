# Dépannage : erreurs rencontrées pendant le montage du lab

## Docker et conteneur

| Symptôme | Cause | Solution |
|---|---|---|
| `zsh: command not found: docker` | Les outils en ligne de commande de Docker Desktop ne sont pas dans le `PATH` | Rouvrir le Terminal ; sinon Settings → Advanced → *System*, ou ajouter `~/.docker/bin` au `PATH` |
| Initialisation de 10 à 20 minutes | Émulation x86 sur Apple Silicon | Attendre `Setup has completed.` (`./scripts/attendre_db2.sh`) |
| Logs `FreeResourcesOnDBShutdown` après l'installation | La base se désactive quand la dernière connexion se ferme ; l'instance continue | Normal. `db2 activate db testdb` la garde ouverte |
| `permission denied` en lançant un script | Droit d'exécution perdu (dépôt téléchargé en ZIP) | `chmod +x scripts/*.sh` |
| `port is already allocated` sur 50000 | Un autre Db2 ou un autre service occupe le port | Arrêter ce service, ou changer `"50000:50000"` en `"50001:50000"` dans `docker-compose.yml` et utiliser le port 50001 dans les clients |
| `container name "/db2" is already in use` | Un conteneur `db2` existe déjà (créé par `docker run` par exemple) | `docker rm -f db2` si on n'en a plus besoin |
| `unknown command: docker compose` | Plugin Compose absent (cas de Colima) | `brew install docker-compose` |
| `SQL30082N` ou `SQLCODE=-4214` à la connexion | Mauvais mot de passe, souvent après modification de `.env` sur une instance existante | Le mot de passe n'est appliqué qu'à la création : `./scripts/reinitialiser.sh --complet` |
| `container ... is not running` | Conteneur arrêté (veille du Mac, redémarrage de Docker) | `docker compose up -d` ; la politique `restart: unless-stopped` évite la récidive |

## SQL et CLP Db2

| Message | Signification | Solution |
|---|---|---|
| `SQL0104N` sur `LABEL ON COLUMN` | Erreur de syntaxe : `LABEL ON` n'existe pas sur Db2 LUW | Utiliser `COMMENT ON` |
| `DB21034E` | Le CLP a transmis le texte au moteur SQL | Message d'accompagnement ; lire la ligne `SQLxxxxN` qui suit |
| `SQL0204N` / `SQLCODE=-204` sur `DB2INST1.xxx` | Objet introuvable : nom non qualifié résolu dans le schéma de l'utilisateur | Qualifier (`CAISSE.xxx`) ou `currentSchema=CAISSE;` dans l'URL JDBC |
| `SQL0204N` sur `EXPLAIN_OPERATOR` | Tables d'EXPLAIN créées dans `SYSTOOLS` | Préfixer par `SYSTOOLS.` |
| `DROP SCHEMA` refusé | Db2 LUW exige `RESTRICT` et un schéma vide | Supprimer les tables d'abord (`sql/00_purge.sql`) |

## Talaxie et JDBC

| Message | Cause | Solution |
|---|---|---|
| « Apple n'a pas pu confirmer que Talaxie… » | Application non notariée | Vérifier la provenance, puis Réglages → Confidentialité et sécurité → *Ouvrir quand même* |
| `Pilote(s) introuvable(s) : db2jcc4.jar, db2jcc_license_cu.jar, db2jcc_license_cisuz.jar` | Talaxie ne peut pas télécharger les pilotes IBM ; Db2 12.1 ne livre plus la licence `cu`, et `cisuz` ne sert qu'à z/OS et IBM i | Récupérer `db2jcc4.jar` dans le conteneur et passer par une connexion *Generic JDBC* |
| `LinkageError lors du chargement de la classe principale ruxie.codegen.Crypt` | Le générateur de Talaxie exige Java 21 | Installer un JDK 21 (`brew install --cask temurin@21`) et le sélectionner dans Talaxie |
| `SQLCODE=-204, SQLERRMC=DB2INST1.REJET_CONTRAT` | Table cherchée dans le schéma de l'utilisateur | `currentSchema=CAISSE;` dans l'URL ou table qualifiée |
| `SQLCODE=-206, SQLERRMC=DATE_DEBUT` | Colonne absente de la table cible : le schéma de sortie hérite des colonnes d'entrée | Ne garder que `NO_CONTRAT` et `MOTIF` dans la sortie du `tMap` |
| `SQLCODE=-104, SQLERRMC=);INTO REJET_CONTRAT (` | `INSERT` généré sans aucune colonne : schéma du composant de sortie vide | *Sync columns* dans le `tJDBCOutput` ; vérifier *Use field options* |
| `SQLCODE=-407` | `NULL` inséré dans une colonne `NOT NULL` | Retirer `DATE_CONTROLE` du schéma de sortie |
