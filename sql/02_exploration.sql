-- =====================================================================
-- LAB DB2 : exploration, profilage et qualite
-- A executer :  db2 -tvf 02_exploration.sql
-- ou bloc par bloc, ce qui est preferable la premiere fois.
-- =====================================================================
CONNECT TO TESTDB;
SET CURRENT SCHEMA = CAISSE;

-- =====================================================================
-- A. LE CATALOGUE : ce que la base dit d'elle-meme
-- =====================================================================

-- A1. Inventaire des tables, avec cardinalite et commentaire
SELECT TABNAME, TYPE, CARD, REMARKS
FROM SYSCAT.TABLES
WHERE TABSCHEMA = 'CAISSE' AND TYPE = 'T'
ORDER BY TABNAME;

-- A2. Le dictionnaire des colonnes.
-- Observez la colonne REMARKS : la plupart sont vides.
-- C'est exactement la situation d'un socle ancien.
-- (Sur LUW, SYSCAT.COLUMNS n'a pas de colonne LABEL. Sur z/OS, l'equivalent
--  serait SYSIBM.SYSCOLUMNS avec REMARKS et LABEL ; sur IBM i,
--  QSYS2.SYSCOLUMNS avec LONG_COMMENT, COLUMN_TEXT et COLUMN_HEADING.)
SELECT TABNAME, COLNO, COLNAME, TYPENAME, LENGTH, SCALE, NULLS,
       REMARKS
FROM SYSCAT.COLUMNS
WHERE TABSCHEMA = 'CAISSE'
ORDER BY TABNAME, COLNO;

-- A3. Les seules colonnes reellement documentees, et le taux de documentation
SELECT TABNAME, COLNAME, REMARKS AS COMMENTAIRE
FROM SYSCAT.COLUMNS
WHERE TABSCHEMA = 'CAISSE'
  AND REMARKS IS NOT NULL
ORDER BY TABNAME, COLNO;

SELECT COUNT(*) AS NB_COLONNES,
       COUNT(REMARKS) AS NB_DOCUMENTEES,
       DECIMAL(100.0 * COUNT(REMARKS) / COUNT(*), 5, 1) AS PCT_DOC
FROM SYSCAT.COLUMNS
WHERE TABSCHEMA = 'CAISSE';

-- =====================================================================
-- B. LE SENS PORTE PAR LES CONTRAINTES
-- =====================================================================

-- B1. Les contraintes de controle : elles enumerent les listes de codes.
-- C'est la que vous apprenez que CO_ETAT vaut A, S ou R.
SELECT TABNAME, CONSTNAME, TEXT
FROM SYSCAT.CHECKS
WHERE TABSCHEMA = 'CAISSE'
ORDER BY TABNAME;

-- B2. Les cles etrangeres : la cardinalite reelle du modele
SELECT R.TABNAME, R.CONSTNAME, R.REFTABNAME, K.COLNAME, K.COLSEQ
FROM SYSCAT.REFERENCES R
JOIN SYSCAT.KEYCOLUSE K
  ON K.CONSTNAME = R.CONSTNAME AND K.TABNAME = R.TABNAME
WHERE R.TABSCHEMA = 'CAISSE'
ORDER BY R.TABNAME, R.CONSTNAME, K.COLSEQ;

-- B3. Remarquez ce que le catalogue ne dit PAS : CO_TYPE sur CONTRAT
-- et CO_CANAL sur SALAIRE_ANNONCE n'ont aucune contrainte.
-- Leur liste de valeurs ne s'obtient que par le profilage.

-- =====================================================================
-- C. LE PROFILAGE : la seule source qui ne ment pas
-- =====================================================================

-- C1. Taux de remplissage d'une table. REF_INTERNE est le champ
-- abandonne d'une ancienne migration.
SELECT COUNT(*) AS NB_LIGNES,
       COUNT(NO_IDE)      AS NB_IDE,
       COUNT(DATE_RADIATION) AS NB_RADIATION,
       COUNT(REF_INTERNE) AS NB_REF_INTERNE,
       DECIMAL(100.0 * COUNT(REF_INTERNE) / COUNT(*), 5, 1) AS PCT_REF_INTERNE
