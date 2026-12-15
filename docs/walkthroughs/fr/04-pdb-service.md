# Guide 04 : La PDB Comptabilité et la charge continue (phase 4)

> Version anglaise : [`../en/04-service-pdb.md`](../en/04-service-pdb.md)
> Répond à la consigne du sujet 6 : *« Créer les deux PDB et lancer des requêtes continues sur la seconde PDB »*.

---

## 1. Pourquoi cette PDB

Le sujet 6 demande de perdre les fichiers de la PDB de l'agence **alors que la seconde PDB reste en activité**. `SERVICE_PDB` joue le service comptabilité de la même entreprise. Pendant la panne et la restauration, elle continue de recevoir des requêtes, et il faut pouvoir **prouver** qu'elle ne s'est jamais arrêtée.

---

## 2. Contenu

| Objet | Rôle |
|---|---|
| `SERVICE_APP` | Propriétaire du schéma sans connexion (`NO AUTHENTICATION`), comme `AGENCE_APP` |
| `COMPTA_USER` | Compte applicatif utilisé par la charge (mot de passe `COMPTA_PASSWORD` dans `.env`) |
| `COMPTES` | Plan de comptes simplifié (20 comptes : banque, caisse, fournisseurs, ventes...) |
| `ECRITURES` | 2 000 écritures comptables générées (débit ou crédit) |
| `HEARTBEAT` | Une ligne par itération de la charge : horodatage, nombre d'écritures, solde global |

---

## 3. La charge continue

`scripts/shell/06_charge_continue.sh [secondes]` exécute, chaque seconde :

1. une **nouvelle connexion** `COMPTA_USER` au service `service_pdb` ;
2. une **lecture** : `COUNT(*)` et `SUM(debit - credit)` sur `ECRITURES` ;
3. une **écriture** : une petite opération de caisse dans `ECRITURES` ;
4. une ligne `HEARTBEAT`, puis `COMMIT` ;
5. une ligne à l'écran : `19:28:51  SERVICE_PDB OK  écritures=2001  solde=195786.46`.

Si une itération échoue, elle affiche `ERREUR : ORA-xxxxx` et la boucle continue.

Ensuite, `scripts/shell/07_verifier_continuite.sh <minutes>` analyse les battements des N dernières minutes et calcule le **plus grand écart** entre deux battements consécutifs (fonction analytique `LAG`). Un écart de 10 secondes ou moins signifie que le service n'a jamais été interrompu.

---

## 4. Exécution

```bash
./scripts/shell/00_preparer_hote.sh          # ajoute COMPTA_PASSWORD à votre .env
./scripts/shell/08_creer_service.sh          # schéma + 2 000 écritures (recrée les tables)
./scripts/shell/06_charge_continue.sh 60     # 60 s de charge (Ctrl+C pour arrêter avant)
./scripts/shell/07_verifier_continuite.sh 5  # vérifie les 5 dernières minutes
```

Résultat attendu :

```
>> Charge continue sur SERVICE_PDB pendant 60s (Ctrl+C pour arrêter)
19:28:49  SERVICE_PDB OK  écritures=2000  solde=195771.06
19:28:51  SERVICE_PDB OK  écritures=2001  solde=195786.46
...
=== Continuité de SERVICE_PDB (HEARTBEAT) ===
BATTEMENTS PREMIER          DERNIER          ECART_MAX_S VERDICT
        59 15/12 19:28:49   15/12 19:29:49           1.2 OK : aucune interruption (écart <= 10 s)
```

Pendant la démo, la charge tourne dans un **second terminal** pendant toute la panne et la restauration.

---

## 5. Pièges rencontrés

- `c_comptes.COUNT` (méthode d'une collection PL/SQL) ne s'utilise pas dans un ordre SQL (`ORA-00984`) : copié d'abord dans une variable. Même famille d'erreur que les fonctions locales de la phase 1.
- La première version de la boucle considérait toute sortie contenant `ORA-` comme un succès, à cause de l'enchaînement des `grep` ; elle vérifie maintenant explicitement la ligne `SERVICE_PDB OK`.

---

## 6. Questions à préparer (soutenance)

- *Pourquoi une nouvelle connexion chaque seconde plutôt qu'une longue session ?* Cela montre que le listener et le service de la PDB acceptent toujours de nouvelles connexions pendant la panne, et une ligne s'affiche en direct.
- *Comment prouvez-vous que la seconde PDB est restée active ?* Aucune ligne `ERREUR` à l'écran, et le plus grand écart entre battements reste autour d'une seconde pendant toute la panne.
- *Les deux PDB partagent-elles quelque chose qui pourrait les casser toutes les deux ?* Oui : l'instance, les redo logs, l'undo de la racine, les fichiers de contrôle. C'est pourquoi on ne supprime que les **fichiers de données** de la PDB agence, qui n'appartiennent qu'à elle.

---

## 7. Phase suivante

Phase 5 : sauvegardes à froid (manuelle puis RMAN) et restauration NOARCHIVELOG.
