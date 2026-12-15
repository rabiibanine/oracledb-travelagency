# Guide 01 : Schéma de l'agence et données générées (phase 1)

> Version anglaise : [`../en/01-agency-schema.md`](../en/01-agency-schema.md)
> Répond à la consigne : *« Créer une PDB dédiée au domaine du sujet, avec un schéma applicatif d'au moins 4 tables et 1 000 lignes générées par script »*.

---

## 1. Modèle de données

```
DESTINATIONS 1───n VOYAGES 1───n RESERVATIONS n───1 CLIENTS
                                  RESERVATIONS 1───n PAIEMENTS
                                  RESERVATIONS ····> RESERVATIONS_AUDIT (rempli par trigger, phase 3, sans FK)
```

| Table | Contenu | Contraintes principales | Lignes |
|---|---|---|---|
| `DESTINATIONS` | pays, ville, continent | `UNIQUE (pays, ville)`, continent dans une liste fixe | 50 |
| `CLIENTS` | nom, prénom, e-mail, téléphone, ville, date de naissance, date d'inscription | `UNIQUE email`, `CHECK` sur le format de l'e-mail | 1 000 |
| `VOYAGES` | voyage : destination, dates aller/retour, prix par personne, capacité, places restantes | FK → destination, `date_retour > date_depart`, prix > 0, `0 ≤ places_restantes ≤ capacite` | 300 |
| `RESERVATIONS` | un client réserve 1 à 10 places sur un voyage ; statut | FK → client, voyage ; statut dans `CONFIRMEE / EN_ATTENTE / ANNULEE` | 3 000 |
| `PAIEMENTS` | montant, date, mode | FK → réservation, montant > 0, mode dans `CARTE / VIREMENT / ESPECES / CHEQUE` | 3 365 |
| `RESERVATIONS_AUDIT` | qui a modifié quelle réservation, quand, ancien/nouveau statut | aucune volontairement (l'historique doit survivre aux suppressions) | 0 pour l'instant |

Toutes les clés primaires sont des colonnes `GENERATED ALWAYS AS IDENTITY` (pas de séquence à gérer). Chaque clé étrangère est indexée, ce qui évite les parcours complets et les verrous de table lors de la suppression d'une ligne parente.

Total : **environ 7 700 lignes**, bien au-delà des 1 000 exigées.

---

## 2. Fichiers

| Fichier | Rôle |
|---|---|
| `scripts/sql/10_agence/00_creer_proprietaire.sql` | Crée l'utilisateur `AGENCE_APP`, **propriétaire** des objets, en `NO AUTHENTICATION` (personne ne peut s'y connecter), avec un quota sur `TS_AGENCE` et les privilèges `CREATE ...` directs. |
| `scripts/sql/10_agence/01_creer_tables.sql` | Supprime et recrée les 6 tables avec contraintes, index et commentaires. |
| `scripts/sql/10_agence/02_generer_donnees.sql` | Générateur PL/SQL (détails plus bas). |
| `scripts/sql/10_agence/03_verifier_donnees.sql` | Nombre de lignes, 5 contrôles de cohérence, statistiques pour le rapport. |
| `scripts/shell/02_creer_schema_agence.sh` | Exécute les quatre scripts dans l'ordre. |

Tous les scripts SQL s'exécutent en SYSDBA depuis la racine, puis basculent avec :

```sql
ALTER SESSION SET CONTAINER = AGENCE_PDB;      -- entrer dans la PDB de l'agence
ALTER SESSION SET CURRENT_SCHEMA = AGENCE_APP; -- les noms non qualifiés désignent AGENCE_APP.xxx
```

---

## 3. Fonctionnement du générateur

