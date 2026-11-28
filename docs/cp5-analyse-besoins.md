# Analyse des Besoins — Plateforme MedScope (CP5)

**Version :** 1.0 (Alignée sur le Cahier des Charges v3.0 et `docs/uml/use-cases.puml`)  
**Périmètre :** Tronc commun Sciences de la Santé — Afrique de l'Ouest / Togo (Médecine générale, Pharmacie, Odontostomatologie)

---

## 1. Catalogue des Règles de Gestion (RG)

| Code | Domaine | Règle métier vérifiable |
| :--- | :--- | :--- |
| **RG-01** | Comptes & Sécurité | L'inscription crée un compte `ROLE_ETUDIANT` inactif tant que l'adresse email n'est pas vérifiée via un jeton temporaire à usage unique. Le mot de passe (≥ 12 caractères, complexité ANSSI) est haché en `Argon2id`. |
| **RG-02** | Traçabilité pédagogique | Tout contenu publié (fiche `SYNTHESE`, `SCHEMA_REFERENCE`, `ERRATUM`, QCU/QCM ou question rédactionnelle) doit obligatoirement renseigner une **source explicite** (ex. *Cours magistral Pr. X*, *Annales*) et une **année universitaire**. |
| **RG-03** | Stratégie de notation | Chaque matière éligible aux examens blancs est rattachée à une stratégie de notation : `QCM_PENALITE` (Biologie cellulaire, Physiologie, Botanique, Embryologie) ou `QCM_SANS_PENALITE` (Biophysique, Parasitologie). Les autres matières (Anatomie, Biochimie, Chimie générale, Maths, Physique, Informatique) relèvent exclusivement de l'entraînement guidé. |
| **RG-04** | Format & barème d'examen | Un examen blanc QCU/QCM est noté sur 20 points selon deux formats : **20 questions** ($P = 1{,}0$ pt) ou **40 questions** ($P = 0{,}5$ pt). En mode `QCM_PENALITE` : abstention = `0`, réponse exacte = `+P`, réponse QCM incomplète sans fausse case = `0`, ≥ 1 mauvaise case cochée (QCU ou QCM) = `-P`. En mode `QCM_SANS_PENALITE` : exacte = `+P`, tout autre cas = `0`. |
| **RG-05** | Note plancher | La note finale d'un examen blanc ne peut jamais être négative : $\text{Note} = \max\left(0,\; \sum_{i=1}^{N} s_i\right)$. |
| **RG-06** | Répétition espacée (SM-2) | Toute réponse en entraînement met à jour l'état SM-2 de l'étudiant sur l'item ($EF_0 = 2.5$, plancher $1.3$). Pour les QCU/QCM : exacte $\rightarrow q=5$, abstention/incomplète sans erreur $\rightarrow q=2$, erreur $\rightarrow q=0$. Pour les schémas et questions rédactionnelles : la grille d'auto-évaluation guidée (ex. orientation, code couleur anatomique, légendes) produit $q \in \{0, 2, 5\}$. Si $q < 3$, `repetitions = 0` et révision planifiée à `J + 1`. |
| **RG-07** | Qualification tuteur (Mécanisme A) | Un étudiant candidat au rôle de tuteur doit fournir : (1) un justificatif académique de passage en 2e année ou plus (PDF/JPEG/PNG ≤ 5 Mo, contrôlé par *magic bytes* `finfo`, stocké hors `/public`), (2) 1 à 3 matières demandées, et (3) **3 contenus d'essai sourcés**. L'administrateur n'accorde `ROLE_TUTEUR` que sur les matières effectivement validées. |
| **RG-08** | Purge & audit du justificatif | Dès qu'une candidature tuteur est approuvée ou rejetée, le fichier justificatif est physiquement détruit (`unlink`) sur le serveur et une preuve horodatée de purge est enregistrée dans `JournalAudit` (MongoDB). |
| **RG-09** | Habilitation par matière | Un tuteur certifié ne peut créer, modifier, archiver des contenus ou traiter des signalements **que dans ses matières habilitées** (contrôle imposé côté serveur par Symfony Security Voters). |
| **RG-10** | Modération anti-sabotage | Seul un étudiant à email vérifié peut signaler un contenu (1 signalement maximum par `(contenuId, auteurId)`, soumis à rate-limiting). Un QCM lié à un examen blanc actif n'est jamais masqué automatiquement (`A_VERIFIER`). Hors examen actif, au **3e signalement distinct**, le QCM passe en `EN_REVISION` (masqué en entraînement) jusqu'à résolution (protégée par verrou optimiste `#[ORM\Version]`). |
| **RG-11** | Passage unique & résilience examen | Un étudiant ne dispose que d'une seule tentative classante par examen blanc (`UNIQUE (examen_id, etudiant_id)`). Les réponses sont sauvegardées en temps réel dans `localStorage` et synchronisées périodiquement dans `SessionExamen` (MongoDB, TTL à `dateLimiteSoumission + 24h`). Le délai serveur fait foi : `debutLe + dureeMinutes + 30s` de grâce réseau. |
| **RG-12** | Immutabilité des copies | À la soumission, la transaction ACID MySQL persiste la note, le rang calculable et un **snapshot JSON figé** des questions, propositions, réponses et barème appliqué, afin qu'une édition ultérieure n'altère jamais l'historique. |
| **RG-13** | Anonymisation & droit à l'oubli | Le classement public d'un examen n'expose que le `pseudo`. La suppression d'un compte anonymise immédiatement les données personnelles (`email`, `nom`, `prenom`, `pseudo`), révoque la session active et conserve les contenus pédagogiques d'un tuteur sous *« Auteur anonymisé »* (RGPD & Loi togolaise n° 2019-014). |
| **RG-14** | Protection des journaux & XSS | Les adresses IP enregistrées dans `JournalAudit` sont pseudonymisées par `HMAC-SHA256` et purgées par index TTL à 365 jours. Tout contenu Markdown/LaTeX rendu côté client passe par le pipeline strict `Extraction math → Marked.js → DOMPurify → KaTeX (trust: false)`. |

