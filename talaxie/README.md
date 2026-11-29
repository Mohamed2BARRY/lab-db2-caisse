# Job ETL : rejet des contrats incohérents

Le job reproduit en ETL le contrôle D1 du script `02_exploration.sql` :
il lit les contrats, garde ceux dont la date de fin précède la date de
début, et les écrit dans `CAISSE.REJET_CONTRAT`.

```
JDBCInput ──row1──> tMap ──rejets──> JDBCOutput
```

## Outil

[Talaxie](https://talaxie.deilink.fr/), fork communautaire de Talend
Open Studio 8, utilisé parce que Talend Open Studio n'est plus distribué
depuis janvier 2024. Le générateur de Talaxie exige **Java 21** : avec
Java 17, l'enregistrement d'une connexion échoue sur une `LinkageError`.

Le job utilise les composants JDBC génériques (`JDBCInput`,
`JDBCOutput`) plutôt que `tDB2Input` et `tDB2Output` : l'assistant DB2 hérité de Talend 8 réclame des fichiers
de licence (`db2jcc_license_cu.jar`, `db2jcc_license_cisuz.jar`) que
Db2 12.1 ne fournit plus ou qui ne servent qu'à z/OS et IBM i.

## Pilote JDBC

Le pilote IBM n'est pas versionné. Il se récupère dans le conteneur :

```bash
mkdir -p ~/drivers_db2
docker cp db2:/opt/ibm/db2/V12.1/java/db2jcc4.jar ~/drivers_db2/
```

## Paramétrage

Les paramètres de connexion sont dans le groupe de contextes `db2`
(contexte `REC`), pour ne pas écrire le mot de passe en dur :

| Variable | Valeur par défaut |
|---|---|
| `db2_jdbcUrl` | `jdbc:db2://localhost:50000/TESTDB:currentSchema=CAISSE;` |
| `db2_jdbcClass` | `com.ibm.db2.jcc.DB2Driver` |
| `db2_userId` | `db2inst1` |
| `db2_password` | *(vide : demandé au lancement du job)* |

**JDBCInput**
* Driver JAR : `db2jcc4.jar` ; classe `com.ibm.db2.jcc.DB2Driver`
* Requête : `"SELECT NO_CONTRAT, DATE_DEBUT, DATE_FIN FROM CAISSE.CONTRAT"`

**tMap**, sortie `rejets`
* Filtre : `row1.DATE_FIN != null && row1.DATE_FIN.before(row1.DATE_DEBUT)`
* Colonnes : `NO_CONTRAT` ← `row1.NO_CONTRAT` ; `MOTIF` ← `"Date de fin anterieure au debut"`

**JDBCOutput**
* Table : `"REJET_CONTRAT"` (le schéma vient de `currentSchema`)
* Action : *Insert*
* Schéma : uniquement `NO_CONTRAT` et `MOTIF` ; `DATE_CONTROLE` prend
  sa valeur par défaut dans Db2

## Vérification

```sql
SELECT * FROM CAISSE.REJET_CONTRAT;
-- une ligne : 5005 | Date de fin anterieure au debut | <horodatage>
```

Dans Talaxie, l'exécution affiche 14 lignes lues sur `row1`, 1 ligne
écrite sur `rejet_contrat`, et se termine par `code de sortie = 0` :

![Exécution du job dans Talaxie](../docs/execution_job_talaxie.png)

## Importer le job

L'archive `LAB_DB2_rejet_contrat.zip` de ce dossier contient le job
`LAB_DB2_rejet_contrat` et son groupe de contextes `db2`, issus du
projet Talaxie `test_db2`. Elle a été produite avec Talaxie 9.1.0 et un
JDK 21 : utilisez une version de Talaxie au moins aussi récente.

1. Récupérez le pilote `db2jcc4.jar` (voir *Pilote JDBC* ci-dessus) et
   ouvrez un projet dans Talaxie (au premier lancement, créez un projet
   local vide).
2. Dans Talaxie : clic droit sur *Job Designs* → *Import items* →
   *Select archive file* → `talaxie/LAB_DB2_rejet_contrat.zip` →
   cochez tous les éléments → *Finish*.
3. Si Talaxie signale un module manquant, ouvrez la vue *Modules*
   (Window → Show View → Talend → Modules) et importez `db2jcc4.jar`.
4. Videz la table de rejets si le job a déjà tourné, puis lancez le job
   (onglet *Run*). Talaxie demande le mot de passe : saisissez celui de
   votre fichier `.env`. Le résultat attendu est décrit dans
   *Vérification*.

L'archive ne contient ni mot de passe ni pilote IBM.
