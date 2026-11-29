-- =====================================================================
-- LAB DB2 : modele d'une caisse de compensation
-- A executer depuis le CLP Db2 :  db2 -tvf 01_schema_et_donnees.sql
-- Le modele imite une caisse de compensation AVS suisse : employeurs
-- affilies, assures, contrats, salaires annonces, cotisations.
-- Toutes les donnees sont fictives (numeros AVS et IDE inventes).
-- Des defauts de qualite sont introduits expres, ils serviront au
-- profilage dans le fichier 02.
-- =====================================================================

CONNECT TO TESTDB;

CREATE SCHEMA CAISSE;
SET CURRENT SCHEMA = CAISSE;

-- ---------------------------------------------------------------------
-- 1. AFFILIE : les employeurs affilies a la caisse
-- ---------------------------------------------------------------------
CREATE TABLE CAISSE.AFFILIE (
  NO_AFFILIE      INTEGER       NOT NULL,
  RAISON_SOCIALE  VARCHAR(80)   NOT NULL,
  NO_IDE          CHAR(15),
  CANTON          CHAR(2),
  DATE_AFFIL      DATE          NOT NULL,
  DATE_RADIATION  DATE,
  CO_ETAT         CHAR(1)       NOT NULL,
  REF_INTERNE     VARCHAR(20),
  CONSTRAINT PK_AFFILIE PRIMARY KEY (NO_AFFILIE),
  CONSTRAINT CK_AFFILIE_ETAT CHECK (CO_ETAT IN ('A','S','R'))
);

-- ---------------------------------------------------------------------
-- 2. ASSURE : les personnes
-- ---------------------------------------------------------------------
CREATE TABLE CAISSE.ASSURE (
  NO_AVS          CHAR(16)      NOT NULL,
  NOM             VARCHAR(50)   NOT NULL,
  PRENOM          VARCHAR(50)   NOT NULL,
  DATE_NAISS      DATE,
  CO_SEXE         CHAR(1),
  CO_NATIONALITE  CHAR(2),
  CONSTRAINT PK_ASSURE PRIMARY KEY (NO_AVS)
);

-- ---------------------------------------------------------------------
-- 3. CONTRAT : rattachement d'un assure a un employeur
-- ---------------------------------------------------------------------
CREATE TABLE CAISSE.CONTRAT (
  NO_CONTRAT      INTEGER       NOT NULL,
  NO_AFFILIE      INTEGER       NOT NULL,
  NO_AVS          CHAR(16)      NOT NULL,
  DATE_DEBUT      DATE          NOT NULL,
  DATE_FIN        DATE,
  TAUX_ACTIVITE   SMALLINT,
  CO_TYPE         CHAR(3),
  CONSTRAINT PK_CONTRAT PRIMARY KEY (NO_CONTRAT),
  CONSTRAINT FK_CONTRAT_AFFILIE FOREIGN KEY (NO_AFFILIE)
      REFERENCES CAISSE.AFFILIE (NO_AFFILIE),
  CONSTRAINT FK_CONTRAT_ASSURE  FOREIGN KEY (NO_AVS)
      REFERENCES CAISSE.ASSURE (NO_AVS)
);

-- ---------------------------------------------------------------------
-- 4. SALAIRE_ANNONCE : ce que l'employeur declare chaque annee
-- ---------------------------------------------------------------------
CREATE TABLE CAISSE.SALAIRE_ANNONCE (
  NO_CONTRAT      INTEGER       NOT NULL,
  ANNEE           SMALLINT      NOT NULL,
  MT_SALAIRE      DECIMAL(12,2) NOT NULL,
  DATE_ANNONCE    DATE,
  CO_CANAL        CHAR(3),
  CONSTRAINT PK_SALAIRE PRIMARY KEY (NO_CONTRAT, ANNEE),
  CONSTRAINT FK_SALAIRE_CONTRAT FOREIGN KEY (NO_CONTRAT)
      REFERENCES CAISSE.CONTRAT (NO_CONTRAT)
);