---

## 2. Matrice des Habilitations (RBAC & Security Voters)

**Légende :** `✓` Autorisé | `✓*` Autorisé sous condition (contrôle Voter : propriétaire, matière habilitée ou email vérifié) | `✗` Refusé (`401` / `403`).

| Ressource / Action | Visiteur | Étudiant | Tuteur certifié | Administrateur | Contrôle serveur (Voter / Garde) |
| :--- | :---: | :---: | :---: | :---: | :--- |
| Consulter le catalogue public (aperçu limité) & mentions légales | ✓ | ✓ | ✓ | ✓ | Accès public |
| S'inscrire, valider son email, se connecter, reset mot de passe | ✓ | ✗ | ✗ | ✗ | Rate-limiting IP/compte |
| Gérer son profil, exporter ses données (JSON), anonymiser son compte | ✗ | ✓* | ✓* | ✓* | `USER_SELF` (propriétaire du compte) |
| Consulter l'intégralité des fiches, schémas de référence et errata | ✗ | ✓ | ✓ | ✓ | `IS_AUTHENTICATED_FULLY` |
| S'entraîner (QCU/QCM, schémas, rédactionnel) & file SM-2 | ✗ | ✓ | ✗ | ✗ | `ROLE_ETUDIANT` |
| Passer un examen blanc chronométré & consulter sa copie / classement | ✗ | ✓* | ✗ | ✗ | `EXAM_TAKE` (1 tentative classante, délai serveur) |
| Signaler une erreur ou divergence sur un contenu | ✗ | ✓* | ✗ | ✗ | `CONTENT_REPORT` (email vérifié, 1 fois/contenu) |
| Déposer une candidature tuteur (justificatif + 3 essais) | ✗ | ✓* | ✗ | ✗ | `TUTOR_APPLY` (aucune candidature en cours) |
| Créer / modifier / archiver fiches, schémas, errata, QCM, rédactionnels | ✗ | ✗ | ✓* | ✓ | `SUBJECT_MANAGE` (matière habilitée du tuteur) |
| Assembler / publier un examen blanc & prévisualiser hors classement | ✗ | ✗ | ✓* | ✓ | `SUBJECT_MANAGE` (20 ou 40 QCM valides) |
| Traiter les signalements (corriger contenu ou rejeter signalement) | ✗ | ✗ | ✓* | ✓ | `REPORT_RESOLVE` (matière habilitée + `#[ORM\Version]`) |
| Gérer le catalogue (matières, stratégies de notation, chapitres) | ✗ | ✗ | ✗ | ✓ | `ROLE_ADMIN` |
| Télécharger un justificatif en flux streamé & instruire une candidature | ✗ | ✗ | ✗ | ✓ | `ROLE_ADMIN` + purge `unlink` obligatoire |
| Gérer les utilisateurs, révoquer une habilitation tuteur, modération globale | ✗ | ✗ | ✗ | ✓ | `ROLE_ADMIN` |

---

## 3. Backlog des User Stories (MVP v1.0 & v1.1)

### Périmètre `MVP v1.0` (Soutenance CDA)

