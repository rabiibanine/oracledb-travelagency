// =============================================================================
// build.js : génère la présentation de soutenance (soutenance.pptx).
//
// Prérequis : Node.js et pptxgenjs (cd presentation && npm install pptxgenjs) ;
//             captures générées au préalable par captures.py.
// Lancer    : node presentation/build.js
// Résultat  : presentation/soutenance.pptx (16:9, en français, notes de
//             l'orateur sur chaque diapositive : qui parle et combien de temps).
// Les chiffres viennent de l'exécution complète du 2026-12-16
// (docs/sortie_reference.txt).
// =============================================================================
const path = require("path");
const fs = require("fs");
const pptxgen = require("pptxgenjs");

const ICI = __dirname;
const IMG = (n) => path.join(ICI, "img", n);
const LOGOS = path.join(ICI, "..", "report", "img");
const SORTIE = path.join(ICI, "soutenance.pptx");

// --- Thème : bleu du rapport, rouge pour la panne, vert pour le retour à la normale
const THEME = {
  name: "Agence de voyages",
  headFontFace: "Arial",
  bodyFontFace: "Calibri",
  colors: {
    dk1: "1B2430", lt1: "FFFFFF", dk2: "1F4E79", lt2: "EEF2F7",
    accent1: "1F4E79", accent2: "C0504D", accent3: "2E8B57",
    accent4: "D9822B", accent5: "5B8DB8", accent6: "7A8694",
    hlink: "1F4E79", folHlink: "5B8DB8",
  },
};
const HEX = THEME.colors;

const pres = new pptxgen();
pres.layout = "LAYOUT_16x9"; // 10 x 5.625 pouces
pres.title = "Agence de voyages : soutenance";
pres.author = "Rabii Banine, Yahya Bachri";
pres.theme = { headFontFace: THEME.headFontFace, bodyFontFace: THEME.bodyFontFace };
const C = pres.SchemeColor;
const BLEU = C.accent1, ROUGE = C.accent2, VERT = C.accent3, ORANGE = C.accent4;
const GRIS = C.accent6, FONCE = C.text1, CLAIR = C.background2;

// --- Taille réelle d'une image PNG (lue dans l'en-tête) pour garder ses proportions
function taille(fichier) {
  const b = fs.readFileSync(fichier);
  return { w: b.readUInt32BE(16), h: b.readUInt32BE(20) };
}
// Place une image dans un cadre (x, y, w, h) sans la déformer, centrée
function image(slide, fichier, x, y, w, h, nom, alt) {
  const t = taille(fichier);
  const r = Math.min(w / t.w, h / t.h);
  const iw = t.w * r, ih = t.h * r;
  slide.addImage({ path: fichier, x: x + (w - iw) / 2, y: y + (h - ih) / 2, w: iw, h: ih,
    objectName: nom, altText: alt });
}
const ombre = () => ({ type: "outer", color: "1B2430", opacity: 0.12, blur: 6, offset: 2, angle: 90 });

// Carte arrondie (fond teinté) avec ombre légère
function carte(slide, x, y, w, h, nom, fond = CLAIR) {
  slide.addShape(pres.shapes.ROUNDED_RECTANGLE, { x, y, w, h, rectRadius: 0.08,
    fill: { color: fond }, line: { type: "none" }, shadow: ombre(), objectName: nom });
}
// Pastille ronde numérotée : le motif visuel de la présentation
function pastille(slide, texte, x, y, d, fond = BLEU, nom = "pastille") {
  slide.addText(texte, { shape: pres.shapes.OVAL, x, y, w: d, h: d, fill: { color: fond },
    line: { type: "none" }, color: fond === C.background1 ? BLEU : C.background1, bold: true, fontSize: d > 0.5 ? 18 : 13,
    align: "center", valign: "middle", margin: 0, isTextBox: true, objectName: nom });
}
function texte(slide, contenu, opts) {
  slide.addText(contenu, Object.assign({ isTextBox: true, margin: 0, valign: "top",
    color: FONCE, fontSize: 14 }, opts));
}

// --- Dispositions (layouts)
const PIED = [
  { text: { text: "Rabii Banine & Yahya Bachri — Sujet 6 : Agence de voyages",
    options: { x: 0.5, y: 5.22, w: 6, h: 0.25, fontSize: 9, color: GRIS, margin: 0 } } },
];
pres.defineSlideMaster({
  title: "TITRE", background: { color: BLEU },
  objects: [
    { placeholder: { options: { name: "title", type: "title", x: 0.6, y: 1.75, w: 8.8, h: 0.9,
      fontSize: 40, bold: true, color: C.background1, valign: "bottom", align: "left", margin: 0 }, text: "" } },
    { placeholder: { options: { name: "body", type: "body", x: 0.6, y: 2.75, w: 8.8, h: 0.8,
      fontSize: 18, color: C.background1, valign: "top", margin: 0 }, text: "" } },
  ],
});
pres.defineSlideMaster({
  title: "SECTION", background: { color: BLEU },
  objects: [
    { placeholder: { options: { name: "title", type: "title", x: 0.6, y: 0.45, w: 8.8, h: 0.75,
      fontSize: 34, bold: true, color: C.background1, align: "left", margin: 0 }, text: "" } },
    { placeholder: { options: { name: "body", type: "body", x: 0.6, y: 1.2, w: 8.8, h: 0.45,
      fontSize: 16, color: "C9D6E6", margin: 0 }, text: "" } },
  ],
  slideNumber: { x: 9.1, y: 5.2, w: 0.4, h: 0.25, fontSize: 9, color: "C9D6E6", align: "right" },
});
pres.defineSlideMaster({
  title: "CONTENU", background: { color: C.background1 },
  objects: [
    { placeholder: { options: { name: "title", type: "title", x: 0.5, y: 0.3, w: 9, h: 0.65,
      fontSize: 30, bold: true, color: BLEU, valign: "middle", align: "left", margin: 0 }, text: "" } },
    ...PIED,
  ],
  slideNumber: { x: 9.1, y: 5.2, w: 0.4, h: 0.25, fontSize: 9, color: GRIS, align: "right" },
});