FROM CAISSE.AFFILIE;

-- C2. Distribution d'un code non contraint : voila la vraie liste
SELECT CO_TYPE, COUNT(*) AS NB
FROM CAISSE.CONTRAT
GROUP BY CO_TYPE
ORDER BY NB DESC
FETCH FIRST 20 ROWS ONLY;

-- C3. Le canal d'annonce. La part de ELM vous dit ou en est la
-- dematerialisation chez les affilies.
SELECT CO_CANAL, COUNT(*) AS NB,
       DECIMAL(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 5, 1) AS PCT
FROM CAISSE.SALAIRE_ANNONCE
GROUP BY CO_CANAL
ORDER BY NB DESC;

-- C4. Bornes et valeurs aberrantes sur un montant
SELECT MIN(MT_SALAIRE) AS MINI, MAX(MT_SALAIRE) AS MAXI,
       AVG(MT_SALAIRE) AS MOYENNE,
       COUNT(*) AS NB
FROM CAISSE.SALAIRE_ANNONCE;

-- C5. Longueurs et formats, pour deviner la nature d'une colonne
SELECT LENGTH(TRIM(NO_AVS)) AS LONGUEUR, COUNT(*) AS NB
FROM CAISSE.ASSURE
GROUP BY LENGTH(TRIM(NO_AVS));

-- =====================================================================
-- D. LES ANOMALIES DE QUALITE : le coeur du sujet
-- Chacune de ces requetes trouve un defaut reellement present.
-- =====================================================================

-- D1. Dates incoherentes : fin anterieure au debut
SELECT NO_CONTRAT, NO_AFFILIE, NO_AVS, DATE_DEBUT, DATE_FIN
FROM CAISSE.CONTRAT
WHERE DATE_FIN IS NOT NULL AND DATE_FIN < DATE_DEBUT;

-- D2. Chevauchement de contrats pour une meme personne chez un
-- meme employeur. C'est l'anomalie classique du SIRH.
SELECT A.NO_CONTRAT AS CONTRAT_A, B.NO_CONTRAT AS CONTRAT_B,
       A.NO_AVS, A.NO_AFFILIE,
       A.DATE_DEBUT AS DEBUT_A, A.DATE_FIN AS FIN_A,
       B.DATE_DEBUT AS DEBUT_B, B.DATE_FIN AS FIN_B
FROM CAISSE.CONTRAT A
JOIN CAISSE.CONTRAT B
  ON A.NO_AVS = B.NO_AVS
 AND A.NO_AFFILIE = B.NO_AFFILIE
 AND A.NO_CONTRAT < B.NO_CONTRAT
WHERE A.DATE_DEBUT <= COALESCE(B.DATE_FIN, DATE('9999-12-31'))
  AND B.DATE_DEBUT <= COALESCE(A.DATE_FIN, DATE('9999-12-31'));

-- D3. Champs obligatoires manquants au sens metier
SELECT NO_AVS, NOM, PRENOM, DATE_NAISS, CO_SEXE
FROM CAISSE.ASSURE
WHERE DATE_NAISS IS NULL OR CO_SEXE IS NULL;

-- D4. Doublons probables d'identite : meme nom, meme prenom,
-- deux numeros AVS differents.
SELECT NOM, PRENOM, COUNT(*) AS NB,
       LISTAGG(NO_AVS, ' | ') WITHIN GROUP (ORDER BY NO_AVS) AS NUMEROS
FROM CAISSE.ASSURE
GROUP BY NOM, PRENOM
HAVING COUNT(*) > 1;

-- D5. Montants hors plage plausible
SELECT NO_CONTRAT, ANNEE, MT_SALAIRE, CO_CANAL
FROM CAISSE.SALAIRE_ANNONCE
WHERE MT_SALAIRE <= 0 OR MT_SALAIRE > 1000000;

-- D6. Coherence entre tables : un contrat actif chez un employeur radie
SELECT C.NO_CONTRAT, C.NO_AVS, A.NO_AFFILIE, A.RAISON_SOCIALE,
       A.CO_ETAT, A.DATE_RADIATION, C.DATE_FIN
