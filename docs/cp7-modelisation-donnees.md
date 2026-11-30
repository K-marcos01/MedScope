# CP7 — Modélisation et Architecture des Données (MedScope)

**Projet :** MedScope — Plateforme de révision et d'entraînement aux examens blancs (Tronc commun Sciences de la Santé)  
**Branche GitFlow :** `feature/cp7-modelisation-donnees`  
**SGBD Relationnel :** MySQL 8.0 (Moteur `InnoDB`, encodage `utf8mb4_unicode_ci`)  
**SGBD NoSQL :** MongoDB 7.0 (Persistance polyglotte & index TTL)  
**Schéma associé :** [`docs/uml/mld-mysql.puml`](uml/mld-mysql.puml)

---

## 1. Architecture de Persistance Polyglotte

MedScope repose sur une architecture hybride (**MySQL 8.0 + MongoDB 7.0**) afin d'aligner chaque catégorie de données avec le moteur offrant les meilleures garanties de cohérence, de performance et de conformité RGPD :

| Critère | MySQL 8.0 (`InnoDB`) | MongoDB 7.0 |
| :--- | :--- | :--- |
| **Nature des données** | Données structurées, référentielles, transactionnelles et académiques | États de session temporaires à forte fréquence d'écriture et journaux d'audit |
| **Garanties** | Propriétés **ACID**, intégrité référentielle stricte (`FK`), clés uniques composées (`UK`) | Schéma documentaire flexible, écritures atomiques au niveau document, expiration automatique (**TTL**) |
| **Entités / Collections** | 16 tables normalisées en **3FN** (comptes, habilitations, catalogue, contenus, SM-2, examens) | 2 collections (`session_examen`, `journal_audit`) |
| **Règles couvertes** | `RG-01` à `RG-14` | `RG-11`, `RG-12`, `RG-13`, `RG-14` |

---

## 2. Choix Structurants du Modèle Relationnel (3FN)

### 2.1. Stratégie d'héritage `JOINED` (`contenu` → `fiche` / `question`)
Les fiches de révision (`fiche`) et les questions d'entraînement/examen (`question`) partagent un cycle de vie et des obligations académiques identiques. Le modèle applique une stratégie d'héritage par jointure de tables (**Doctrine `InheritanceType("JOINED")`**) :
* La table mère **`contenu`** centralise les métadonnées communes : rattachement au `chapitre`, `auteur_id`, traçabilité obligatoire (`source`, `annee_universitaire` — **`RG-02`**), cycle de publication (`statut`), alerte qualité (`est_a_verifier` — **`RG-10`**) et compteur de verrouillage optimiste (`version`).
* Les tables filles **`fiche`** et **`question`** partagent exactement la même clé primaire (`id`) que leur enregistrement parent dans `contenu` (`PK` + `FK`).
* **Bénéfice architectural :** les tables `progression_sm2` et `signalement` référencent une clé étrangère unique (`contenu_id`), garantissant l'intégrité référentielle sans duplication de tables ni clés polymorphes non contraintes.

### 2.2. Application matérielle des règles métier par contraintes SGBD
Plutôt que de reposer uniquement sur la validation applicative PHP/Symfony, les règles critiques sont verrouillées directement par le moteur MySQL :
* **Unicité d'un signalement par utilisateur et par contenu (`RG-10`) :** contrainte unique composée `UK_signalement_contenu_auteur (contenu_id, auteur_id)` sur `signalement`.
* **Tentative unique par étudiant sur un examen blanc (`RG-11`) :** contrainte unique composée `UK_tentative_examen_etudiant (examen_id, etudiant_id)` sur `tentative_examen`.
* **Unicité de la progression SM-2 (`RG-06`) :** contrainte unique composée `UK_sm2_utilisateur_contenu (utilisateur_id, contenu_id)` sur `progression_sm2`.
* **Non-chevauchement des habilitations tuteurs (`RG-08`, `RG-09`) :** contrainte unique composée `UK_habilitation_tuteur_matiere (utilisateur_id, matiere_id)` sur `habilitation_tuteur`.
* **Ordonnancement déterministe :** contraintes uniques composées `(matiere_id, ordre)` sur `chapitre` et `(examen_id, ordre)` sur `examen_question`.