function contenu(titre, section) {
  const s = pres.addSlide({ masterName: "CONTENU", sectionTitle: section });
  s.addText(titre, { placeholder: "title" });
  return s;
}

// =============================================================================
// 1. Titre
// =============================================================================
pres.addSection({ title: "Introduction" });
let s = pres.addSlide({ masterName: "TITRE", sectionTitle: "Introduction" });
s.addShape(pres.shapes.ROUNDED_RECTANGLE, { x: 0.6, y: 0.45, w: 3.4, h: 0.95, rectRadius: 0.08,
  fill: { color: C.background1 }, line: { type: "none" }, objectName: "fond logos" });
image(s, path.join(LOGOS, "logo-universite-hassan-1er.png"), 0.75, 0.52, 0.95, 0.8,
  "logo université", "Logo de l'Université Hassan 1er");
image(s, path.join(LOGOS, "logo-ensa-berrechid.png"), 1.85, 0.55, 2.0, 0.75,
  "logo ENSA", "Logo de l'ENSA Berrechid");
s.addText("Agence de voyages", { placeholder: "title" });
s.addText("Deux PDB, sauvegarde et restauration d'une seule PDB sous Oracle 21c", { placeholder: "body" });
texte(s, [
  { text: "Rabii Banine  ·  Yahya Bachri", options: { bold: true, breakLine: true } },
  { text: "Encadré par Pr. Imane Sahmi  ·  Module Administration des bases de données  ·  Sujet 6" },
], { x: 0.6, y: 4.15, w: 8.8, h: 0.6, fontSize: 14, color: C.background1 });
texte(s, "ENSA Berrechid — Génie Informatique — 2026–2027",
  { x: 0.6, y: 4.95, w: 8.8, h: 0.3, fontSize: 11, color: "C9D6E6" });
s.addNotes("RABII (15 s). Se présenter tous les deux, annoncer le sujet 6 : une agence de voyages dans une PDB, un second service dans une autre PDB, et la restauration de la seule PDB de l'agence pendant que l'autre continue de travailler.");

// =============================================================================
// 2. Le sujet
// =============================================================================
s = contenu("Ce que demande le sujet", "Introduction");
const communs = [
  "PDB dédiée : ≥ 4 tables, ≥ 1 000 lignes générées",
  "3 profils : admin, développeur, lecture seule",
  "PL/SQL : fonctions, procédures, curseurs, triggers",
  "Sauvegardes à froid et à chaud, manuelles puis RMAN",
  "Restauration NOARCHIVELOG et ARCHIVELOG complète",
  "Démarche de résolution de la panne",
];
texte(s, "Pour tous les sujets", { x: 0.5, y: 1.15, w: 5.2, h: 0.3, fontSize: 14, bold: true, color: GRIS });
communs.forEach((t, i) => {
  const y = 1.55 + i * 0.57;
  pastille(s, String(i + 1), 0.5, y, 0.4, BLEU, `exigence ${i + 1}`);
  texte(s, t, { x: 1.05, y, w: 4.7, h: 0.4, valign: "middle" });
});
carte(s, 6.1, 1.15, 3.4, 3.85, "carte sujet 6", "FBEDEC");
texte(s, "Spécifique au sujet 6", { x: 6.35, y: 1.35, w: 3, h: 0.35, fontSize: 16, bold: true, color: ROUGE });
texte(s, [
  { text: "Deux PDB : l'agence et la comptabilité", options: { bullet: true, breakLine: true } },
  { text: "Requêtes continues sur la comptabilité", options: { bullet: true, breakLine: true } },
  { text: "Perte des fichiers de l'agence, l'autre PDB reste active", options: { bullet: true, breakLine: true } },
  { text: "Restaurer seulement la PDB de l'agence : à la main, puis avec RMAN", options: { bullet: true } },
], { x: 6.35, y: 1.85, w: 2.95, h: 3, paraSpaceAfter: 8 });
s.addNotes("RABII (45 s). Les six points communs à tous les sujets, puis la contrainte propre au sujet 6, à droite : c'est elle qu'on montrera en direct.");

// =============================================================================
// 3. Architecture
// =============================================================================
s = contenu("Architecture : une CDB, deux PDB", "Introduction");
s.addShape(pres.shapes.ROUNDED_RECTANGLE, { x: 0.5, y: 1.15, w: 6.0, h: 3.85, rectRadius: 0.08,
  fill: { color: C.background1 }, line: { color: GRIS, width: 1, dashType: "dash" }, objectName: "conteneur docker" });
