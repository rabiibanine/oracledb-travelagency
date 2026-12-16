-- =============================================================================
-- 03_donnees_agence.sql : génère les données de l'agence par script.
--
--   DESTINATIONS    20 lignes (liste fixe)
--   CLIENTS      1 000 lignes
--   VOYAGES        200 lignes (départs entre -6 mois et +6 mois)
--   RESERVATIONS 2 000 lignes
--   Total       3 220 lignes  (le sujet en demande au moins 1 000)
--
-- DBMS_RANDOM.SEED(2026) : la même "graine" donne toujours les mêmes nombres
-- aléatoires, donc les mêmes données à chaque exécution.
-- Les dates sont calculées à partir d'aujourd'hui (SYSDATE) : il y a toujours
-- des voyages passés et des voyages à venir.
--
-- Prérequis : 02_schema_agence.sql (tables vides, pas encore de triggers).
-- Lancer    : sqlplus / as sysdba @/scripts/03_donnees_agence.sql
-- =============================================================================
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET SERVEROUTPUT ON
ALTER SESSION SET CONTAINER = agence_pdb;
-- Après un changement de conteneur, SERVEROUTPUT doit être réactivé
SET SERVEROUTPUT ON
ALTER SESSION SET CURRENT_SCHEMA = agence_app;

-- 1. Destinations : une liste écrite à la main
INSERT INTO destinations (pays, ville, continent) VALUES ('Maroc',       'Marrakech',  'Afrique');
INSERT INTO destinations (pays, ville, continent) VALUES ('Maroc',       'Chefchaouen','Afrique');
INSERT INTO destinations (pays, ville, continent) VALUES ('Égypte',      'Le Caire',   'Afrique');
INSERT INTO destinations (pays, ville, continent) VALUES ('Sénégal',     'Dakar',      'Afrique');
INSERT INTO destinations (pays, ville, continent) VALUES ('Tanzanie',    'Zanzibar',   'Afrique');
INSERT INTO destinations (pays, ville, continent) VALUES ('France',      'Paris',      'Europe');
INSERT INTO destinations (pays, ville, continent) VALUES ('Espagne',     'Barcelone',  'Europe');
INSERT INTO destinations (pays, ville, continent) VALUES ('Italie',      'Rome',       'Europe');
INSERT INTO destinations (pays, ville, continent) VALUES ('Portugal',    'Lisbonne',   'Europe');
INSERT INTO destinations (pays, ville, continent) VALUES ('Turquie',     'Istanbul',   'Europe');
INSERT INTO destinations (pays, ville, continent) VALUES ('Grèce',       'Santorin',   'Europe');
INSERT INTO destinations (pays, ville, continent) VALUES ('Japon',       'Tokyo',      'Asie');
INSERT INTO destinations (pays, ville, continent) VALUES ('Thaïlande',   'Bangkok',    'Asie');
INSERT INTO destinations (pays, ville, continent) VALUES ('Indonésie',   'Bali',       'Asie');
INSERT INTO destinations (pays, ville, continent) VALUES ('Émirats',     'Dubaï',      'Asie');
INSERT INTO destinations (pays, ville, continent) VALUES ('États-Unis',  'New York',   'Amérique');
INSERT INTO destinations (pays, ville, continent) VALUES ('Canada',      'Montréal',   'Amérique');
INSERT INTO destinations (pays, ville, continent) VALUES ('Mexique',     'Cancún',     'Amérique');
INSERT INTO destinations (pays, ville, continent) VALUES ('Brésil',      'Rio',        'Amérique');
INSERT INTO destinations (pays, ville, continent) VALUES ('Australie',   'Sydney',     'Océanie');