FROM CAISSE.CONTRAT C
JOIN CAISSE.AFFILIE A ON A.NO_AFFILIE = C.NO_AFFILIE
WHERE A.CO_ETAT = 'R'
  AND (C.DATE_FIN IS NULL OR C.DATE_FIN > A.DATE_RADIATION);

-- D7. Contrats sans aucun salaire annonce : des trous de declaration
-- Attention : cette version naive remonte le 5014, clos en 2019,
-- alors que les annonces chargees ne couvrent que 2024-2025.
-- C'est un faux positif : une regle de qualite doit etre bornee
-- dans le temps.
SELECT C.NO_CONTRAT, C.NO_AFFILIE, C.NO_AVS, C.DATE_DEBUT, C.DATE_FIN
FROM CAISSE.CONTRAT C
WHERE NOT EXISTS (
  SELECT 1 FROM CAISSE.SALAIRE_ANNONCE S
  WHERE S.NO_CONTRAT = C.NO_CONTRAT
);

-- D7bis. Version bornee : contrats actifs en 2024 sans annonce 2024
SELECT C.NO_CONTRAT, C.NO_AFFILIE, C.NO_AVS, C.DATE_DEBUT, C.DATE_FIN
FROM CAISSE.CONTRAT C
WHERE C.DATE_DEBUT <= DATE('2024-12-31')
  AND COALESCE(C.DATE_FIN, DATE('9999-12-31')) >= DATE('2024-01-01')
  AND NOT EXISTS (
    SELECT 1 FROM CAISSE.SALAIRE_ANNONCE S
    WHERE S.NO_CONTRAT = C.NO_CONTRAT AND S.ANNEE = 2024
  );

-- D8. Ecart entre deux ensembles, avec EXCEPT
SELECT NO_AVS FROM CAISSE.ASSURE
EXCEPT
SELECT NO_AVS FROM CAISSE.CONTRAT;

-- D9. Bonus : salaire annonce pour une annee hors de la periode du contrat
SELECT S.NO_CONTRAT, S.ANNEE, S.MT_SALAIRE, C.DATE_DEBUT, C.DATE_FIN
FROM CAISSE.SALAIRE_ANNONCE S
JOIN CAISSE.CONTRAT C ON C.NO_CONTRAT = S.NO_CONTRAT
WHERE S.ANNEE < YEAR(C.DATE_DEBUT)
   OR S.ANNEE > YEAR(COALESCE(C.DATE_FIN, DATE('9999-12-31')));

-- =====================================================================
-- E. SPECIFICITES DB2 A AVOIR PRATIQUEES AU MOINS UNE FOIS
-- =====================================================================

-- E1. SYSIBM.SYSDUMMY1, l'equivalent du DUAL d'Oracle
SELECT CURRENT DATE, CURRENT TIMESTAMP, CURRENT SCHEMA
FROM SYSIBM.SYSDUMMY1;

-- E2. FETCH FIRST plutot que LIMIT
SELECT NO_CONTRAT, ANNEE, MT_SALAIRE
FROM CAISSE.SALAIRE_ANNONCE
ORDER BY MT_SALAIRE DESC
FETCH FIRST 5 ROWS ONLY;

-- E3. Fonctions de fenetrage : le dernier salaire annonce par contrat
SELECT NO_CONTRAT, ANNEE, MT_SALAIRE
FROM (
  SELECT NO_CONTRAT, ANNEE, MT_SALAIRE,
         ROW_NUMBER() OVER (PARTITION BY NO_CONTRAT ORDER BY ANNEE DESC) AS RN
  FROM CAISSE.SALAIRE_ANNONCE
) T
WHERE RN = 1
ORDER BY NO_CONTRAT;

-- E4. Le piege des valeurs nulles dans une comparaison.
-- La premiere requete ne ramene PAS les contrats sans date de fin.
SELECT COUNT(*) AS AVEC_PIEGE   FROM CAISSE.CONTRAT WHERE DATE_FIN > DATE('2024-01-01');
SELECT COUNT(*) AS SANS_PIEGE   FROM CAISSE.CONTRAT WHERE COALESCE(DATE_FIN, DATE('9999-12-31')) > DATE('2024-01-01');

