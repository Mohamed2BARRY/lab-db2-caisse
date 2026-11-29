-- =====================================================================
-- LAB DB2 : table de rejets alimentee par le job Talaxie / Talend
-- A executer apres 01 :  db2 -tvf 03_table_rejets.sql
-- =====================================================================

CONNECT TO TESTDB;

CREATE TABLE CAISSE.REJET_CONTRAT (
  NO_CONTRAT     INTEGER      NOT NULL,
  MOTIF          VARCHAR(100) NOT NULL,
  DATE_CONTROLE  TIMESTAMP    NOT NULL DEFAULT CURRENT TIMESTAMP
);

COMMENT ON TABLE CAISSE.REJET_CONTRAT IS 'Contrats rejetes par les controles qualite du job ETL';

-- Le job n'envoie que NO_CONTRAT et MOTIF : DATE_CONTROLE prend sa
-- valeur par defaut. Si le job envoyait DATE_CONTROLE a NULL, Db2
-- repondrait SQLCODE=-407 (colonne NOT NULL).

COMMIT;
TERMINATE;
