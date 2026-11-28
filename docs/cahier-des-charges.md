# Cahier des Charges — Plateforme MedScope

**Version :** 3.0 (Contexte Concours Santé Afrique de l'Ouest / Togo — Auditée)  
**Nature du projet :** Application Web Fullstack sécurisée (Projet de soutenance CDA — Niveau 6, Code TP-01281)

---

## 1. Contexte et Objectifs du Projet

Dans les facultés des sciences de la santé d'Afrique de l'Ouest (notamment au Togo), la première année constitue un **concours très sélectif en tronc commun** regroupant trois filières : **Médecine générale**, **Pharmacie** et **Odontostomatologie**. Les étudiants font face à quatre obstacles majeurs :
* Des cours magistraux denses, parfois incomplets, sans plateforme centralisée d'entraînement.
* Une hétérogénéité des supports et des divergences entre centres privés de renforcement de niveau, qui ne sont plus supervisés par l'université.
* Une incertitude sur la compétence réelle des étudiants d'années supérieures qui proposent des cours d'appui.
* Des modalités d'évaluation variées selon les matières (QCU/QCM avec ou sans pénalités, schémas anatomiques orientés et codés par couleur, questions rédactionnelles).

**MedScope** est une plateforme web collaborative d'entraînement et d'évaluation médicale qui vise à :
* Centraliser des **fiches de synthèse**, **schémas de référence** et **errata/points de divergence** obligatoirement **sourcés** (cours magistral, année universitaire, annales) afin de lever les ambiguïtés entre supports.
* Proposer un **entraînement ciblé intelligent** par répétition espacée (**algorithme SM-2**) couvrant aussi bien les QCU/QCM que les schémas et questions rédactionnelles (via grille d'auto-évaluation guidée).
* Organiser des **examens blancs chronométrés** sur les matières à QCU/QCM, résilients aux coupures réseau, reproduisant les barèmes réels (avec ou sans pénalité) et générant un classement anonymisé.
* Garantir la **fiabilité pédagogique** grâce à une procédure de qualification des tuteurs (justificatif académique + 3 contenus d'essai évalués + habilitation par matière) et une modération anti-sabotage.

---

## 2. Périmètre Pédagogique & Cartographie des Matières

| Matière | Formats d'entraînement (SM-2) | Mode Examen Blanc (Automatisé) |
| :--- | :--- | :--- |
| **Biologie cellulaire** | QCU/QCM + Exercices schémas (auto-évaluation) | `QCM_PENALITE` (QCU/QCM avec retrait de points) |
| **Physiologie** | QCU/QCM | `QCM_PENALITE` (QCU/QCM avec retrait de points) |
| **Botanique** | QCU/QCM (incluant QCM sur schémas) | `QCM_PENALITE` (QCU/QCM avec retrait de points) |
| **Embryologie** | QCU/QCM + Exercices schémas (auto-évaluation) | `QCM_PENALITE` (QCU/QCM avec retrait de points) |
| **Biophysique** | QCU/QCM | `QCM_SANS_PENALITE` (QCU/QCM sans retrait de points) |
| **Parasitologie** | QCU/QCM + Questions rédactionnelles (auto-évaluation) | `QCM_SANS_PENALITE` (partie QCU/QCM uniquement) |
| **Anatomie** | Schémas de référence (orientation + code couleur) + Questions rédactionnelles | Hors examen blanc automatique (Entraînement guidé) |
| **Biochimie, Chimie générale, Mathématiques, Physique, Informatique** | Fiches KaTeX + Exercices / Questions rédactionnelles (auto-évaluation) | Hors examen blanc automatique (Entraînement guidé) |

---

## 3. Acteurs et Périmètre Fonctionnel

Les rôles authentifiés héritent d'un socle commun (**Utilisateur authentifié** : déconnexion, gestion du profil/mot de passe, export JSON de ses données personnelles, suppression/anonymisation du compte) sans héritage croisé entre rôles métier (principe de moindre privilège).

| Acteur | Droits et fonctionnalités principales |
| :--- | :--- |
| **Visiteur** *(non authentifié)* | Consulter le catalogue public des matières et chapitres (aperçu limité) ; consulter les mentions légales et la politique de protection des données ; créer un compte étudiant (avec validation email) ; se connecter ; réinitialiser son mot de passe. |
| **Étudiant** *(Utilisateur authentifié)* | Consulter l'intégralité des fiches de synthèse, schémas et errata sourcés ; s'entraîner aux QCU/QCM (par matière ou file **SM-2**) ; s'entraîner sur les schémas et questions rédactionnelles (grille d'auto-évaluation **SM-2**) ; passer des examens blancs chronométrés (QCU/QCM, 1 tentative classante) ; consulter son tableau de bord, son historique de copies corrigées et le classement anonymisé ; signaler une erreur ou divergence sur un contenu ; déposer une candidature tuteur (justificatif + 3 contenus d'essai). |
| **Tuteur certifié** *(Utilisateur authentifié — habilité par matière)* | Dans ses matières habilitées : rédiger, modifier, publier et archiver des fiches, schémas de référence (avec critères d'orientation/couleurs), errata sourcés, QCU/QCM et questions rédactionnelles ; assembler et publier des examens blancs (20 ou 40 questions) ; prévisualiser ses contenus et examens (hors classement) ; traiter les signalements (corriger le contenu ou rejeter un signalement abusif). |
| **Administrateur** *(Utilisateur authentifié)* | Gérer l'arborescence du catalogue (matières, barèmes associés et chapitres) ; instruire les candidatures tuteurs (vérification du justificatif académique + évaluation des 3 contenus d'essai, puis approbation par matière ou rejet avec purge immédiate du justificatif) ; gérer les comptes, les habilitations et superviser la modération globale et l'archivage. |

---

## 4. Règles Métier Critiques

1. **Traçabilité obligatoire des sources :** Tout contenu publié (fiche, schéma, erratum, QCU/QCM, question rédactionnelle) doit obligatoirement indiquer sa **source** (ex. *Cours magistral*, *Annales du concours*, *Ouvrage de référence*) et son **année universitaire**. Les fiches portent un type explicite (`SYNTHESE` | `SCHEMA_REFERENCE` | `ERRATUM`).
2. **Moteur de notation configurable par matière (Design Pattern Strategy) :**
   * Chaque examen blanc QCU/QCM est noté sur **20 points** selon deux formats standards : **20 questions** ($P = 1{,}0$ point par question) ou **40 questions** ($P = 0{,}5$ point par question). Les QCU et QCM (textuels ou illustrés par schéma) comportent 4 à 5 propositions.
   * **Mode `QCM_PENALITE`** *(Biologie cellulaire, Physiologie, Botanique, Embryologie)* :
     * **Abstention** (aucune case cochée) = **`0` point**.
     * **Réponse exacte** (toutes les bonnes cases cochées, aucune mauvaise case) = **`+P` point**.
     * **Réponse incomplète sans erreur** *(cas QCM uniquement : au moins une bonne case cochée, aucune mauvaise case, mais oubli d'une bonne réponse)* = **`0` point**.
     * **Au moins une mauvaise réponse cochée** *(QCU ou QCM)* = **`-P` point** (annulation du point et retrait de $P$).
   * **Mode `QCM_SANS_PENALITE`** *(Biophysique, Parasitologie)* :
     * **Réponse exacte** = **`+P` point** ; tout autre cas (abstention, réponse incomplète ou fausse) = **`0` point**.
   * **Note plancher :** La note finale d'un examen blanc ne peut jamais descendre sous `0` : $\text{Note} = \max\left(0,\; \sum_{i=1}^{N} s_i\right)$.
3. **Répétition espacée unifiée (Algorithme SM-2 déterministe) :**
   * **Pour les QCU/QCM :** Réponse exacte ($+P$) $\rightarrow q = 5$ ; Abstention ou réponse incomplète sans erreur $\rightarrow q = 2$ ; Mauvaise réponse cochée $\rightarrow q = 0$.
   * **Pour les Schémas et Questions rédactionnelles :** L'étudiant consulte le corrigé / schéma de référence et valide une grille d'auto-évaluation (ex. pour l'Anatomie : *orientation respectée*, *code couleur anatomique respecté*, *légendes complètes*) produisant $q \in \{0\text{ (Non maîtrisé)},\; 2\text{ (Partiel)},\; 5\text{ (Maîtrisé)}\}$.
   * **Calcul SM-2 :** Facteur de facilité initialisé à $EF_0 = 2.5$ (plancher $1.3$) :
     $$EF' = \max\Big(1.3,\; EF + \big(0.1 - (5 - q) \times (0.08 + (5 - q) \times 0.02)\big)\Big)$$
     Si $q = 5$ : `repetitions` s'incrémente (`1j`, puis `6j`, puis $\text{round}(\text{intervalle} \times EF')$). Si $q < 3$ : `repetitions = 0` et replanification à `J + 1`.
4. **Qualification des tuteurs (Mécanisme A — Dossier + 3 essais) :**
   * Tout candidat (étudiant en 2e année ou plus : Médecine, Pharmacie, Odontostomatologie) soumet : (1) un justificatif académique de passage en année supérieure, (2) 1 à 3 matières souhaitées, et (3) **3 contenus d'essai sourcés** dans ces matières.
   * L'administrateur vérifie le justificatif et évalue la qualité scientifique et pédagogique des 3 essais avant d'accorder `ROLE_TUTEUR` **uniquement sur les matières validées**. En cas de signalements confirmés répétés, l'administrateur peut révoquer l'habilitation d'un tuteur sur une matière.
5. **Modération communautaire anti-sabotage :**
   * Seul un compte étudiant à **email vérifié** peut signaler un contenu (1 signalement maximum par `(contenuId, auteurId)`, protégé par rate-limiting).
   * Un QCM intégré à un **examen blanc actif** n'est **jamais masqué automatiquement** ; il reçoit un indicateur prioritaire `A_VERIFIER`.
   * Hors examen actif, au **3e signalement distinct**, le QCM bascule en `EN_REVISION` (masqué en entraînement) jusqu'à correction par un tuteur habilité (verrou optimiste `#[ORM\Version]`) ou rejet des signalements abusifs.
6. **Examens blancs chronométrés, résilience et intégrité historique :**
   * **Passage unique classant :** Une seule tentative notée par `(examenId, etudiantId)` compte pour le classement anonymisé (`UNIQUE` MySQL).
   * **Résilience réseau (adaptée au contexte Afrique de l'Ouest) :** Sauvegarde locale immédiate dans `localStorage` + synchronisation périodique dans MongoDB (`SessionExamen`). La date limite serveur (`debutLe + dureeMinutes + 30s` de grâce réseau) fait seule foi. L'index TTL MongoDB (`expireLe`) est fixé à **`dateLimiteSoumission + 24h`**. À la soumission, le serveur privilégie le dernier état transmis par le client (avec fallback MongoDB).
   * **Immutabilité des copies :** La transaction ACID MySQL enregistre un **snapshot JSON** de chaque question, de ses propositions, du corrigé et du barème appliqué afin qu'une modification ultérieure n'altère jamais les anciennes notes.

---

## 5. Exigences Non Fonctionnelles, Sécurité & Conformité Légale

* **Conformité RGPD (UE 2016/679) & Alignement Loi togolaise n° 2019-014 (protection des données personnelles) :**
  * **Minimisation & purge immédiate :** Le justificatif académique (PDF/JPEG/PNG $\le 5\text{ Mo}$, vérifié côté serveur par *magic bytes* `finfo`, stocké hors `/public`, consulté via flux streamé sécurisé `Content-Disposition: attachment`, `X-Content-Type-Options: nosniff`, `Cache-Control: no-store`) est détruit physiquement (`unlink`) dès la décision administrative, avec preuve enregistrée dans `JournalAudit`.
  * **Anonymisation & droit à l'oubli :** Le classement public n'expose que le `pseudo`. La suppression d'un compte anonymise les données personnelles (`email`, `nom`, `prenom`, `pseudo`) et révoque immédiatement la session ; les contenus rédigés par un tuteur supprimé restent disponibles sous *« Auteur anonymisé »*.
  * **Portabilité & conservation limitée :** Export JSON des données personnelles (`GET /api/utilisateurs/me/export`). Les adresses IP dans `JournalAudit` sont **pseudonymisées** par `HMAC-SHA256` (clé secrète applicative) et purgées par index TTL MongoDB à 365 jours.
* **Sécurité Applicative (ANSSI & OWASP Top 10) :**
  * Mots de passe hachés en `Argon2id` ; **session Symfony stateful** en cookie `HttpOnly` / `Secure` / `SameSite=Strict` ; **protection CSRF** par *Double Submit Cookie* (`X-CSRF-Token`) + contrôle `Origin`/`Referer` ; contrôle d'accès par **Security Voters** (incluant la vérification des matières habilitées du tuteur) ; rate-limiting sur authentification et signalements.
  * Validation serveur stricte (DTO + **Symfony Validator**), requêtes préparées Doctrine, verrouillage optimiste `#[ORM\Version]`, et pipeline frontend sécurisé **Extraction math $\rightarrow$ Marked.js $\rightarrow$ DOMPurify $\rightarrow$ KaTeX (`trust: false`)**.
* **Accessibilité (RGAA) & Éco-conception (Sobriété Data) :**
  * HTML5 sémantique, contrastes $\ge 4.5:1$, navigation complète au clavier.
  * Frontend ultra-léger sans framework lourd (HTML5/CSS3/JS Vanilla), schémas médicaux compressés en **WebP** avec chargement différé (`loading="lazy"`) et pagination systématique — essentiels pour les connexions mobiles à faible débit.

---

## 6. Architecture Technique & Découpage Produit

* **Stack retenue :** HTML5 / CSS3 / JS Vanilla (ES6+), **PHP 8.3 / Symfony 7** (API REST), **MySQL 8.0** (Doctrine ORM), **MongoDB 7** (Doctrine ODM — isolation de la charge temps réel d'examen et TTL d'audit), **Nginx**, **Docker / Docker Compose**, **PHPUnit**, **Playwright**, **PHPStan**, **PHP-CS-Fixer**, **GitHub Actions**.
* **Périmètre MVP v1.0 (Soutenance CDA — CP1 à CP11) :** Authentification stateful + validation email/reset mot de passe, conformité RGPD/Loi 2019-014 (export, anonymisation, purge justificatif), catalogue des matières/barèmes/chapitres, fiches/schémas/errata sourcés (Markdown + KaTeX + WebP), QCU/QCM (textuels et illustrés) avec stratégie de notation (avec/sans pénalité) et modération anti-sabotage, entraînement SM-2 (QCU/QCM + auto-évaluation schémas/rédactionnel), examens blancs chronométrés résilients (20 ou 40 questions, snapshot, classement anonymisé), candidatures tuteurs (justificatif + 3 essais), administration, tests et CI/CD.
* **Évolutions v1.1 (Post-soutenance) :** Import massif JSON/CSV de QCM, export PDF hors-ligne des fiches de révision, statistiques analytiques par filière visée.