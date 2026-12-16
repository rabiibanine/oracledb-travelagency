#!/usr/bin/env python3
# =============================================================================
# captures.py : génère les captures « terminal » de la présentation (img/*.png)
# à partir d'extraits de la sortie réelle (docs/sortie_reference.txt, exécution
# complète du 2026-12-16). Les lignes ne sont pas inventées : elles sont
# recopiées de cette sortie, seulement raccourcies.
#
# Lancer   : python3 presentation/captures.py   (Pillow + police DejaVu Sans Mono)
# Résultat : presentation/img/capture_*.png
# =============================================================================
import os
import re
from PIL import Image, ImageDraw, ImageFont

DOSSIER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "img")
POLICE = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
POLICE_GRAS = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
ECHELLE = 2                      # rendu en 2x pour rester net une fois projeté
TAILLE = 15 * ECHELLE
INTERLIGNE = int(TAILLE * 1.45)
MARGE = 22 * ECHELLE
BARRE = 34 * ECHELLE

FOND = (24, 28, 36)
BARRE_FOND = (44, 50, 62)
TEXTE = (214, 219, 226)
INVITE = (125, 196, 255)
COMMENTAIRE = (128, 138, 152)

# Couleur d'une ligne selon son contenu (premier motif trouvé)
REGLES = [
    (r"ORA-|ERROR|ERREUR|FILE NOT FOUND|no rows selected", (255, 118, 118)),
    (r"READ WRITE|Media recovery complete|media recovery complete|OK : aucune|SERVICE_PDB OK|READ ONLY", (126, 222, 140)),
    (r"MOUNTED", (255, 190, 92)),
    (r"^\s+10\d\d \d\d:\d\d", (255, 226, 120)),
]


def couleur(ligne):
    if ligne.startswith("$ "):
        return INVITE
    if ligne.startswith(("--", ">>", "...")):
        return COMMENTAIRE
    for motif, c in REGLES:
        if re.search(motif, ligne):
            return c
    return TEXTE


