-- =============================================================================
-- 02_generer_donnees.sql : génère les données de AGENCE_APP par script PL/SQL.
--
--   DESTINATIONS    50 lignes (liste fixe)
--   CLIENTS      1 000 lignes
--   VOYAGES        300 lignes
--   RESERVATIONS 3 000 lignes (cohérentes avec les places disponibles)
--   PAIEMENTS   ~2 500 lignes (réservations confirmées payées, une partie
--                              des réservations en attente avec un acompte)
--
-- Reproductible : DBMS_RANDOM.SEED(2026) donne toujours les mêmes données.
-- Prérequis : 01_creer_tables.sql exécuté.
-- Usage     : sqlplus / as sysdba @02_generer_donnees.sql
-- Résultat  : ~6 850 lignes au total ; les compteurs sont affichés à la fin.
-- Ré-exécutable : vide les tables avant de les remplir.
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT SQL.SQLCODE

ALTER SESSION SET CONTAINER = AGENCE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = AGENCE_APP;

-- Les triggers métier (phase 3) interdisent par exemple de réserver un voyage
-- passé. L'historique généré en contient : on les désactive pendant le
-- chargement puis on les réactive. Sans effet tant qu'il n'y a pas de trigger.
BEGIN
  FOR t IN (SELECT table_name FROM dba_tables WHERE owner = 'AGENCE_APP') LOOP
    EXECUTE IMMEDIATE 'ALTER TABLE agence_app.' || t.table_name || ' DISABLE ALL TRIGGERS';
  END LOOP;
END;
/