texte(s, "Conteneur Docker oracle-agence  ·  Oracle 21c XE", { x: 0.7, y: 1.25, w: 5.6, h: 0.3, fontSize: 12, color: GRIS });
carte(s, 0.7, 1.6, 5.6, 0.7, "racine", CLAIR);
texte(s, [{ text: "CDB XE  —  CDB$ROOT", options: { bold: true, breakLine: true } },
  { text: "une instance, le dictionnaire Oracle", options: { fontSize: 12, color: GRIS } }],
  { x: 0.9, y: 1.68, w: 5.2, h: 0.55 });
const pdbs = [
  ["PDB$SEED", "modèle", CLAIR, FONCE],
  ["AGENCE_PDB", "5 tables · perdue pendant la démo", "FBEDEC", ROUGE],
  ["SERVICE_PDB", "comptabilité · doit rester ouverte", "EAF5EE", VERT],
];
pdbs.forEach(([nom, desc, fond, coul], i) => {
  const x = 0.7 + i * 1.9;
  carte(s, x, 2.45, 1.8, 1.45, `pdb ${nom}`, fond);
  texte(s, [{ text: nom, options: { bold: true, color: coul, breakLine: true } },
    { text: desc, options: { fontSize: 12, color: FONCE } }], { x: x + 0.12, y: 2.55, w: 1.56, h: 1.25 });
});
carte(s, 0.7, 4.05, 5.6, 0.75, "fichiers partagés", "E3EAF3");
texte(s, [{ text: "Partagés par toutes les PDB", options: { bold: true, breakLine: true } },
  { text: "fichiers de contrôle · redo logs · SPFILE  (volume oradata)", options: { fontSize: 12 } }],
  { x: 0.9, y: 4.12, w: 5.2, h: 0.6 });
const cles = [
  ["Chaque PDB a ses propres fichiers de données", "dossiers XE/AGENCE_PDB et XE/SERVICE_PDB"],
  ["Une PDB peut être fermée et restaurée seule", "les autres restent ouvertes"],
  ["Sauvegardes et archives sur un autre volume", "/backups survit à la perte des données"],
];
cles.forEach(([t, d], i) => {
  const y = 1.2 + i * 1.28;
  pastille(s, String(i + 1), 6.85, y, 0.4, BLEU, `idée ${i + 1}`);
  texte(s, [{ text: t, options: { bold: true, breakLine: true } },
    { text: d, options: { fontSize: 12, color: GRIS } }], { x: 7.4, y, w: 2.1, h: 1.15 });
});
s.addNotes("RABII (1 min). Tout tourne dans un conteneur Docker. Une seule instance, la CDB XE ; deux PDB créées depuis PDB$SEED avec FILE_NAME_CONVERT, chacune dans son dossier. Ce qui est partagé : instance, fichiers de contrôle, redo. Ce qui est propre à chaque PDB : ses fichiers de données. C'est ce qui permet de perdre et de restaurer une seule PDB.");

// =============================================================================
// 4. Modèle de données
// =============================================================================
pres.addSection({ title: "La base de l'agence" });
s = contenu("Le schéma de l'agence", "La base de l'agence");
function table(sl, nom, lignes, x, y, w = 1.9) {
  carte(sl, x, y, w, 0.8, `table ${nom}`, CLAIR);
  texte(sl, [{ text: nom, options: { bold: true, color: BLEU, fontSize: 13, breakLine: true } },
    { text: lignes, options: { fontSize: 12, color: GRIS } }], { x: x + 0.12, y: y + 0.1, w: w - 0.24, h: 0.62 });
}
table(s, "DESTINATIONS", "20 lignes", 0.5, 1.4);
table(s, "VOYAGES", "200 lignes", 0.5, 2.85);
table(s, "CLIENTS", "1 000 lignes", 3.3, 1.4);
table(s, "RESERVATIONS", "2 000 lignes", 3.3, 2.85);
table(s, "RESERVATIONS_AUDIT", "rempli par trigger", 3.3, 4.2, 2.3);
const fleche = (x, y, w, h, nom, dash) => s.addShape(pres.shapes.LINE, { x, y, w, h,
  line: { color: GRIS, width: 1.5, endArrowType: "triangle", dashType: dash || "solid" }, objectName: nom });
fleche(1.45, 2.2, 0, 0.65, "destination vers voyages");
fleche(2.4, 3.25, 0.9, 0, "voyages vers réservations");
fleche(4.25, 2.2, 0, 0.65, "clients vers réservations");
fleche(4.25, 3.65, 0, 0.55, "réservations vers audit", "dash");
carte(s, 6.0, 1.15, 3.5, 3.85, "chiffres", "E3EAF3");
texte(s, "3 220", { x: 6.25, y: 1.3, w: 3, h: 0.8, fontSize: 48, bold: true, color: BLEU, fontFace: THEME.headFontFace });
texte(s, "lignes générées par un bloc PL/SQL", { x: 6.25, y: 2.1, w: 3, h: 0.3, fontSize: 13, color: GRIS });
texte(s, [
  { text: "DBMS_RANDOM.SEED(2026) : les mêmes données à chaque exécution", options: { bullet: true, breakLine: true } },
  { text: "Propriétaire AGENCE_APP sans mot de passe (NO AUTHENTICATION)", options: { bullet: true, breakLine: true } },
  { text: "CHECK places_restantes BETWEEN 0 AND capacite : pas de surréservation", options: { bullet: true } },
], { x: 6.25, y: 2.55, w: 3.05, h: 2.35, fontSize: 13, paraSpaceAfter: 6 });
s.addNotes("YAHYA (45 s). Cinq tables. Les données sont générées par un bloc PL/SQL avec une graine fixe : mêmes données à chaque fois. Le propriétaire des tables n'a pas de mot de passe : personne ne peut se connecter comme lui et contourner les rôles. Les contraintes CHECK rendent la surréservation impossible au niveau de la base.");