-- ---------------------------------------------------------------------
-- 5. COTISATION
-- ---------------------------------------------------------------------
CREATE TABLE CAISSE.COTISATION (
  NO_COTISATION   INTEGER       NOT NULL,
  NO_AFFILIE      INTEGER       NOT NULL,
  ANNEE           SMALLINT      NOT NULL,
  CO_BRANCHE      CHAR(3)       NOT NULL,
  MT_COTISATION   DECIMAL(12,2) NOT NULL,
  CONSTRAINT PK_COTISATION PRIMARY KEY (NO_COTISATION),
  CONSTRAINT FK_COTIS_AFFILIE FOREIGN KEY (NO_AFFILIE)
      REFERENCES CAISSE.AFFILIE (NO_AFFILIE),
  CONSTRAINT CK_COTIS_BRANCHE CHECK (CO_BRANCHE IN ('AVS','AI','APG','AF'))
);

-- =====================================================================
-- DOCUMENTATION : volontairement partielle, comme dans la vraie vie
-- Seules quelques colonnes portent un COMMENT (colonne REMARKS du
-- catalogue SYSCAT).
-- NB : LABEL ON n'existe PAS sur Db2 LUW (Linux/Unix/Windows, donc ce
-- conteneur). Il existe sur Db2 for z/OS et Db2 for i (AS/400), ou il
-- alimente une colonne LABEL distincte de REMARKS. Sur LUW, seul
-- COMMENT ON est disponible.
-- =====================================================================
COMMENT ON TABLE  CAISSE.AFFILIE IS 'Employeurs affilies a la caisse de compensation';
COMMENT ON COLUMN CAISSE.AFFILIE.CO_ETAT IS 'Etat de l affiliation : A actif, S suspendu, R radie';
COMMENT ON COLUMN CAISSE.ASSURE.NO_AVS  IS 'Numero AVS a 13 chiffres, format 756.XXXX.XXXX.XX';
COMMENT ON COLUMN CAISSE.AFFILIE.NO_IDE        IS 'No IDE entreprise';
COMMENT ON COLUMN CAISSE.CONTRAT.TAUX_ACTIVITE IS 'Taux activite %';
COMMENT ON COLUMN CAISSE.SALAIRE_ANNONCE.CO_CANAL IS 'Canal annonce';
COMMENT ON COLUMN CAISSE.COTISATION.CO_BRANCHE    IS 'Branche assurance';

-- =====================================================================
-- DONNEES
-- =====================================================================
INSERT INTO CAISSE.AFFILIE VALUES
 (1001,'Menuiserie Dubois SA','CHE-101.234.567','GE','2015-01-01',NULL,'A','MIG-0001'),
 (1002,'Transports Rhone Sarl','CHE-102.345.678','GE','2016-04-01',NULL,'A',NULL),
 (1003,'Boulangerie du Lac SA','CHE-103.456.789','GE','2012-09-15','2024-12-31','R',NULL),
 (1004,'Cabinet Morel et Associes','CHE-104.567.890','VD','2018-07-01',NULL,'A',NULL),
 (1005,'Horlogerie Vallet SA',NULL,'GE','2010-02-01',NULL,'S',NULL),
 (1006,'Nettoyage Express Sarl','CHE-106.789.012','GE','2021-11-01',NULL,'A',NULL),
 (1007,'Garage Perrin SA','CHE-107.890.123','GE','2019-03-01',NULL,'A',NULL),
 (1008,'Fiduciaire Jaccard SA','CHE-108.901.234','GE','2014-06-01',NULL,'A',NULL);

INSERT INTO CAISSE.ASSURE VALUES
 ('756.1234.5678.90','Rossier','Claire','1982-03-14','F','CH'),
 ('756.2345.6789.01','Favre','Marc','1975-11-02','M','CH'),
 ('756.3456.7890.12','Dias','Paulo','1990-07-22','M','PT'),
 ('756.4567.8901.23','Mueller','Anna','1988-01-30','F','DE'),
 ('756.5678.9012.34','Benoit','Sophie',NULL,'F','FR'),
 ('756.6789.0123.45','Benoit','Sophie','1991-05-18','F','FR'),
 ('756.7890.1234.56','Kaufmann','Peter','1968-09-09','M','CH'),
 ('756.8901.2345.67','Silva','Maria','1986-12-01','F','PT'),
 ('756.9012.3456.78','Nguyen','Linh','1994-02-11',NULL,'VN'),
 ('756.0123.4567.89','Dubois','Jean','1960-04-25','M','CH'),
 ('756.1357.2468.02','Girard','Luc','1979-08-03','M','CH');