1. `DBMS_RANDOM.SEED(2026)` : graine fixe, donc **chaque exécution produit les mêmes données**.
2. Vide les tables (enfants d'abord) et remet les colonnes identité à 1.
3. **Destinations** : une liste fixe de 50 destinations réelles, au format `"pays|ville|continent"`, découpée avec `REGEXP_SUBSTR`.
4. **Clients** : prénoms et noms aléatoires (marocains et français), e-mail unique (`prenom.nom<n>@exemple.ma`, sans accents), téléphone `06xxxxxxxx`, date de naissance entre 1950 et 2005.
5. **Voyages** : 300 voyages, 6 par destination, départs entre il y a 12 mois et dans 12 mois, 3 à 21 jours, 300 à 5 000 par personne, 20 à 60 places.
6. **Réservations** : 3 000 réservations de 1 à 4 places. Les places restantes de chaque voyage sont suivies dans un tableau PL/SQL, donc **aucun voyage n'est surréservé**. Statut : 10 % annulées ; voyages passés confirmés ; voyages futurs confirmés à 70 %, en attente à 30 %. Une réservation annulée ne consomme pas de places.
7. **Paiements** : une réservation confirmée est entièrement payée (en une fois, ou acompte de 30 % + solde 30 jours plus tard) ; la moitié des réservations en attente ont un acompte de 30 %.
8. `places_restantes` de chaque voyage est mis à jour en une seule opération groupée (`FORALL UPDATE`).
9. Les statistiques sont calculées (`DBMS_STATS.GATHER_SCHEMA_STATS`) pour l'optimiseur.

Deux détails à connaître :
- Le générateur **désactive tous les triggers** du schéma pendant le chargement, puis les réactive. La phase 3 ajoutera des triggers qui refusent les réservations sur des voyages passés, or l'historique généré en contient.
- Une fonction PL/SQL déclarée dans un bloc (comme `hasard()` ici) **ne peut pas être appelée dans un ordre SQL** (`PLS-00231`). On calcule d'abord la valeur dans une variable, puis on l'utilise dans l'`INSERT`. Nous avons eu cette erreur au premier essai.

---

## 4. Exécution

Prérequis : phase 0 terminée (base démarrée, PDB créées).

```bash
./scripts/shell/02_creer_schema_agence.sh
```

Environ 5 secondes. Résultat attendu (fin) :

```
=== Nombre de lignes par table ===
DESTINATIONS          50
CLIENTS             1000
VOYAGES              300
RESERVATIONS        3000
PAIEMENTS           3365
RESERVATIONS_AUDIT     0
=== Contrôles de cohérence ===
Places restantes cohérentes avec les réservations       OK
Montant des réservations = places x prix                OK
Réservations confirmées entièrement payées              OK
Aucun surpaiement                                       OK
Pas de réservation en attente sur un voyage passé       OK
```

suivi des réservations par statut et du chiffre d'affaires confirmé par continent.

⚠️ Le relancer **recrée les tables** (les données sont régénérées à l'identique, mais tout ajout manuel est perdu).

### Explorer les données

```bash
docker exec -it oracle-agence sqlplus / as sysdba
```
```sql
ALTER SESSION SET CONTAINER = AGENCE_PDB;
ALTER SESSION SET CURRENT_SCHEMA = AGENCE_APP;
SELECT * FROM voyages WHERE ROWNUM <= 5;
SELECT c.prenom, c.nom, v.libelle, r.nb_places, r.statut
FROM reservations r JOIN clients c USING (id_client) JOIN voyages v USING (id_voyage)
WHERE ROWNUM <= 10;
```

---

## 5. Décisions

| Décision | Raison en bref |
|---|---|
| [0008](../../decisions/0008-schema-only-owner.md) Propriétaire sans connexion | Le propriétaire des tables n'est pas une personne. Personne ne se connecte en `AGENCE_APP` ; on utilise les comptes admin/dev/lecteur de la phase 2 (moindre privilège). |
| [0009](../../decisions/0009-seeded-data-generator.md) Générateur à graine fixe | Mêmes données à chaque exécution ; dates relatives à aujourd'hui pour toujours avoir des voyages passés, en cours et futurs pendant la démo ; triggers désactivés pendant le chargement. |

Vérifié : les 5 contrôles sont OK, une deuxième exécution donne exactement les mêmes données (mêmes sommes `ORA_HASH`), et les accents (`Chloé`, `Séville`) sont bien stockés (base et client en AL32UTF8).

---

## 6. Questions à préparer (soutenance)

- *Pourquoi des colonnes identité plutôt que des séquences ?* Même mécanisme en interne (Oracle crée une séquence), mais déclaré dans la table, donc impossible de l'oublier dans un `INSERT`.
- *Pourquoi indexer les clés étrangères ?* Jointures plus rapides, et la suppression d'une ligne parente ne verrouille ni ne parcourt toute la table enfant.
- *Pourquoi `RESERVATIONS_AUDIT` n'a pas de clé étrangère ?* Un journal d'audit doit conserver l'historique même après la suppression de la réservation.
- *Comment garantissez-vous l'absence de surréservation dans les données générées ?* Les places restantes sont suivies par voyage pendant la génération, et `03_verifier_donnees.sql` les recalcule à partir des réservations.
- *Pourquoi personne ne peut se connecter en `AGENCE_APP` ?* C'est un compte « schéma seul » : il possède les objets, et les personnes reçoivent des droits dessus via des rôles (phase 2).

---

## 7. Phase suivante

Phase 2 : les trois profils d'utilisateurs (administrateur, développeur, lecture seule) avec rôles, profils de mots de passe, quotas et privilèges, plus des scripts de test qui prouvent chaque règle.
