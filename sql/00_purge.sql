-- =====================================================================
-- LAB DB2 : purge du schema CAISSE et des tables d'EXPLAIN
-- A executer :  db2 -tvf 00_purge.sql
-- Supprime tout ce que creent les scripts 01, 02 et 03, pour pouvoir
-- les rejouer sur une base propre. La base TESTDB elle-meme est conservee.
--
-- Sur une base deja vide, les DROP renvoient SQL0204N (objet introuvable) :
-- c'est attendu et sans consequence.
-- =====================================================================

CONNECT TO TESTDB;

-- Ordre impose par les cles etrangeres : d'abord les tables qui
-- referencent les autres. Les index sont supprimes avec leur table.
DROP TABLE CAISSE.REJET_CONTRAT;
DROP TABLE CAISSE.COTISATION;
DROP TABLE CAISSE.SALAIRE_ANNONCE;
DROP TABLE CAISSE.CONTRAT;
DROP TABLE CAISSE.ASSURE;
DROP TABLE CAISSE.AFFILIE;

-- RESTRICT est obligatoire sur Db2 LUW : le schema doit etre vide.
DROP SCHEMA CAISSE RESTRICT;

-- Tables d'EXPLAIN creees par la section F du script 02 (schema SYSTOOLS)
CALL SYSPROC.SYSINSTALLOBJECTS('EXPLAIN', 'D', NULL, NULL);

COMMIT;
TERMINATE;