INSERT INTO CAISSE.CONTRAT VALUES
 (5001,1001,'756.1234.5678.90','2018-01-01',NULL,100,'CDI'),
 (5002,1001,'756.2345.6789.01','2019-03-01','2023-06-30',80,'CDI'),
 (5003,1001,'756.2345.6789.01','2023-01-01',NULL,100,'CDI'),
 (5004,1002,'756.3456.7890.12','2020-05-01',NULL,100,'CDI'),
 (5005,1002,'756.4567.8901.23','2021-09-01','2021-03-31',50,'CDD'),
 (5006,1003,'756.5678.9012.34','2017-02-01','2025-06-30',60,'CDI'),
 (5007,1004,'756.6789.0123.45','2022-04-01',NULL,60,'CDI'),
 (5008,1004,'756.7890.1234.56','2015-01-01',NULL,100,'CDI'),
 (5009,1006,'756.8901.2345.67','2022-01-15',NULL,40,'CDI'),
 (5010,1006,'756.9012.3456.78','2023-06-01',NULL,100,'CDD'),
 (5011,1007,'756.0123.4567.89','2019-03-01',NULL,100,'CDI'),
 (5012,1007,'756.1234.5678.90','2023-09-01',NULL,20,'AUX'),
 (5013,1008,'756.7890.1234.56','2024-01-01',NULL,100,'XXX'),
 (5014,1005,'756.3456.7890.12','2016-01-01','2019-12-31',100,'CDI');

INSERT INTO CAISSE.SALAIRE_ANNONCE VALUES
 (5001,2024,  98000.00,'2025-01-28','ELM'),
 (5001,2025, 101500.00,'2026-01-26','ELM'),
 (5002,2024,  61200.00,'2025-02-03','ELM'),
 (5003,2024,  88000.00,'2025-01-28','ELM'),
 (5003,2025,  91000.00,'2026-01-30','ELM'),
 (5004,2024,  72400.00,'2025-01-15','ELM'),
 (5004,2025,  74100.00,'2026-02-10','PAP'),
 (5005,2024,  18000.00,'2025-03-02','PAP'),
 (5006,2024,  43200.00,'2025-01-20','ELM'),
 (5007,2024,  55000.00,'2025-01-22','ELM'),
 (5007,2025,  56500.00,'2026-01-19','ELM'),
 (5008,2024, 132000.00,'2025-01-18','ELM'),
 (5008,2025,      0.00,'2026-01-21','ELM'),
 (5009,2024,  29000.00,'2025-02-14','WEB'),
 (5010,2024,  67000.00,'2025-01-31','ELM'),
 (5011,2024,  81000.00,'2025-01-25','ELM'),
 (5011,2025,8100000.00,'2026-01-24','ELM'),
 (5012,2025,  14500.00,'2026-02-02','WEB'),
 (5013,2024,  95000.00,'2025-01-29','ELM');

INSERT INTO CAISSE.COTISATION VALUES
 (9001,1001,2024,'AVS', 9800.00),
 (9002,1001,2024,'AI',  2400.00),
 (9003,1001,2024,'APG',  735.00),
 (9004,1001,2024,'AF',   3900.00),
 (9005,1002,2024,'AVS', 4800.00),
 (9006,1002,2024,'AI',  1180.00),
 (9007,1003,2024,'AVS', 2300.00),
 (9008,1004,2024,'AVS', 9900.00),
 (9009,1004,2024,'AF',   3700.00),
 (9010,1006,2024,'AVS', 5100.00),
 (9011,1007,2024,'AVS', 4300.00),
 (9012,1008,2024,'AVS', 5000.00);

COMMIT;

-- Statistiques, indispensables avant tout test de performance
CALL SYSPROC.ADMIN_CMD('RUNSTATS ON TABLE CAISSE.AFFILIE WITH DISTRIBUTION');
CALL SYSPROC.ADMIN_CMD('RUNSTATS ON TABLE CAISSE.ASSURE WITH DISTRIBUTION');
CALL SYSPROC.ADMIN_CMD('RUNSTATS ON TABLE CAISSE.CONTRAT WITH DISTRIBUTION');
CALL SYSPROC.ADMIN_CMD('RUNSTATS ON TABLE CAISSE.SALAIRE_ANNONCE WITH DISTRIBUTION');
CALL SYSPROC.ADMIN_CMD('RUNSTATS ON TABLE CAISSE.COTISATION WITH DISTRIBUTION');

TERMINATE;