#### Jalon J3 — Comptes, RGPD & Catalogue
* **US-01 (Authentification sécurisée) :** En tant que visiteur, je veux créer un compte étudiant avec validation email et me connecter via une session sécurisée afin d'accéder à mon espace personnel.
* **US-02 (Droits RGPD / Loi 2019-014) :** En tant qu'utilisateur authentifié, je veux exporter mes données au format JSON ou supprimer/anonymiser mon compte afin d'exercer mes droits légaux sans casser les contenus collectifs.
* **US-03 (Administration du catalogue) :** En tant qu'administrateur, je veux créer et organiser les matières, leur stratégie de notation (`QCM_PENALITE` / `QCM_SANS_PENALITE` / entraînement guidé) et leurs chapitres afin de structurer le programme du tronc commun.
* **US-04 (Candidature tuteur — Mécanisme A) :** En tant qu'étudiant d'année supérieure, je veux déposer mon justificatif académique, choisir 1 à 3 matières et soumettre 3 contenus d'essai sourcés afin de prouver ma capacité pédagogique.
* **US-05 (Instruction & purge du justificatif) :** En tant qu'administrateur, je veux consulter le justificatif en flux sécurisé et évaluer les 3 essais afin d'habiliter le tuteur sur les matières validées ou de rejeter la demande, avec destruction immédiate du fichier.

#### Jalon J4 — Contenus sourcés, Modération & Entraînement SM-2
* **US-06 (Production pédagogique sourcée) :** En tant que tuteur certifié, je veux publier dans mes matières habilitées des fiches (`SYNTHESE`, `SCHEMA_REFERENCE` WebP avec critères d'orientation/couleurs, `ERRATUM`), des QCU/QCM et des questions rédactionnelles obligatoirement sourcés afin de fournir une référence fiable face aux supports divergents.
* **US-07 (Entraînement QCU/QCM avec SM-2) :** En tant qu'étudiant, je veux m'entraîner sur les QCU/QCM par matière ou via ma file SM-2 du jour afin de cibler automatiquement mes lacunes.
* **US-08 (Entraînement schémas & rédactionnel avec SM-2) :** En tant qu'étudiant, je veux m'exercer sur les schémas (Anatomie, Bio cell, Embryo, Botanique) et questions rédactionnelles, puis m'auto-évaluer sur une grille guidée (orientation, code couleur, légendes/mots-clés) afin que ces matières alimentent aussi mon planning SM-2.
* **US-09 (Modération anti-sabotage) :** En tant qu'étudiant à email vérifié, je veux signaler une erreur ou divergence sur un contenu afin qu'un tuteur habilité la corrige sans bloquer les examens blancs en cours.

#### Jalon J5 — Examens blancs résilients & Tableaux de bord
* **US-10 (Assemblage d'examen blanc) :** En tant que tuteur certifié, je veux assembler un examen blanc chronométré de 20 ou 40 QCU/QCM dans une matière habilitée et le prévisualiser hors classement afin de préparer les étudiants aux conditions réelles du concours.
* **US-11 (Passage résilient d'examen blanc) :** En tant qu'étudiant, je veux passer un examen blanc chronométré avec sauvegarde locale (`localStorage`) et synchronisation serveur (`MongoDB`) afin de ne pas perdre mes réponses en cas de coupure réseau.
* **US-12 (Notation, copie figée & classement anonymisé) :** En tant qu'étudiant, je veux consulter ma note calculée selon le barème de la matière (plancher à `0/20`), ma copie corrigée figée et mon rang dans le classement anonymisé (`pseudo`) afin d'évaluer mon niveau au concours.

#### Critères d'acceptation clés (Format Gherkin)

```gherkin
Fonctionnalité: Notation d'un QCM avec pénalité et note plancher (US-12 / RG-04, RG-05)
  Scénario: Calcul sur un examen de Biologie cellulaire (20 questions, P = 1.0, QCM_PENALITE)
    Étant donné un examen blanc en "Biologie cellulaire" en mode "QCM_PENALITE" à 20 questions
    Et l'étudiant obtient 1 réponse exacte (+1), 1 abstention (0), 1 QCM incomplet sans mauvaise case (0) et 3 questions avec au moins une mauvaise case cochée (-3)
    Quand l'étudiant soumet sa copie dans le délai serveur autorisé
    Alors le score brut vaut -2.0 et la note finale enregistrée vaut 0.0 / 20
    Et un snapshot JSON immuable de la copie est persisté en transaction ACID MySQL

Fonctionnalité: Purge immédiate du justificatif académique (US-05 / RG-08)
  Scénario: Approbation partielle d'une candidature tuteur
    Étant donné une candidature en attente avec justificatif stocké hors "/public" et 3 essais en Botanique et Physiologie
    Quand l'administrateur valide uniquement "Botanique" et confirme sa décision
    Alors l'utilisateur reçoit le rôle "ROLE_TUTEUR" limité à la matière "Botanique"
    Et le fichier justificatif est physiquement supprimé du disque (unlink)
    Et une entrée horodatée de preuve de purge est écrite dans "JournalAudit" (MongoDB)