// =============================================================================
// 5. Sécurité
// =============================================================================
s = contenu("Trois comptes, trois niveaux de droits", "La base de l'agence");
const comptes = [
  ["AGENCE_LECTEUR", "lecture seule", "SELECT seulement · 1 session · quota : aucun"],
  ["AGENCE_DEV", "lecture + écriture métier", "pas l'audit · 2 sessions · quota 20 Mo"],
  ["AGENCE_ADMIN", "dev + gestion des comptes", "3 échecs = verrouillé · mot de passe fort · illimité"],
];
comptes.forEach(([nom, role, det], i) => {
  const y = 1.15 + i * 1.3;
  carte(s, 0.5, y, 4.3, 1.15, `compte ${nom}`, CLAIR);
  pastille(s, String(i + 1), 0.68, y + 0.32, 0.5, BLEU, `niveau ${i + 1}`);
  texte(s, [{ text: nom, options: { bold: true, color: BLEU, breakLine: true } },
    { text: role, options: { bold: true, fontSize: 12, breakLine: true } },
    { text: det, options: { fontSize: 12, color: GRIS } }], { x: 1.35, y: y + 0.12, w: 3.35, h: 0.95 });
});
image(s, IMG("capture_securite.png"), 5.1, 1.15, 4.4, 2.4, "capture sécurité",
  "Sortie du script 05 : les erreurs ORA-01031, ORA-01536, ORA-28003 et ORA-28000 attendues");
texte(s, [
  { text: "Rôles emboîtés : LECTURE ⊂ DEV ⊂ ADMIN", options: { bold: true, breakLine: true } },
  { text: "Les privilèges vont aux rôles, les rôles aux personnes. Chaque erreur ci-dessus est la preuve qu'une règle fonctionne.", options: { fontSize: 13 } },
], { x: 5.1, y: 3.8, w: 4.4, h: 1.2 });
s.addNotes("YAHYA (1 min). Un profil par compte (mots de passe, sessions, inactivité), des rôles emboîtés, des quotas. Le script 05 se connecte avec chaque compte et essaie ce qui est interdit : les ORA- qu'on voit sont attendues. La limite d'une session du lecteur se montre à la main avec deux terminaux (ORA-02391).");

// =============================================================================
// 6. PL/SQL
// =============================================================================
s = contenu("Automatisation PL/SQL", "La base de l'agence");
const plsql = [
  ["Paquetage PKG_AGENCE", "f_prix_total, p_creer_reservation (FOR UPDATE), p_annuler_reservation"],
  ["Deux sortes de curseurs", "explicite + WHERE CURRENT OF ; boucle FOR pour le rapport"],
  ["Trois triggers", "contrôle (voyage parti, places), mise à jour des places, audit"],
  ["Tâche planifiée", "DBMS_SCHEDULER : expiration des réservations chaque nuit à 2 h"],
];
plsql.forEach(([t, d], i) => {
  const y = 1.15 + i * 0.97;
  pastille(s, String(i + 1), 0.5, y + 0.05, 0.45, BLEU, `plsql ${i + 1}`);
  texte(s, [{ text: t, options: { bold: true, breakLine: true } },
    { text: d, options: { fontSize: 12, color: GRIS } }], { x: 1.1, y, w: 3.6, h: 0.85 });
});
image(s, IMG("capture_plsql.png"), 4.95, 1.15, 4.55, 2.85, "capture plsql",
  "Sortie du script 07 : réservation créée, ligne d'audit, erreurs ORA-20011 et ORA-20010");
texte(s, "Les contrôles sont dans les triggers : ils s'appliquent même à un INSERT direct, sans passer par le paquetage.",
  { x: 4.95, y: 4.2, w: 4.55, h: 0.75, fontSize: 13, italic: true });
s.addNotes("YAHYA (1 min). Le paquetage regroupe la logique : une fonction de prix, des procédures, les deux types de curseurs. Les triggers protègent les règles même si quelqu'un écrit directement dans la table. Le script 07 tourne avec le compte développeur et annule tout à la fin. Montrer, si le temps le permet, 07_tests_plsql.sql en direct.");