DECLARE
  TYPE t_liste IS TABLE OF VARCHAR2(60);

  -- Données de référence
  c_prenoms t_liste := t_liste('Yassine','Salma','Omar','Imane','Mehdi','Sara','Youssef','Khadija',
    'Amine','Fatima','Hamza','Nora','Adam','Meryem','Ilyas','Aya','Karim','Hiba','Anas','Leila',
    'Lucas','Emma','Hugo','Chloé','Louis','Inès','Nathan','Camille','Rayan','Lina');
  c_noms    t_liste := t_liste('Alaoui','Bennani','Berrada','Tazi','Idrissi','El Amrani','Chraibi',
    'Fassi','Lahlou','Sqalli','Benjelloun','Kettani','Ouazzani','Naciri','Ziani','Haddad',
    'Martin','Bernard','Dubois','Moreau','Laurent','Simon','Michel','Lefebvre','Garcia','Roux');
  c_villes  t_liste := t_liste('Casablanca','Rabat','Marrakech','Fès','Tanger','Agadir','Meknès',
    'Oujda','Kénitra','Tétouan','El Jadida','Safi','Paris','Lyon','Bruxelles');
  c_dest    t_liste := t_liste(
    'Maroc|Marrakech|Afrique','Maroc|Chefchaouen|Afrique','Maroc|Merzouga|Afrique','Égypte|Le Caire|Afrique',
    'Égypte|Louxor|Afrique','Tunisie|Djerba|Afrique','Sénégal|Dakar|Afrique','Kenya|Nairobi|Afrique',
    'Afrique du Sud|Le Cap|Afrique','Tanzanie|Zanzibar|Afrique','Maurice|Port-Louis|Afrique',
    'France|Paris|Europe','France|Nice|Europe','Espagne|Barcelone|Europe','Espagne|Séville|Europe',
    'Italie|Rome|Europe','Italie|Venise|Europe','Portugal|Lisbonne|Europe','Grèce|Santorin|Europe',
    'Turquie|Istanbul|Europe','Royaume-Uni|Londres|Europe','Pays-Bas|Amsterdam|Europe',
    'Allemagne|Berlin|Europe','Suisse|Genève|Europe','Islande|Reykjavik|Europe','Croatie|Dubrovnik|Europe',
    'Japon|Tokyo|Asie','Japon|Kyoto|Asie','Thaïlande|Bangkok|Asie','Thaïlande|Phuket|Asie',
    'Indonésie|Bali|Asie','Émirats arabes unis|Dubaï|Asie','Arabie saoudite|La Mecque|Asie',
    'Maldives|Malé|Asie','Inde|Jaipur|Asie','Vietnam|Hanoï|Asie','Chine|Pékin|Asie',
    'Corée du Sud|Séoul|Asie','Jordanie|Pétra|Asie','États-Unis|New York|Amérique',
    'États-Unis|Miami|Amérique','Canada|Montréal|Amérique','Mexique|Cancún|Amérique',
    'Brésil|Rio de Janeiro|Amérique','Pérou|Cuzco|Amérique','Argentine|Buenos Aires|Amérique',
    'Cuba|La Havane|Amérique','Australie|Sydney|Océanie','Nouvelle-Zélande|Auckland|Océanie',
    'Polynésie française|Bora-Bora|Océanie');
  c_formules t_liste := t_liste('Découverte','Séjour détente','Circuit culturel','Escapade',
    'Aventure','Week-end prolongé','Grand tour');
  c_modes    t_liste := t_liste('CARTE','CARTE','CARTE','VIREMENT','VIREMENT','ESPECES','CHEQUE');

  -- Tableaux en mémoire pour suivre les places restantes sans relire la table
  TYPE t_num IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
  TYPE t_dat IS TABLE OF DATE   INDEX BY PLS_INTEGER;
  v_places  t_num;   -- places restantes par voyage
  v_prix    t_num;   -- prix unitaire par voyage
  v_depart  t_dat;   -- date de départ par voyage
  v_ids_voy t_num;   -- id_voyage par indice 1..N

  v_nb_voy   PLS_INTEGER;
  v_nb_cli   PLS_INTEGER;
  v_i        PLS_INTEGER;
  v_voy      PLS_INTEGER;
  v_nb       PLS_INTEGER;
  v_statut   VARCHAR2(12);
  v_date_res DATE;
  v_montant  NUMBER;
  v_id_res   NUMBER;
  v_dest     VARCHAR2(200);
  v_depart_d DATE;
  v_essais   PLS_INTEGER;
  v_nb_resa  PLS_INTEGER := 0;
  v_nb_paie  PLS_INTEGER := 0;
  -- Variables intermédiaires : une fonction PL/SQL locale (hasard, ascii_email)
  -- ne peut pas être appelée dans un ordre SQL, on calcule donc avant l'INSERT.
  v_email    VARCHAR2(120);
  v_ville    VARCHAR2(60);
  v_libelle  VARCHAR2(120);
  v_id_dest  PLS_INTEGER;
  v_nb_dest  PLS_INTEGER;
  v_mode1    VARCHAR2(10);
  v_mode2    VARCHAR2(10);

  -- Élément aléatoire d'une liste
  FUNCTION hasard(p t_liste) RETURN VARCHAR2 IS
  BEGIN
    RETURN p(TRUNC(DBMS_RANDOM.VALUE(1, p.COUNT + 1)));
  END;

  -- Retire les accents et espaces pour construire une adresse e-mail valide
  FUNCTION ascii_email(p VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN LOWER(REPLACE(TRANSLATE(p, 'éèêëàâäîïôöùûüçÉ', 'eeeeaaaiioouuucE'), ' ', ''));
  END;
BEGIN
  DBMS_RANDOM.SEED(2026);   -- graine fixe : données identiques à chaque exécution

  -- 0. On vide les tables (enfants d'abord). TRUNCATE impossible à cause des FK.
  DELETE FROM paiements;
  DELETE FROM reservations_audit;
  DELETE FROM reservations;
  DELETE FROM voyages;
  DELETE FROM clients;
  DELETE FROM destinations;
  -- Les colonnes IDENTITY repartent à 1
  EXECUTE IMMEDIATE 'ALTER TABLE agence_app.destinations MODIFY id_destination GENERATED ALWAYS AS IDENTITY (START WITH 1)';
  EXECUTE IMMEDIATE 'ALTER TABLE agence_app.clients      MODIFY id_client      GENERATED ALWAYS AS IDENTITY (START WITH 1)';
  EXECUTE IMMEDIATE 'ALTER TABLE agence_app.voyages      MODIFY id_voyage      GENERATED ALWAYS AS IDENTITY (START WITH 1)';
  EXECUTE IMMEDIATE 'ALTER TABLE agence_app.reservations MODIFY id_reservation GENERATED ALWAYS AS IDENTITY (START WITH 1)';
  EXECUTE IMMEDIATE 'ALTER TABLE agence_app.paiements    MODIFY id_paiement    GENERATED ALWAYS AS IDENTITY (START WITH 1)';

  -- 1. DESTINATIONS : format "pays|ville|continent"
  FOR i IN 1 .. c_dest.COUNT LOOP
    INSERT INTO destinations (pays, ville, continent)
    VALUES (REGEXP_SUBSTR(c_dest(i), '[^|]+', 1, 1),
            REGEXP_SUBSTR(c_dest(i), '[^|]+', 1, 2),
            REGEXP_SUBSTR(c_dest(i), '[^|]+', 1, 3));
  END LOOP;

  -- 2. CLIENTS : 1 000 clients, e-mail unique grâce au numéro de ligne
  FOR i IN 1 .. 1000 LOOP
    DECLARE
      v_prenom VARCHAR2(50) := hasard(c_prenoms);
      v_nom    VARCHAR2(50) := hasard(c_noms);
    BEGIN
      v_email := ascii_email(v_prenom) || '.' || ascii_email(v_nom) || i || '@exemple.ma';
      v_ville := hasard(c_villes);
      INSERT INTO clients (nom, prenom, email, telephone, ville, date_naissance, date_inscription)
      VALUES (v_nom, v_prenom,
              v_email,
              '06' || LPAD(TRUNC(DBMS_RANDOM.VALUE(0, 100000000)), 8, '0'),
              v_ville,
              DATE '1950-01-01' + TRUNC(DBMS_RANDOM.VALUE(0, 365 * 55)),     -- nés entre 1950 et 2005
              TRUNC(SYSDATE) - TRUNC(DBMS_RANDOM.VALUE(400, 365 * 5)));       -- inscrits il y a 1 à 5 ans
    END;
  END LOOP;
  SELECT COUNT(*) INTO v_nb_cli FROM clients;

  -- 3. VOYAGES : 300 offres, départs de -12 mois à +12 mois autour d'aujourd'hui
  v_nb_dest := c_dest.COUNT;
  FOR i IN 1 .. 300 LOOP
    v_id_dest := MOD(i - 1, v_nb_dest) + 1;          -- chaque destination a 6 voyages
    SELECT pays || ' - ' || ville INTO v_dest FROM destinations
    WHERE id_destination = v_id_dest;
    v_libelle := hasard(c_formules) || ' ' || v_dest;
    v_depart_d := TRUNC(SYSDATE) + TRUNC(DBMS_RANDOM.VALUE(-365, 366));
    INSERT INTO voyages (id_destination, libelle, date_depart, date_retour,
                         prix_unitaire, capacite, places_restantes)
    VALUES (v_id_dest,
            v_libelle,
            v_depart_d,
            v_depart_d + TRUNC(DBMS_RANDOM.VALUE(3, 22)),                   -- 3 à 21 jours
            ROUND(DBMS_RANDOM.VALUE(300, 5000), -1),                        -- prix par personne
            TRUNC(DBMS_RANDOM.VALUE(2, 7)) * 10,                            -- 20 à 60 places
            0)                                                              -- recalculé à l'étape 5
    RETURNING id_voyage, capacite, prix_unitaire, date_depart
         INTO v_ids_voy(i), v_places(i), v_prix(i), v_depart(i);
  END LOOP;
  v_nb_voy := 300;

  -- 4. RESERVATIONS : 3 000 réservations sans jamais dépasser la capacité
  WHILE v_nb_resa < 3000 LOOP
    -- Choix d'un voyage qui a encore assez de places (quelques essais au plus)
    v_nb := TRUNC(DBMS_RANDOM.VALUE(1, 5));                                 -- 1 à 4 places
    v_essais := 0;
    LOOP
      v_voy := TRUNC(DBMS_RANDOM.VALUE(1, v_nb_voy + 1));
      v_essais := v_essais + 1;
      EXIT WHEN v_places(v_voy) >= v_nb OR v_essais > 50;
    END LOOP;
    IF v_places(v_voy) < v_nb THEN
      v_nb := 1;                                     -- dernier recours : 1 place
      CONTINUE WHEN v_places(v_voy) < 1;
    END IF;

    -- Réservation faite 5 à 180 jours avant le départ, jamais dans le futur
    v_date_res := LEAST(v_depart(v_voy) - TRUNC(DBMS_RANDOM.VALUE(5, 181)), TRUNC(SYSDATE));

    -- Statut : un voyage passé ne peut plus être "en attente"
    v_statut := CASE
                  WHEN DBMS_RANDOM.VALUE < 0.10 THEN 'ANNULEE'
                  WHEN v_depart(v_voy) < TRUNC(SYSDATE) THEN 'CONFIRMEE'
                  WHEN DBMS_RANDOM.VALUE < 0.70 THEN 'CONFIRMEE'
                  ELSE 'EN_ATTENTE'
                END;
    v_montant := v_nb * v_prix(v_voy);

    INSERT INTO reservations (id_client, id_voyage, date_reservation, nb_places, montant_total, statut)
    VALUES (TRUNC(DBMS_RANDOM.VALUE(1, v_nb_cli + 1)), v_ids_voy(v_voy), v_date_res,
            v_nb, v_montant, v_statut)
    RETURNING id_reservation INTO v_id_res;
    v_nb_resa := v_nb_resa + 1;

    -- Une réservation annulée ne consomme pas de places
    IF v_statut <> 'ANNULEE' THEN
      v_places(v_voy) := v_places(v_voy) - v_nb;
    END IF;

    v_mode1 := hasard(c_modes);
    v_mode2 := hasard(c_modes);
    -- 5. PAIEMENTS : confirmée = payée en 1 ou 2 fois ; en attente = acompte 30 % (1 fois sur 2)
    IF v_statut = 'CONFIRMEE' THEN
      IF DBMS_RANDOM.VALUE < 0.6 THEN
        INSERT INTO paiements (id_reservation, date_paiement, montant, mode_paiement)
        VALUES (v_id_res, v_date_res + TRUNC(DBMS_RANDOM.VALUE(0, 3)), v_montant, v_mode1);
        v_nb_paie := v_nb_paie + 1;
      ELSE
        INSERT INTO paiements (id_reservation, date_paiement, montant, mode_paiement)
        VALUES (v_id_res, v_date_res, ROUND(v_montant * 0.3, 2), v_mode1);
        INSERT INTO paiements (id_reservation, date_paiement, montant, mode_paiement)
        VALUES (v_id_res, LEAST(v_date_res + 30, TRUNC(SYSDATE)),
                v_montant - ROUND(v_montant * 0.3, 2), v_mode2);
        v_nb_paie := v_nb_paie + 2;
      END IF;
    ELSIF v_statut = 'EN_ATTENTE' AND DBMS_RANDOM.VALUE < 0.5 THEN
      INSERT INTO paiements (id_reservation, date_paiement, montant, mode_paiement)
      VALUES (v_id_res, v_date_res, ROUND(v_montant * 0.3, 2), v_mode1);
      v_nb_paie := v_nb_paie + 1;
    END IF;
  END LOOP;

  -- 6. Places restantes = capacité - places des réservations non annulées
  FORALL i IN 1 .. v_nb_voy
    UPDATE voyages SET places_restantes = v_places(i) WHERE id_voyage = v_ids_voy(i);

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Génération terminée : ' || c_dest.COUNT || ' destinations, ' ||
                       v_nb_cli || ' clients, ' || v_nb_voy || ' voyages, ' ||
                       v_nb_resa || ' réservations, ' || v_nb_paie || ' paiements.');
END;
/

-- Réactivation des triggers éventuels (voir plus haut)
BEGIN
  FOR t IN (SELECT table_name FROM dba_tables WHERE owner = 'AGENCE_APP') LOOP
    EXECUTE IMMEDIATE 'ALTER TABLE agence_app.' || t.table_name || ' ENABLE ALL TRIGGERS';
  END LOOP;
END;
/

-- Statistiques à jour pour l'optimiseur
EXEC DBMS_STATS.GATHER_SCHEMA_STATS('AGENCE_APP')

EXIT