-- E5. Concatenation et conversion, la syntaxe differe d'Oracle
SELECT NOM CONCAT ', ' CONCAT PRENOM AS IDENTITE,
       VARCHAR_FORMAT(TIMESTAMP(DATE_NAISS), 'DD.MM.YYYY') AS NE_LE
FROM CAISSE.ASSURE
FETCH FIRST 5 ROWS ONLY;

-- =====================================================================
-- F. PERFORMANCE ET PLAN D'EXECUTION
-- =====================================================================

-- F1. Creer les tables d'EXPLAIN, une seule fois.
-- Avec un schema NULL, elles sont creees dans le schema SYSTOOLS.
-- Si vous relancez le fichier, cet appel (et le CREATE INDEX de F4)
-- echouera parce que les objets existent deja : c'est normal.
CALL SYSPROC.SYSINSTALLOBJECTS('EXPLAIN', 'C', NULL, NULL);

-- F2. Demander un plan
EXPLAIN PLAN FOR
SELECT A.RAISON_SOCIALE, SUM(S.MT_SALAIRE) AS MASSE
FROM CAISSE.AFFILIE A
JOIN CAISSE.CONTRAT C ON C.NO_AFFILIE = A.NO_AFFILIE
JOIN CAISSE.SALAIRE_ANNONCE S ON S.NO_CONTRAT = C.NO_CONTRAT
WHERE S.ANNEE = 2024
GROUP BY A.RAISON_SOCIALE;

-- F3. Lire les operateurs choisis par l'optimiseur, pour le dernier plan.
-- Les tables sont dans SYSTOOLS : sans prefixe, Db2 les chercherait
-- dans CAISSE (le schema courant) et renverrait SQL0204N.
-- Plus lisible hors de ce script, en shell :
--   db2exfmt -d TESTDB -1 -o /database/plan.txt
SELECT OPERATOR_ID, OPERATOR_TYPE, TOTAL_COST, IO_COST
FROM SYSTOOLS.EXPLAIN_OPERATOR
WHERE EXPLAIN_TIME = (SELECT MAX(EXPLAIN_TIME) FROM SYSTOOLS.EXPLAIN_OPERATOR)
ORDER BY OPERATOR_ID;

-- F4. Creer un index, mettre a jour les statistiques et refaire le plan
CREATE INDEX CAISSE.IX_SAL_ANNEE ON CAISSE.SALAIRE_ANNONCE (ANNEE);
CALL SYSPROC.ADMIN_CMD('RUNSTATS ON TABLE CAISSE.SALAIRE_ANNONCE WITH DISTRIBUTION AND DETAILED INDEXES ALL');

EXPLAIN PLAN FOR
SELECT A.RAISON_SOCIALE, SUM(S.MT_SALAIRE) AS MASSE
FROM CAISSE.AFFILIE A
JOIN CAISSE.CONTRAT C ON C.NO_AFFILIE = A.NO_AFFILIE
JOIN CAISSE.SALAIRE_ANNONCE S ON S.NO_CONTRAT = C.NO_CONTRAT
WHERE S.ANNEE = 2024
GROUP BY A.RAISON_SOCIALE;

-- Sur 20 lignes, l'optimiseur gardera tres probablement un TBSCAN
-- (lecture complete) : lire 1 page coute moins cher que passer par un
-- index. C'est la lecon : un index n'est utile que si la volumetrie et
-- les statistiques le justifient.
SELECT OPERATOR_ID, OPERATOR_TYPE, TOTAL_COST, IO_COST
FROM SYSTOOLS.EXPLAIN_OPERATOR
WHERE EXPLAIN_TIME = (SELECT MAX(EXPLAIN_TIME) FROM SYSTOOLS.EXPLAIN_OPERATOR)
ORDER BY OPERATOR_ID;

-- F5. Reorganiser une table
CALL SYSPROC.ADMIN_CMD('REORG TABLE CAISSE.SALAIRE_ANNONCE');

TERMINATE;