// =============================================================================
// 7. Stratégie de sauvegarde
// =============================================================================
pres.addSection({ title: "Sauvegarde et restauration" });
s = contenu("Quatre sauvegardes, mesurées", "Sauvegarde et restauration");
texte(s, "Manuelle", { x: 2.3, y: 1.1, w: 3.4, h: 0.3, bold: true, color: GRIS, align: "center" });
texte(s, "RMAN", { x: 5.9, y: 1.1, w: 3.6, h: 0.3, bold: true, color: GRIS, align: "center" });
const lignesSauv = [
  ["À froid", "NOARCHIVELOG\nbase arrêtée", [["508 Mo · 1 min 16", "SHUTDOWN + tar czf de toute la CDB"], ["583 Mo · 57 s", "STARTUP MOUNT + BACKUP DATABASE"]]],
  ["À chaud", "ARCHIVELOG\nbase ouverte", [["80 Mo · 13 s", "BEGIN BACKUP + tar de AGENCE_PDB + END BACKUP"], ["110 Mo · 14 s", "BACKUP PLUGGABLE DATABASE … PLUS ARCHIVELOG"]]],
];
lignesSauv.forEach(([mode, sous, cellules], r) => {
  const y = 1.5 + r * 1.75;
  texte(s, [{ text: mode, options: { bold: true, fontSize: 18, color: BLEU, breakLine: true } },
    { text: sous, options: { fontSize: 12, color: GRIS } }], { x: 0.5, y: y + 0.3, w: 1.7, h: 1.1 });
  cellules.forEach(([chiffre, cmd], c) => {
    const x = c === 0 ? 2.3 : 5.9, w = c === 0 ? 3.4 : 3.6;
    carte(s, x, y, w, 1.55, `sauvegarde ${mode} ${c}`, r === 0 ? CLAIR : "EAF5EE");
    texte(s, chiffre, { x: x + 0.2, y: y + 0.2, w: w - 0.4, h: 0.55, fontSize: 24, bold: true,
      color: r === 0 ? BLEU : VERT, fontFace: THEME.headFontFace });
    texte(s, cmd, { x: x + 0.2, y: y + 0.85, w: w - 0.4, h: 0.6, fontSize: 12 });
  });
});
s.addNotes("RABII (1 min). À froid : base arrêtée, on copie toute la CDB, seule possibilité en NOARCHIVELOG. À chaud : la base reste ouverte ; à la main il faut BEGIN/END BACKUP, RMAN s'en passe. La sauvegarde à chaud de la seule PDB est environ cinq fois plus rapide et n'arrête personne. Toutes les sauvegardes sont compressées : le disque est limité.");

// =============================================================================
// 8. NOARCHIVELOG
// =============================================================================
s = contenu("NOARCHIVELOG : la même panne arrête tout", "Sauvegarde et restauration");
image(s, IMG("capture_panne_noarchivelog.png"), 0.5, 1.15, 4.4, 2.6, "capture panne noarchivelog",
  "Sortie du script 22 : ORA-01157, la CDB et toutes les PDB restent MOUNTED");
image(s, IMG("capture_apres_noarchivelog.png"), 5.1, 1.15, 4.4, 2.6, "capture après restauration",
  "Sortie du script 11 après restauration : 1000 clients, aucun marqueur");
texte(s, "Après SHUTDOWN ABORT, Oracle a besoin de tous les fichiers : toute la CDB reste MOUNTED.",
  { x: 0.5, y: 3.65, w: 4.4, h: 0.55, fontSize: 12, color: GRIS });
texte(s, "Restauration de toute la base (23 manuel 22 s, 24 RMAN 1 min 03) : le marqueur est perdu.",
  { x: 5.1, y: 3.65, w: 4.4, h: 0.55, fontSize: 12, color: GRIS });
const constats = [["Toute la CDB s'arrête", ROUGE], ["On restaure tout", ORANGE], ["Tout ce qui suit la sauvegarde est perdu", ROUGE]];
constats.forEach(([t, coul], i) => {
  const x = 0.5 + i * 3.05;
  carte(s, x, 4.35, 2.9, 0.65, `constat ${i + 1}`, i === 1 ? "FBF1E6" : "FBEDEC");
  texte(s, t, { x: x + 0.15, y: 4.35, w: 2.6, h: 0.65, bold: true, color: coul, valign: "middle", fontSize: 13 });
});
s.addNotes("RABII (1 min). Sans archives, la perte des fichiers d'une PDB bloque toute la CDB : la comptabilité aussi. On ne peut pas remettre à niveau des fichiers plus anciens que le reste : on restaure toute la base à l'instant de la sauvegarde. Le client MARQUEUR inséré après la sauvegarde a disparu. C'est pour éviter cela qu'on passe en ARCHIVELOG.");

// =============================================================================
// 9. Démonstration
// =============================================================================
pres.addSection({ title: "Démonstration" });
s = pres.addSlide({ masterName: "SECTION", sectionTitle: "Démonstration" });
s.addText("Démonstration en direct", { placeholder: "title" });
s.addText("Base en ARCHIVELOG, sauvegardes à chaud déjà faites (scripts 30, 31, 32)", { placeholder: "body" });
const etapes = [
  ["Charge continue", "script 09", "terminal 2"],
  ["Panne", "script 33", "AGENCE_PDB perdue"],
  ["Restauration manuelle", "script 34", "tar + RECOVER"],
  ["Nouvelle panne", "script 33", "AGENCE_PDB perdue"],
  ["Restauration RMAN", "script 35", "RESTORE + RECOVER"],
  ["Vérification", "scripts 11 et 10", "marqueurs, écart"],
];
etapes.forEach(([t, cmd, d], i) => {
  const x = 0.6 + i * 1.5;
  pastille(s, String(i + 1), x + 0.4, 2.1, 0.6, i === 1 || i === 3 ? ROUGE : C.background1, `étape ${i + 1}`);
  if (i < etapes.length - 1)
    s.addShape(pres.shapes.LINE, { x: x + 1.08, y: 2.4, w: 0.75, h: 0, objectName: `flèche ${i + 1}`,
      line: { color: "C9D6E6", width: 1.5, endArrowType: "triangle" } });
  texte(s, [{ text: t, options: { bold: true, breakLine: true } },
    { text: cmd, options: { fontSize: 11, color: "C9D6E6", breakLine: true } },
    { text: d, options: { fontSize: 11, color: "C9D6E6" } }],
    { x, y: 2.85, w: 1.4, h: 1.5, color: C.background1, align: "center", fontSize: 13 });
});
texte(s, "Si la démo échoue : diapositives en annexe et docs/sortie_reference.txt",
  { x: 0.6, y: 4.75, w: 8.8, h: 0.3, fontSize: 12, color: "C9D6E6" });