def capture(nom, titre, lignes, largeur_car=78):
    police = ImageFont.truetype(POLICE, TAILLE)
    gras = ImageFont.truetype(POLICE_GRAS, TAILLE)
    titre_police = ImageFont.truetype(POLICE, 13 * ECHELLE)
    larg_car = police.getlength("M")
    l = int(MARGE * 2 + larg_car * largeur_car)
    h = BARRE + MARGE * 2 + INTERLIGNE * len(lignes)
    img = Image.new("RGB", (l, h), FOND)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, l, BARRE], fill=BARRE_FOND)
    for i, c in enumerate([(255, 95, 86), (255, 189, 46), (39, 201, 63)]):
        cx, cy, r = MARGE + i * 20 * ECHELLE, BARRE // 2, 6 * ECHELLE
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c)
    tw = d.textlength(titre, font=titre_police)
    d.text(((l - tw) / 2, BARRE // 2), titre, font=titre_police, fill=(190, 196, 206), anchor="lm")
    y = BARRE + MARGE
    for ligne in lignes:
        p = gras if ligne.startswith("$ ") else police
        d.text((MARGE, y), ligne.replace("\t", "    "), font=p, fill=couleur(ligne))
        y += INTERLIGNE
    img.save(os.path.join(DOSSIER, f"capture_{nom}.png"), optimize=True)


os.makedirs(DOSSIER, exist_ok=True)

capture("securite", "05_tests_securite.sql", [
    "$ sqlplus / as sysdba @/scripts/05_tests_securite.sql",
    ">> [lecteur] Écrire : attendu ORA-01031",
    "ORA-01031: insufficient privileges",
    ">> [dev] Effacer le journal d'audit : attendu ORA-01031",
    "ORA-01031: insufficient privileges",
    ">> [dev] Remplir 30 Mo, quota 20 Mo : attendu ORA-01536",
    "ORA-01536: space quota exceeded for tablespace 'TS_AGENCE'",
    ">> Mot de passe « abc » : attendu ORA-28003",
    "ORA-28003: password verification for the specified password failed",
    ">> 3 mauvais mots de passe puis le bon : attendu ORA-28000",
    "ORA-01017: invalid username/password; logon denied   (x3)",
    "ORA-28000: The account is locked.",
], 70)

capture("plsql", "07_tests_plsql.sql  (compte AGENCE_DEV)", [
    "$ sqlplus / as sysdba @/scripts/07_tests_plsql.sql",
    "=== 2. PROCÉDURE p_creer_reservation : 2 places",
    "        ID",
    "      2001",
    " ID_VOYAGE PLACES_RESTANTES",
    "         2               12        -- 14 avant : trigger",
    "=== 3. TRIGGER d'audit",
    "      2001 INSERT EN_ATTENTE AGENCE_DEV",
    "=== 4. 99 places",
    "ORA-20011: Places insuffisantes : 12 disponible(s)",
    "=== 5. voyage déjà parti, INSERT direct",
    "ORA-20010: Le voyage 6 est déjà parti",
    "=== 7. CURSEUR EXPLICITE p_expirer_reservations",
    "20 réservation(s) en attente annulée(s)",
], 62)

capture("panne_noarchivelog", "22_panne_noarchivelog.sh", [
    "$ /scripts/22_panne_noarchivelog.sh",
    ">> 2. Arrêt brutal (SHUTDOWN ABORT)",
    ">> 3. PANNE : suppression des fichiers de AGENCE_PDB",
    "removed '/opt/oracle/oradata/XE/AGENCE_PDB/system01.dbf'  ...",
    ">> 4. Redémarrage",
    "Database mounted.",
    "ORA-01157: cannot identify/lock data file 20",
    "XE           MOUNTED",
    "PDB$SEED     MOUNTED",
    "AGENCE_PDB   MOUNTED",
    "SERVICE_PDB  MOUNTED",
], 62)

capture("apres_noarchivelog", "11_verifier.sql  (après 23 ou 24)", [
    "$ sqlplus / as sysdba @/scripts/11_verifier.sql",
    "AGENCE_PDB   READ WRITE",
    "SERVICE_PDB  READ WRITE",
    "   CLIENTS    VOYAGES RESERVATIONS",
    "      1000        200         2000",
    "=== 4. Marqueurs (insérés après la sauvegarde) ===",
    "no rows selected",
], 62)

capture("charge", "Terminal 2 : 09_charge_continue.sh", [
    "$ /scripts/09_charge_continue.sh",
    "20:00:27  SERVICE_PDB OK  (1 opérations)",
    "20:00:28  SERVICE_PDB OK  (2 opérations)",
    "...",
    "20:00:38  SERVICE_PDB OK  (11 opérations)",
    "20:00:39  SERVICE_PDB OK  (12 opérations)",
    "20:00:40  SERVICE_PDB OK  (13 opérations)",
    "...",
    "20:01:03  SERVICE_PDB OK  (35 opérations)",
    "20:01:04  SERVICE_PDB OK  (36 opérations)",
], 46)

capture("panne_agence", "Terminal 1 : 33_panne_agence.sh", [
    "$ /scripts/33_panne_agence.sh",
    ">> 3. PANNE : suppression des fichiers de AGENCE_PDB (base ouverte)",
    "removed '/opt/oracle/oradata/XE/AGENCE_PDB/ts_agence01.dbf'  ...",
    ">> 4. Fermeture brutale de AGENCE_PDB et tentative de réouverture",
    "ORA-01157: cannot identify/lock data file 26",
    "ORA-01110: data file 26: '.../AGENCE_PDB/ts_agence01.dbf'",
    "PDB$SEED     READ ONLY",
    "AGENCE_PDB   MOUNTED",
    "SERVICE_PDB  READ WRITE",
], 70)

capture("restauration_manuelle", "Terminal 1 : 34 puis 11", [
    "$ /scripts/34_restauration_pdb_manuelle.sh",
    "opt/oracle/oradata/XE/AGENCE_PDB/ts_agence01.dbf  ...",
    "-- RECOVER AUTOMATIC DATABASE (dans la PDB)",
    "Media recovery complete.",
    "AGENCE_PDB   READ WRITE",
    "$ sqlplus / as sysdba @/scripts/11_verifier.sql",
    "   CLIENTS    VOYAGES RESERVATIONS",
    "      1002        200         2000",
    " ID_CLIENT HEURE",
    "      1001 20:00:32       -- depuis l'archive",
    "      1002 20:00:35       -- depuis le redo en ligne",
], 62)

capture("restauration_rman", "Terminal 1 : 35 puis 11", [
    "$ rman target / @/scripts/35_restauration_pdb_rman.rman",
    "RMAN> RESTORE PLUGGABLE DATABASE agence_pdb;",
    "restoring datafile 00026 to .../AGENCE_PDB/ts_agence01.dbf",
    "restore complete, elapsed time: 00:00:15",
    "RMAN> RECOVER PLUGGABLE DATABASE agence_pdb;",
    "archived log file name=/backups/arch/1_4_1252180791.dbf",
    "archived log file name=/backups/arch/1_5_1252180791.dbf",
    "media recovery complete, elapsed time: 00:00:00",
    "RMAN> ALTER PLUGGABLE DATABASE agence_pdb OPEN;",
    "$ sqlplus / as sysdba @/scripts/11_verifier.sql",
    "      1001 20:00:32",
    "      1002 20:00:35",
    "      1021 20:00:40",
    "      1022 20:00:44",
], 62)

capture("continuite", "10_continuite.sql", [
    "$ sqlplus / as sysdba @/scripts/10_continuite.sql",
    "OPERATIONS DEBUT     FIN       ECART_MAX_S VERDICT",
    "        36 20:00:27  20:01:04            2 OK : aucune interruption",
], 66)

print("captures générées dans", DOSSIER)