### 2.3. Verrouillage optimiste et immutabilité des copies
* **Concurrence d'édition (`version`) :** la colonne `version INT UNSIGNED DEFAULT 1` sur `contenu` implémente un verrou optimiste (`@ORM\Version`). Si deux tuteurs éditent simultanément un contenu signalé, la seconde transaction est rejetée proprement sans écrasement silencieux.
* **Immutabilité des examens corrigés (`RG-12`) :** la colonne `snapshot_copie JSON` de `tentative_examen` fige au moment de la soumission l'énoncé exact des questions, l'ordre des propositions, les réponses cochées par l'étudiant et le barème appliqué. Toute modification ultérieure d'une question par un tuteur n'altère jamais les notes ni les corrections historiques.

### 2.4. Stratégie d'indexation ciblée
En complément des index créés automatiquement sur les clés primaires (`PK`), uniques (`UK`) et étrangères (`FK`), des index composites sont définis pour les requêtes critiques :
* `IDX_sm2_file_revision (utilisateur_id, prochaine_revision_le)` sur `progression_sm2` : extrait instantanément les cartes dues du jour pour la file de révision espacée (`RG-06`).
* `IDX_contenu_catalogue (chapitre_id, statut, type_contenu)` sur `contenu` : accélère l'affichage filtré des ressources publiées par chapitre.
* `IDX_signalement_moderation (statut, cree_le)` sur `signalement` : alimente la file de modération prioritaire des tuteurs et administrateurs (`RG-10`).

---

## 3. Dictionnaire de Données Relationnel (MySQL 8.0)

### Domaine 1 — Comptes & Qualification Tuteur