s.addNotes("RABII lance la charge (terminal 2), la panne puis la restauration manuelle. YAHYA lance la nouvelle panne, la restauration RMAN, puis 11 et 10. Environ 5 min. Phrases clés : 33 — le rm ne déclenche rien tout de suite, Linux garde les fichiers ouverts, on ferme donc la PDB comme un crash. 34 — restaurer remet de vieilles copies, récupérer rejoue les archives puis le redo en ligne. 35 — RMAN sait quelle sauvegarde et quelles archives utiliser : trois commandes.");

// =============================================================================
// 10. Résultats
// =============================================================================
s = contenu("Résultat : aucune perte, aucune interruption", "Démonstration");
const stats = [
  ["0", "donnée perdue", "4 marqueurs sur 4 retrouvés, dont un qui n'était que dans le redo en ligne", VERT],
  ["2 s", "plus grand écart sur SERVICE_PDB", "36 opérations pendant les deux pannes, 0 erreur", VERT],
  ["5 s / 17 s", "restauration manuelle / RMAN", "AGENCE_PDB seule, sans RESETLOGS", BLEU],
];
stats.forEach(([n, l, d, coul], i) => {
  const x = 0.5 + i * 3.05;
  carte(s, x, 1.2, 2.9, 2.35, `résultat ${i + 1}`, CLAIR);
  texte(s, n, { x: x + 0.2, y: 1.35, w: 2.5, h: 0.85, fontSize: 40, bold: true, color: coul, fontFace: THEME.headFontFace });
  texte(s, l, { x: x + 0.2, y: 2.2, w: 2.5, h: 0.5, fontSize: 14, bold: true });
  texte(s, d, { x: x + 0.2, y: 2.75, w: 2.5, h: 0.75, fontSize: 12, color: GRIS });
});
image(s, IMG("capture_continuite.png"), 0.5, 3.8, 9.0, 1.2, "capture continuité",
  "Sortie du script 10 : 36 opérations, écart maximal 2 secondes, aucune interruption");
s.addNotes("YAHYA (30 s). Les trois chiffres à retenir. Les marqueurs prouvent la récupération complète ; l'écart maximal de 2 s prouve que la comptabilité n'a jamais été interrompue.");

// =============================================================================
// 11. Démarche
// =============================================================================
pres.addSection({ title: "Conclusion" });
s = contenu("Démarche de gestion d'une panne", "Conclusion");
const demarche = [
  ["Détecter", "ORA-01157, journal d'alerte, V$RECOVER_FILE"],
  ["Délimiter", "quels fichiers, quel conteneur ?"],
  ["Isoler", "CLOSE ABORT de la PDB, le reste ouvert"],
  ["Restaurer", "tar ou RESTORE PLUGGABLE DATABASE"],
  ["Récupérer", "archives puis redo en ligne : RECOVER"],
  ["Ouvrir et vérifier", "11_verifier.sql, 10_continuite.sql"],
  ["Analyser", "cause, durée, fréquence des sauvegardes"],
];
demarche.forEach(([t, d], i) => {
  const col = i < 4 ? 0 : 1, row = i < 4 ? i : i - 4;
  const x = 0.5 + col * 4.6, y = 1.2 + row * 0.95;
  pastille(s, String(i + 1), x, y, 0.5, i === 3 || i === 4 ? VERT : BLEU, `démarche ${i + 1}`);
  texte(s, [{ text: t, options: { bold: true, breakLine: true } },
    { text: d, options: { fontSize: 12, color: GRIS } }], { x: x + 0.65, y: y - 0.03, w: 3.75, h: 0.8 });
});
carte(s, 5.1, 4.1, 4.4, 0.9, "rappel", "E3EAF3");
texte(s, "Restaurer = remettre une vieille copie. Récupérer = rejouer le redo jusqu'au dernier COMMIT.",
  { x: 5.3, y: 4.1, w: 4.0, h: 0.9, fontSize: 13, valign: "middle", bold: true, color: BLEU });
s.addNotes("YAHYA (1 min). Les sept étapes suivies dans le scénario, dans l'ordre. Insister sur Délimiter et Isoler : c'est ce qui permet de ne restaurer que la PDB touchée sans arrêter les autres services.");