-- 2 à 4 : clients, voyages et réservations, générés par un bloc PL/SQL
DECLARE
  TYPE t_liste IS TABLE OF VARCHAR2(30);
  -- Listes de valeurs dans lesquelles on pioche au hasard
  prenoms t_liste := t_liste('Yassine','Salma','Omar','Imane','Mehdi','Sara','Youssef',
                             'Khadija','Amine','Fatima','Hamza','Nora','Lucas','Emma','Hugo','Inès');
  noms    t_liste := t_liste('Alaoui','Bennani','Berrada','Tazi','Idrissi','El Amrani','Chraibi',
                             'Fassi','Lahlou','Kettani','Martin','Bernard','Dubois','Moreau','Garcia');
  villes  t_liste := t_liste('Casablanca','Rabat','Marrakech','Fès','Tanger','Agadir','Meknès','Oujda');

  v_nom      VARCHAR2(30);
  v_prenom   VARCHAR2(30);
  v_ville    VARCHAR2(30);
  v_depart   DATE;
  v_retour   DATE;
  v_capacite NUMBER;
  v_prix_pp  NUMBER;
  v_inscrit  DATE;
  v_client   NUMBER;
  v_date_res DATE;
  v_voyage   NUMBER;
  v_places   NUMBER;
  v_prix     NUMBER;
  v_statut   VARCHAR2(10);

  -- Entier aléatoire entre a et b (inclus)
  -- (Une fonction déclarée DANS le bloc ne peut pas être appelée dans un ordre SQL :
  --  on calcule donc chaque valeur dans une variable, puis on fait l'INSERT.)
  FUNCTION hasard(a NUMBER, b NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN TRUNC(DBMS_RANDOM.VALUE(a, b + 1));
  END;
BEGIN
  DBMS_RANDOM.SEED(2026);

  -- 2. CLIENTS : 1 000 clients ; l'e-mail contient le numéro i, il est donc unique
  FOR i IN 1 .. 1000 LOOP
    v_nom    := noms(hasard(1, noms.COUNT));          -- un nom pris au hasard dans la liste
    v_prenom := prenoms(hasard(1, prenoms.COUNT));
    v_ville  := villes(hasard(1, villes.COUNT));
    v_inscrit := TRUNC(SYSDATE) - hasard(30, 1500);   -- inscrit il y a 1 mois à 4 ans
    INSERT INTO clients (nom, prenom, email, ville, date_inscription)
    VALUES (v_nom, v_prenom, 'client' || i || '@exemple.ma', v_ville, v_inscrit);
  END LOOP;

  -- 3. VOYAGES : 200 offres, 10 par destination
  FOR i IN 1 .. 200 LOOP
    v_depart   := TRUNC(SYSDATE) + hasard(-180, 180);  -- parti il y a 6 mois ... part dans 6 mois
    v_retour   := v_depart + hasard(3, 15);            -- séjour de 3 à 15 jours
    v_prix_pp  := hasard(30, 500) * 10;                -- 300 à 5 000 par personne
    v_capacite := hasard(4, 6) * 10;                   -- 40, 50 ou 60 places
    -- destination 1 à 20 à tour de rôle ; places_restantes recalculé à l'étape 5
    INSERT INTO voyages (id_destination, date_depart, date_retour, prix, capacite, places_restantes)
    VALUES (MOD(i - 1, 20) + 1, v_depart, v_retour, v_prix_pp, v_capacite, v_capacite);
  END LOOP;

  -- 4. RESERVATIONS : 2 000, exactement 10 par voyage (i = 1..2000, voyage = MOD(i, 200) + 1).
  --    1 à 4 places chacune => au plus 40 places par voyage <= capacité minimale (40) :
  --    aucun voyage ne peut être surréservé.
  FOR i IN 1 .. 2000 LOOP
    v_voyage := MOD(i, 200) + 1;
    v_places := hasard(1, 4);
    SELECT prix, date_depart INTO v_prix, v_depart FROM voyages WHERE id_voyage = v_voyage;

    v_statut := CASE
                  WHEN DBMS_RANDOM.VALUE < 0.10       THEN 'ANNULEE'     -- 10 % d'annulations
                  WHEN v_depart < TRUNC(SYSDATE)      THEN 'CONFIRMEE'   -- voyage passé : confirmé
                  WHEN DBMS_RANDOM.VALUE < 0.70       THEN 'CONFIRMEE'
                  ELSE 'EN_ATTENTE'
                END;

    v_client   := hasard(1, 1000);
    v_date_res := LEAST(v_depart - hasard(5, 90), TRUNC(SYSDATE));  -- avant le départ, jamais dans le futur
    INSERT INTO reservations (id_client, id_voyage, date_reservation, nb_places, montant, statut)
    VALUES (v_client, v_voyage, v_date_res, v_places, v_places * v_prix, v_statut);
  END LOOP;

  COMMIT;
END;
/

-- 5. Places restantes = capacité - places réservées (les annulations ne comptent pas)
UPDATE voyages v
SET    places_restantes = capacite - (SELECT NVL(SUM(r.nb_places), 0)
                                      FROM   reservations r
                                      WHERE  r.id_voyage = v.id_voyage AND r.statut <> 'ANNULEE');
COMMIT;

-- Vérification
SET PAGESIZE 50 FEEDBACK OFF
COLUMN table_name FORMAT A15
PROMPT === Nombre de lignes par table ===
SELECT 'DESTINATIONS' AS table_name, COUNT(*) AS lignes FROM destinations UNION ALL
SELECT 'CLIENTS',      COUNT(*) FROM clients  UNION ALL
SELECT 'VOYAGES',      COUNT(*) FROM voyages  UNION ALL
SELECT 'RESERVATIONS', COUNT(*) FROM reservations;

PROMPT === Réservations par statut ===
SELECT statut, COUNT(*) AS nb, SUM(montant) AS montant FROM reservations GROUP BY statut ORDER BY statut;

EXIT