#### Table `utilisateur`
Stocke l'ensemble des comptes de la plateforme (étudiants, tuteurs habilités, administrateurs).

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | — | Identifiant unique de l'utilisateur |
| `email` | `VARCHAR(180)` | `NOT NULL`, `UK` | `RG-01` | Adresse email universitaire ou personnelle (identifiant de connexion) |
| `pseudo` | `VARCHAR(50)` | `NOT NULL`, `UK` | `RG-01` | Pseudonyme affiché publiquement (auteurs, signalements) |
| `mot_de_passe_hash` | `VARCHAR(255)` | `NOT NULL` | `RG-14` | Empreinte cryptographique du mot de passe (algorithme Argon2id) |
| `roles` | `JSON` | `NOT NULL` | `RG-08` | Tableau JSON des rôles Symfony (`ROLE_ETUDIANT`, `ROLE_TUTEUR`, `ROLE_ADMIN`) |
| `nom` | `VARCHAR(100)` | `NOT NULL` | `RG-13` | Nom de famille (remplacé par `"Utilisateur"` lors de l'anonymisation) |
| `prenom` | `VARCHAR(100)` | `NOT NULL` | `RG-13` | Prénom (remplacé par `"Anonymisé"` lors de l'anonymisation) |
| `est_verifie` | `TINYINT(1)` | `NOT NULL`, `DEFAULT 0` | `RG-01` | `1` si l'adresse email a été confirmée via le jeton d'activation |
| `jeton_verification` | `VARCHAR(100)` | `NULL` | `RG-01` | Jeton aléatoire à usage unique envoyé par email à l'inscription |
| `jeton_expire_le` | `DATETIME` | `NULL` | `RG-01` | Date limite de validité du jeton d'activation (24 heures) |
| `est_anonymise` | `TINYINT(1)` | `NOT NULL`, `DEFAULT 0` | `RG-13` | `1` si le compte a exercé son droit à l'effacement RGPD |
| `cree_le` | `DATETIME` | `NOT NULL` | — | Horodatage UTC de création du compte |
| `modifie_le` | `DATETIME` | `NULL` | — | Horodatage UTC de dernière mise à jour du profil |

#### Table `candidature_tuteur`
Gère les dossiers de candidature déposés par les étudiants souhaitant devenir tuteurs (**Mécanisme A**).

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | `RG-07` | Identifiant unique du dossier de candidature |
| `utilisateur_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `utilisateur(id)` | `RG-07` | Étudiant candidat |
| `traitee_par_id` | `BIGINT UNSIGNED` | `NULL`, `FK` → `utilisateur(id)` | `RG-08` | Administrateur ayant instruit le dossier |
| `statut` | `ENUM('EN_ATTENTE','APPROUVEE','REJETEE')` | `NOT NULL`, `DEFAULT 'EN_ATTENTE'` | `RG-07` | État d'avancement du dossier |
| `chemin_justificatif` | `VARCHAR(255)` | `NULL` | `RG-07` | Chemin privé sécurisé (hors `public/`) du relevé de notes / certificat de scolarité |
| `commentaire_admin` | `TEXT` | `NULL` | `RG-07` | Motif de décision ou retour pédagogique de l'administrateur |
| `cree_le` | `DATETIME` | `NOT NULL` | — | Date de soumission de la candidature |
| `traitee_le` | `DATETIME` | `NULL` | — | Date de décision administrative |

#### Table `candidature_matiere`
Table d'association (*N-N*) entre une candidature et les 1 à 3 matières demandées par le candidat.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `candidature_id` | `BIGINT UNSIGNED` | `PK`, `FK` → `candidature_tuteur(id)` | `RG-07` | Référence du dossier de candidature |
| `matiere_id` | `BIGINT UNSIGNED` | `PK`, `FK` → `matiere(id)` | `RG-07` | Matière visée par le candidat |
| `est_validee` | `TINYINT(1)` | `NOT NULL`, `DEFAULT 0` | `RG-08` | `1` si l'administrateur accorde l'habilitation sur cette matière précise |

#### Table `contenu_essai`
Stocke les 3 productions pédagogiques d'essai exigées lors du dépôt d'une candidature tuteur (`RG-07`).

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | `RG-07` | Identifiant unique de la production d'essai |
| `candidature_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `candidature_tuteur(id)` | `RG-07` | Candidature de rattachement |
| `matiere_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `matiere(id)` | `RG-07` | Matière couverte par l'essai |
| `type_essai` | `ENUM('FICHE','QCM','REDACTIONNEL')` | `NOT NULL` | `RG-07` | Format imposé pour chacun des 3 essais |
| `titre` | `VARCHAR(200)` | `NOT NULL` | `RG-07` | Titre ou intitulé court de l'essai |
| `corps_markdown` | `MEDIUMTEXT` | `NOT NULL` | `RG-07` | Contenu pédagogique rédigé en Markdown |
| `source` | `VARCHAR(255)` | `NOT NULL` | `RG-02` | Référence bibliographique ou cours magistral cité |
| `annee_universitaire` | `VARCHAR(20)` | `NOT NULL` | `RG-02` | Année universitaire de référence (ex. `"2025-2026"`) |

#### Table `habilitation_tuteur`
Matérialise le périmètre d'action exact d'un tuteur par matière, interrogé par les *Security Voters* Symfony.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | `RG-09` | Identifiant unique de l'habilitation |
| `utilisateur_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `utilisateur(id)`, `UK1` | `RG-09` | Tuteur habilité |
| `matiere_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `matiere(id)`, `UK1` | `RG-09` | Matière autorisée en création/édition/modération |
| `validee_par_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `utilisateur(id)` | `RG-08` | Administrateur ayant accordé l'habilitation |
| `validee_le` | `DATETIME` | `NOT NULL` | `RG-08` | Date d'activation de l'habilitation |
| `revoquee_le` | `DATETIME` | `NULL` | `RG-08` | Date de révocation éventuelle (habilitation inactive si non nulle) |

---

### Domaine 2 — Catalogue Pédagogique

#### Table `matiere`
Référentiel des matières du tronc commun Sciences de la Santé et de leur barème officiel.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | — | Identifiant unique de la matière |
| `nom` | `VARCHAR(120)` | `NOT NULL`, `UK` | — | Intitulé officiel de la matière (ex. `"Biologie cellulaire"`) |
| `slug` | `VARCHAR(140)` | `NOT NULL`, `UK` | — | Identifiant URL normalisé (ex. `"biologie-cellulaire"`) |
| `strategie_notation` | `ENUM('QCM_PENALITE','QCM_SANS_PENALITE','ENTRAINEMENT_GUIDE')` | `NOT NULL` | `RG-03` | Règle de calcul appliquée aux examens blancs de cette matière |
| `description` | `TEXT` | `NULL` | — | Présentation du programme et des modalités d'épreuve |
| `est_active` | `TINYINT(1)` | `NOT NULL`, `DEFAULT 1` | — | Permet de masquer une matière archivée sans supprimer ses données |

#### Table `chapitre`
Subdivision ordonnée du programme d'une matière.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | — | Identifiant unique du chapitre |
| `matiere_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `matiere(id)`, `UK1` | — | Matière parente |
| `titre` | `VARCHAR(180)` | `NOT NULL` | — | Intitulé du chapitre |
| `ordre` | `SMALLINT UNSIGNED` | `NOT NULL`, `UK1` | — | Position d'affichage dans le programme (`1, 2, 3...`) |

---

### Domaine 3 — Contenus Sourcés (Héritage `JOINED`)

#### Table `contenu` *(Table mère)*
Factorise la traçabilité académique, le cycle de vie et le verrouillage optimiste de toutes les ressources pédagogiques.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | — | Identifiant unique partagé avec `fiche` ou `question` |
| `chapitre_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `chapitre(id)` | — | Chapitre de rattachement |
| `auteur_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `utilisateur(id)` | `RG-09` | Tuteur ou administrateur créateur du contenu |
| `type_contenu` | `ENUM('FICHE','QUESTION')` | `NOT NULL` | — | Discriminant Doctrine pour la résolution de l'héritage `JOINED` |
| `source` | `VARCHAR(255)` | `NOT NULL` | `RG-02` | Référence obligatoire (ex. `"CM Pr. Dupont — Cours n°4"`) |
| `annee_universitaire` | `VARCHAR(20)` | `NOT NULL` | `RG-02` | Année universitaire du cours source (ex. `"2025-2026"`) |
| `statut` | `ENUM('PUBLIE','EN_REVISION','ARCHIVE')` | `NOT NULL`, `DEFAULT 'PUBLIE'` | `RG-10` | État de visibilité auprès des étudiants |
| `est_a_verifier` | `TINYINT(1)` | `NOT NULL`, `DEFAULT 0` | `RG-10` | Passe à `1` dès qu'un signalement est ouvert sur ce contenu |
| `version` | `INT UNSIGNED` | `NOT NULL`, `DEFAULT 1` | — | Numéro de version incrémenté à chaque édition (verrou optimiste) |
| `cree_le` | `DATETIME` | `NOT NULL` | — | Horodatage UTC de création |
| `modifie_le` | `DATETIME` | `NULL` | — | Horodatage UTC de dernière modification |

#### Table `fiche` *(Table fille de `contenu`)*
Spécialisation des contenus de type fiche de synthèse, schéma de référence ou erratum de cours.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `FK` → `contenu(id)` | — | Clé primaire partagée avec la table mère `contenu` |
| `type_fiche` | `ENUM('SYNTHESE','SCHEMA_REFERENCE','ERRATUM')` | `NOT NULL` | `RG-04` | Catégorie de fiche pédagogique |
| `titre` | `VARCHAR(200)` | `NOT NULL` | — | Titre de la fiche |
| `corps_markdown` | `MEDIUMTEXT` | `NOT NULL` | — | Contenu structuré en Markdown (assaini côté serveur avant rendu) |
| `chemin_image_webp` | `VARCHAR(255)` | `NULL` | `RG-04` | Chemin vers le schéma optimisé au format WebP |
| `criteres_auto_eval` | `JSON` | `NULL` | `RG-04` | Liste des points clés à restituer (schéma de référence) pour l'auto-évaluation SM-2 |

#### Table `question` *(Table fille de `contenu`)*
Spécialisation des contenus évaluables (QCU, QCM à réponses multiples ou question rédactionnelle guidée).

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `FK` → `contenu(id)` | — | Clé primaire partagée avec la table mère `contenu` |
| `type_question` | `ENUM('QCU','QCM','REDACTIONNEL')` | `NOT NULL` | `RG-03` | Modalité d'évaluation de la question |
| `enonce_markdown` | `TEXT` | `NOT NULL` | — | Énoncé de la question (peut inclure un cas clinique court) |
| `explication_markdown` | `TEXT` | `NOT NULL` | — | Correction détaillée affichée après réponse |
| `grille_auto_eval` | `JSON` | `NULL` | `RG-05` | Liste ordonnée des critères attendus (mots-clés / notions) pour le mode rédactionnel guidé |

#### Table `proposition`
Items de réponse associés aux questions de type `QCU` et `QCM` (typiquement 5 propositions A à E).

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | — | Identifiant unique de la proposition |
| `question_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `question(id)` | — | Question parente |
| `libelle` | `TEXT` | `NOT NULL` | — | Texte de l'item proposé |
| `est_correcte` | `TINYINT(1)` | `NOT NULL`, `DEFAULT 0` | `RG-03` | `1` si l'item est vrai, `0` sinon |
| `ordre` | `TINYINT UNSIGNED` | `NOT NULL` | — | Position d'affichage (`1` à `5`) |

---

### Domaine 4 — Entraînement SM-2 & Modération

#### Table `progression_sm2`
Suit la courbe d'oubli individuelle d'un étudiant sur chaque contenu révisé selon l'algorithme **SuperMemo-2 (SM-2)**.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | `RG-06` | Identifiant unique de l'état de mémorisation |
| `utilisateur_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `utilisateur(id)`, `UK1` | `RG-06` | Étudiant concerné |
| `contenu_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `contenu(id)`, `UK1` | `RG-06` | Fiche ou question évaluée |
| `repetitions` | `SMALLINT UNSIGNED` | `NOT NULL`, `DEFAULT 0` | `RG-06` | Nombre de rappels réussis consécutifs ($n$) |
| `facteur_facilite` | `DECIMAL(4,2)` | `NOT NULL`, `DEFAULT 2.50` | `RG-06` | Coefficient de facilité ($EF \ge 1.30$) |
| `intervalle_jours` | `SMALLINT UNSIGNED` | `NOT NULL`, `DEFAULT 0` | `RG-06` | Intervalle calculé avant la prochaine révision ($I$ en jours) |
| `derniere_qualite` | `TINYINT UNSIGNED` | `NOT NULL` | `RG-06` | Note de qualité de rappel attribuée lors de la dernière session (`0` à `5`) |
| `prochaine_revision_le` | `DATE` | `NOT NULL` | `RG-06` | Date programmée de prochaine apparition dans la file du jour |
| `modifie_le` | `DATETIME` | `NOT NULL` | `RG-06` | Horodatage de la dernière révision |

#### Table `signalement`
Enregistre les remontées d'erreurs ou de divergences soumises par les étudiants sur un contenu publié.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | `RG-10` | Identifiant unique du signalement |
| `contenu_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `contenu(id)`, `UK1` | `RG-10` | Contenu signalé |
| `auteur_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `utilisateur(id)`, `UK1` | `RG-10` | Étudiant ayant émis le signalement (1 seul par contenu) |
| `traite_par_id` | `BIGINT UNSIGNED` | `NULL`, `FK` → `utilisateur(id)` | `RG-10` | Tuteur habilité ou administrateur ayant traité le ticket |
| `motif` | `ENUM('ERREUR_SCIENTIFIQUE','DIVERGENCE_COURS','SCHEMA_COULEURS','COQUILLE')` | `NOT NULL` | `RG-10` | Catégorie normalisée de l'anomalie |
| `justification` | `TEXT` | `NOT NULL` | `RG-10` | Argumentaire détaillé de l'étudiant |
| `statut` | `ENUM('OUVERT','TRAITE','REJETE')` | `NOT NULL`, `DEFAULT 'OUVERT'` | `RG-10` | État de traitement du signalement |
| `cree_le` | `DATETIME` | `NOT NULL` | — | Date de création du signalement |
| `traite_le` | `DATETIME` | `NULL` | — | Date de clôture du signalement |

---

### Domaine 5 — Examens Blancs & Copies Figées

#### Table `examen_blanc`
Définit un sujet d'examen blanc chronométré assemblé par un tuteur ou un administrateur.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | `RG-11` | Identifiant unique de l'examen blanc |
| `matiere_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `matiere(id)` | `RG-03` | Matière évaluée (détermine la stratégie de notation) |
| `auteur_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `utilisateur(id)` | `RG-09` | Tuteur ou administrateur ayant assemblé le sujet |
| `titre` | `VARCHAR(200)` | `NOT NULL` | — | Intitulé de l'épreuve (ex. `"Examen Blanc n°1 — Octobre"`) |
| `nb_questions` | `TINYINT UNSIGNED` | `NOT NULL` | `RG-11` | Nombre calibré de questions (`20` ou `40`) |
| `duree_minutes` | `SMALLINT UNSIGNED` | `NOT NULL` | `RG-11` | Durée officielle du chronomètre en minutes |
| `statut` | `ENUM('BROUILLON','PUBLIE','CLOTURE')` | `NOT NULL`, `DEFAULT 'BROUILLON'` | `RG-11` | Cycle de vie de l'épreuve |
| `cree_le` | `DATETIME` | `NOT NULL` | — | Date de création du brouillon |
| `publie_le` | `DATETIME` | `NULL` | — | Date de mise à disposition aux étudiants |

#### Table `examen_question`
Table d'association (*N-N*) ordonnant les questions sélectionnées pour un examen blanc.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `examen_id` | `BIGINT UNSIGNED` | `PK`, `FK` → `examen_blanc(id)` | `RG-11` | Examen blanc concerné |
| `question_id` | `BIGINT UNSIGNED` | `PK`, `FK` → `question(id)` | `RG-11` | Question sélectionnée dans la banque |
| `ordre` | `TINYINT UNSIGNED` | `NOT NULL`, `UK1` | `RG-11` | Numéro de la question dans le sujet (`1` à `nb_questions`) |

#### Table `tentative_examen`
Enregistre la copie définitive soumise par un étudiant et son score officiel.

| Colonne | Type SQL | Contraintes | Règle | Description |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGINT UNSIGNED` | `PK`, `AUTO_INCREMENT` | `RG-11` | Identifiant unique de la copie |
| `examen_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `examen_blanc(id)`, `UK1` | `RG-11` | Examen blanc passé |
| `etudiant_id` | `BIGINT UNSIGNED` | `NOT NULL`, `FK` → `utilisateur(id)`, `UK1` | `RG-11` | Étudiant ayant composé (une seule tentative autorisée) |
| `score_brut` | `DECIMAL(5,2)` | `NOT NULL` | `RG-03` | Score algébrique avant plancher (peut être négatif avec pénalités) |
| `note_finale` | `DECIMAL(4,2)` | `NOT NULL` | `RG-03` | Note ramenée sur `20.00`, bornée dans l'intervalle `[0.00 ; 20.00]` |
| `snapshot_copie` | `JSON` | `NOT NULL` | `RG-12` | Copie complète figée (énoncés, choix, réponses étudiant, points par question) |
| `debut_le` | `DATETIME` | `NOT NULL` | `RG-11` | Horodatage serveur de démarrage du chronomètre |
| `soumise_le` | `DATETIME` | `NOT NULL` | `RG-11` | Horodatage serveur de clôture et de notation |

---

## 4. Modélisation Documentaire NoSQL (MongoDB 7.0)

### 4.1. Collection `session_examen` (Persistance de session temps réel)
* **Rôle :** Sauvegarder de manière asynchrone (`PATCH` léger) les réponses d'un étudiant pendant le déroulement d'un examen blanc. En cas de fermeture d'onglet, de rafraîchissement ou de micro-coupure réseau, l'étudiant reprend son épreuve exactement où il s'était arrêté avec le temps restant calculé côté serveur.
* **Cycle de vie & TTL :** Dès que l'étudiant soumet sa copie (conversion transactionnelle vers la table MySQL `tentative_examen`), le document MongoDB est supprimé. En cas d'abandon sans soumission, l'**index TTL** purge automatiquement le document 2 heures après l'expiration théorique de l'épreuve.

#### Structure d'un document `session_examen`
```json
{
  "_id": ObjectId("674a1f9c8e4b2a001c9d4e11"),
  "examen_id": 14,
  "etudiant_id": 208,
  "statut": "EN_COURS",
  "debut_serveur": ISODate("2026-11-29T14:00:00Z"),
  "fin_theorique": ISODate("2026-11-29T14:40:00Z"),
  "expire_le": ISODate("2026-11-29T16:40:00Z"),
  "reponses": {
    "101": {
      "propositions_cochees": [401, 404],
      "modifie_le": ISODate("2026-11-29T14:03:12Z")
    },
    "102": {
      "propositions_cochees": [408],
      "modifie_le": ISODate("2026-11-29T14:05:44Z")
    }
  },
  "derniere_synchro": ISODate("2026-11-29T14:05:44Z")
}
```

#### Index MongoDB (`session_examen`)
```javascript
// Garantit une seule session active par couple (examen, étudiant)
db.session_examen.createIndex(
  { "examen_id": 1, "etudiant_id": 1 },
  { unique: true, name: "uk_session_examen_etudiant" }
);

// Purge automatique (TTL) des sessions abandonnées
db.session_examen.createIndex(
  { "expire_le": 1 },
  { expireAfterSeconds: 0, name: "ttl_session_examen_expiration" }
);
```

---

### 4.2. Collection `journal_audit` (Traçabilité et sécurité)
* **Rôle :** Conserver un journal d'audit immuable (append-only) des opérations sensibles à forte volumétrie sans alourdir la base relationnelle MySQL :
  * Validation ou rejet d'une candidature tuteur (`RG-07`, `RG-08`).
  * Attribution ou révocation d'une habilitation matière (`RG-09`).
  * Création, modification (avec diff avant/après) ou archivage d'un contenu publié (`RG-02`).
  * Résolution ou rejet d'un signalement étudiant (`RG-10`).
  * Exécution d'une procédure d'anonymisation RGPD (`RG-13`).
* **Cycle de vie & TTL :** Rétention glissante de **365 jours** via un index TTL sur `horodatage`.

#### Structure d'un document `journal_audit`
```json
{
  "_id": ObjectId("674a21048e4b2a001c9d4e99"),
  "action": "SIGNALEMENT_TRAITE",
  "categorie": "MODERATION",
  "acteur": {
    "utilisateur_id": 42,
    "role_principal": "ROLE_TUTEUR",
    "ip_hash": "9f86d081884c7d659a2feaa0c55ad015"
  },
  "cible": {
    "entite": "contenu",
    "entite_id": 317,
    "matiere_slug": "biologie-cellulaire",
    "version_avant": 1,
    "version_apres": 2
  },
  "details": {
    "signalement_id": 89,
    "decision": "TRAITE",
    "note_tuteur": "Correction de la légende mitochondriale selon le CM n°6."
  },
  "horodatage": ISODate("2026-11-29T14:22:10Z")
}
```

#### Index MongoDB (`journal_audit`)
```javascript
// Recherche chronologique par entité ou par acteur
db.journal_audit.createIndex(
  { "cible.entite": 1, "cible.entite_id": 1, "horodatage": -1 },
  { name: "idx_audit_cible_chrono" }
);

db.journal_audit.createIndex(
  { "acteur.utilisateur_id": 1, "horodatage": -1 },
  { name: "idx_audit_acteur_chrono" }
);

// Purge automatique RGPD après 365 jours (31 536 000 secondes)
db.journal_audit.createIndex(
  { "horodatage": 1 },
  { expireAfterSeconds: 31536000, name: "ttl_audit_365j" }
);
```

---

## 5. Synthèse de Conformité RGPD & Sécurité (`RG-13`, `RG-14`)

1. **Minimisation et droit à l'oubli (`RG-13`) :** Lorsqu'un utilisateur demande la suppression de son compte, une procédure transactionnelle anonymise ses données nominatives dans `utilisateur` (`email = "anonyme_<id>@medscope.local"`, `pseudo = "anonyme_<id>"`, `nom = "Utilisateur"`, `prenom = "Anonymisé"`, `est_anonymise = 1`), supprime ses progressions SM-2 personnelles et purge ses sessions actives. Les contenus pédagogiques qu'il a rédigés en tant que tuteur restent publiés sous l'attribution anonyme afin de ne pas casser la continuité pédagogique des autres étudiants.
2. **Confidentialité des justificatifs (`RG-07`, `RG-14`) :** Les relevés de notes déposés lors des candidatures tuteurs sont stockés dans un répertoire non exposé par le serveur web (`var/storage/justificatifs/`), servis uniquement via un contrôleur Symfony protégé par `ROLE_ADMIN`, et supprimés dès la clôture de l'instruction du dossier.
3. **Protection des traces réseau :** Les adresses IP enregistrées dans `journal_audit` sont systématiquement hachées (`SHA-256` avec sel applicatif) avant insertion.