// =============================================================================
// 12. NOARCHIVELOG ou ARCHIVELOG
// =============================================================================
s = contenu("NOARCHIVELOG ou ARCHIVELOG", "Conclusion");
const enTete = (t, coul) => ({ text: t, options: { bold: true, color: C.background1, fill: { color: coul }, fontSize: 14 } });
const cel = (t, o = {}) => ({ text: t, options: Object.assign({ fontSize: 14 }, o) });
s.addTable([
  [enTete("", BLEU), enTete("NOARCHIVELOG", ROUGE), enTete("ARCHIVELOG", VERT)],
  [cel("Arrêté par la panne", { bold: true }), cel("toute la CDB"), cel("AGENCE_PDB seule")],
  [cel("Restauré", { bold: true }), cel("toute la CDB"), cel("AGENCE_PDB seule")],
  [cel("Données perdues", { bold: true }), cel("tout depuis la sauvegarde"), cel("aucune")],
  [cel("Arrêt pour sauvegarder", { bold: true }), cel("oui (à froid)"), cel("non (à chaud)")],
], { x: 0.5, y: 1.2, w: 5.4, colW: [1.9, 1.75, 1.75], rowH: 0.5, border: { type: "solid", color: "D5DCE5", pt: 0.75 },
  fill: { color: C.background1 }, color: FONCE, valign: "middle", margin: [0, 0.08, 0, 0.08], objectName: "comparaison modes" });
carte(s, 6.2, 1.2, 3.3, 1.65, "manuel", CLAIR);
texte(s, [{ text: "Manuel", options: { bold: true, color: BLEU, breakLine: true } },
  { text: "Il faut savoir où sont les fichiers, gérer BEGIN/END BACKUP, archiver le bon journal. Formateur, mais un oubli et la sauvegarde est inutilisable.", options: { fontSize: 12 } }],
  { x: 6.4, y: 1.32, w: 2.95, h: 1.45 });
carte(s, 6.2, 3.0, 3.3, 1.65, "rman", "EAF5EE");
texte(s, [{ text: "RMAN", options: { bold: true, color: VERT, breakLine: true } },
  { text: "Suit sauvegardes et archives dans le fichier de contrôle, vérifie les blocs, pas de mode BACKUP. Trois commandes pour restaurer.", options: { fontSize: 12 } }],
  { x: 6.4, y: 3.12, w: 2.95, h: 1.45 });
texte(s, "Pour une agence qui enregistre des réservations en continu : ARCHIVELOG + RMAN.",
  { x: 0.5, y: 4.15, w: 5.4, h: 0.6, fontSize: 14, bold: true, color: BLEU });
s.addNotes("YAHYA (45 s). Le tableau résume les deux phases. Manuel contre RMAN : même résultat, mais RMAN enlève le risque d'erreur. Recommandation : ARCHIVELOG et sauvegardes RMAN régulières.");

// =============================================================================
// 13. Conclusion et questions
// =============================================================================
s = pres.addSlide({ masterName: "SECTION", sectionTitle: "Conclusion" });
s.addText("Merci — vos questions ?", { placeholder: "title" });
s.addText("Ce que nous retenons", { placeholder: "body" });
const retenir = [
  "Une PDB a ses propres fichiers : on peut la perdre et la restaurer seule",
  "Sans archives, une panne fait perdre tout ce qui suit la dernière sauvegarde",
  "Avec ARCHIVELOG et RMAN : restauration complète en quelques secondes, sans arrêter les autres services",
];
retenir.forEach((t, i) => {
  const y = 2.0 + i * 0.85;
  pastille(s, String(i + 1), 0.6, y, 0.5, C.background1, `retenir ${i + 1}`);
  texte(s, t, { x: 1.3, y, w: 8.1, h: 0.5, color: C.background1, fontSize: 16, valign: "middle" });
});
s.addNotes("YAHYA (15 s), puis questions pour les deux. Rabii répond sur sauvegarde et restauration, Yahya sur schéma, sécurité et PL/SQL. Réponses préparées : section 8 du guide (docs/walkthroughs/fr/guide.md).");

// =============================================================================
// Annexes : captures de la démo (plan B) et notions clés
// =============================================================================
pres.addSection({ title: "Annexes" });
s = contenu("Annexe — la panne de AGENCE_PDB", "Annexes");
image(s, IMG("capture_panne_agence.png"), 0.5, 1.15, 5.6, 3.0, "capture panne agence",
  "Sortie du script 33 : ORA-01157, AGENCE_PDB MOUNTED, SERVICE_PDB READ WRITE");
image(s, IMG("capture_charge.png"), 6.3, 1.15, 3.2, 3.0, "capture charge",
  "Sortie du script 09 : une ligne SERVICE_PDB OK par seconde pendant la panne");
texte(s, "Seule AGENCE_PDB est arrêtée (MOUNTED) ; la racine et SERVICE_PDB restent ouvertes, et la charge continue de répondre chaque seconde.",
  { x: 0.5, y: 4.35, w: 9, h: 0.6, fontSize: 13, color: GRIS });
s.addNotes("Plan B : à montrer si la démo en direct échoue, à la place des étapes 1 et 2.");

s = contenu("Annexe — restauration manuelle", "Annexes");
image(s, IMG("capture_restauration_manuelle.png"), 0.5, 1.15, 5.4, 3.85, "capture restauration manuelle",
  "Sortie des scripts 34 et 11 : Media recovery complete, AGENCE_PDB READ WRITE, marqueurs 1001 et 1002 présents");
texte(s, [
  { text: "1. Restaurer", options: { bold: true, color: BLEU, breakLine: true } },
  { text: "tar xzf : vieilles copies des 4 fichiers de la PDB", options: { fontSize: 13, breakLine: true } },
  { text: " ", options: { fontSize: 6, breakLine: true } },
  { text: "2. Récupérer", options: { bold: true, color: VERT, breakLine: true } },
  { text: "RECOVER AUTOMATIC DATABASE dans la PDB : archives puis redo en ligne", options: { fontSize: 13, breakLine: true } },
  { text: " ", options: { fontSize: 6, breakLine: true } },
  { text: "3. Ouvrir", options: { bold: true, color: BLEU, breakLine: true } },
  { text: "les deux marqueurs sont revenus : aucune perte", options: { fontSize: 13 } },
], { x: 6.2, y: 1.3, w: 3.3, h: 3.6 });
s.addNotes("Plan B : étape 3 de la démo.");

s = contenu("Annexe — restauration RMAN", "Annexes");
image(s, IMG("capture_restauration_rman.png"), 0.5, 1.15, 5.4, 3.85, "capture restauration RMAN",
  "Sortie des scripts 35 et 11 : restore, recover avec les archives 4 et 5, quatre marqueurs présents");
texte(s, [
  { text: "RESTORE PLUGGABLE DATABASE", options: { bold: true, color: BLEU, breakLine: true } },
  { text: "RMAN choisit seul la dernière sauvegarde de la PDB", options: { fontSize: 13, breakLine: true } },
  { text: " ", options: { fontSize: 6, breakLine: true } },
  { text: "RECOVER PLUGGABLE DATABASE", options: { bold: true, color: VERT, breakLine: true } },
  { text: "il retrouve les archives utiles grâce au fichier de contrôle", options: { fontSize: 13, breakLine: true } },
  { text: " ", options: { fontSize: 6, breakLine: true } },
  { text: "Pas de RESETLOGS", options: { bold: true, color: BLEU, breakLine: true } },
  { text: "récupération complète, fichier de contrôle intact", options: { fontSize: 13 } },
], { x: 6.2, y: 1.3, w: 3.3, h: 3.6 });
s.addNotes("Plan B : étapes 5 et 6 de la démo.");

s = contenu("Annexe — notions clés", "Annexes");
const notions = [
  ["Restaurer ou récupérer", "Restaurer : remettre des copies anciennes des fichiers. Récupérer : rejouer le redo (archives puis redo en ligne) pour les ramener au présent."],
  ["BEGIN / END BACKUP", "Fige le SCN de départ dans l'en-tête des fichiers et journalise des blocs entiers : une copie faite base ouverte devient utilisable. RMAN n'en a pas besoin."],
  ["RESETLOGS", "Après restauration d'un ancien fichier de contrôle (NOARCHIVELOG) : nouvel historique de redo, nouvelle incarnation. Inutile quand la récupération est complète."],
];
notions.forEach(([t, d], i) => {
  const x = 0.5 + i * 3.05;
  carte(s, x, 1.2, 2.9, 3.75, `notion ${i + 1}`, CLAIR);
  pastille(s, String(i + 1), x + 0.2, 1.4, 0.5, BLEU, `notion pastille ${i + 1}`);
  texte(s, t, { x: x + 0.2, y: 2.05, w: 2.5, h: 0.4, bold: true, color: BLEU });
  texte(s, d, { x: x + 0.2, y: 2.5, w: 2.5, h: 2.3, fontSize: 13 });
});
s.addNotes("Pour les questions du jury. D'autres réponses dans la section 8 du guide.");

// --- Écriture, puis couleurs du thème : pptxgenjs écrit toujours la palette
// Office par défaut dans ppt/theme/theme1.xml ; on la remplace par la nôtre pour
// que les couleurs « du thème » (bleu, rouge, vert...) soient les bonnes.
async function appliquerCouleurs(fichier) {
  const JSZip = require(require.resolve("jszip", { paths: [require.resolve("pptxgenjs")] }));
  const zip = await JSZip.loadAsync(fs.readFileSync(fichier));
  const nom = "ppt/theme/theme1.xml";
  let xml = await zip.file(nom).async("string");
  for (const [cle, val] of Object.entries(HEX)) {
    xml = xml.replace(new RegExp(`<a:${cle}>[\\s\\S]*?</a:${cle}>`), `<a:${cle}><a:srgbClr val="${val}"/></a:${cle}>`);
  }
  xml = xml.replace(/<a:clrScheme name="[^"]*"/, `<a:clrScheme name="${THEME.name}"`);
  zip.file(nom, xml);
  // nouvelle archive sans entrées de dossiers (certains services en ligne les refusent)
  const propre = new JSZip();
  for (const f of Object.values(zip.files)) if (!f.dir) propre.file(f.name, await f.async("nodebuffer"), { createFolders: false });
  fs.writeFileSync(fichier, await propre.generateAsync({ type: "nodebuffer", compression: "DEFLATE" }));
}

(async () => {
  await pres.writeFile({ fileName: SORTIE });
  await appliquerCouleurs(SORTIE);
  console.log("présentation générée :", SORTIE);
})();
