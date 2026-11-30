-- MedScope — Script DDL MySQL 8.0 (3e Forme Normale)
-- Moteur : InnoDB | Encodage : utf8mb4_unicode_ci
-- Règles couvertes : RG-01 à RG-14

SET NAMES utf8mb4;
SET time_zone = '+00:00';

CREATE DATABASE IF NOT EXISTS `medscope`
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE `medscope`;

-- 1. COMPTES & QUALIFICATION TUTEUR

CREATE TABLE `utilisateur` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `email` VARCHAR(180) NOT NULL,
  `pseudo` VARCHAR(50) NOT NULL,
  `mot_de_passe_hash` VARCHAR(255) NOT NULL,
  `roles` JSON NOT NULL,
  `nom` VARCHAR(100) NOT NULL,
  `prenom` VARCHAR(100) NOT NULL,
  `est_verifie` TINYINT(1) NOT NULL DEFAULT 0,
  `jeton_verification` VARCHAR(100) NULL,
  `jeton_expire_le` DATETIME NULL,
  `est_anonymise` TINYINT(1) NOT NULL DEFAULT 0,
  `cree_le` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `modifie_le` DATETIME NULL ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_utilisateur_email` (`email`),
  UNIQUE KEY `uk_utilisateur_pseudo` (`pseudo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. CATALOGUE PÉDAGOGIQUE

CREATE TABLE `matiere` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `nom` VARCHAR(120) NOT NULL,
  `slug` VARCHAR(140) NOT NULL,
  `strategie_notation` ENUM('QCM_PENALITE', 'QCM_SANS_PENALITE', 'ENTRAINEMENT_GUIDE') NOT NULL,
  `description` TEXT NULL,
  `est_active` TINYINT(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_matiere_nom` (`nom`),
  UNIQUE KEY `uk_matiere_slug` (`slug`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `chapitre` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `matiere_id` BIGINT UNSIGNED NOT NULL,
  `titre` VARCHAR(180) NOT NULL,
  `ordre` SMALLINT UNSIGNED NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_chapitre_matiere_ordre` (`matiere_id`, `ordre`),
  CONSTRAINT `fk_chapitre_matiere`
    FOREIGN KEY (`matiere_id`) REFERENCES `matiere` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 1 (SUITE). CANDIDATURES & HABILITATIONS TUTEURS

CREATE TABLE `candidature_tuteur` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `utilisateur_id` BIGINT UNSIGNED NOT NULL,
  `traitee_par_id` BIGINT UNSIGNED NULL,
  `statut` ENUM('EN_ATTENTE', 'APPROUVEE', 'REJETEE') NOT NULL DEFAULT 'EN_ATTENTE',
  `chemin_justificatif` VARCHAR(255) NULL,
  `commentaire_admin` TEXT NULL,
  `cree_le` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `traitee_le` DATETIME NULL,
  PRIMARY KEY (`id`),
  KEY `idx_candidature_statut` (`statut`, `cree_le`),
  CONSTRAINT `fk_candidature_utilisateur`
    FOREIGN KEY (`utilisateur_id`) REFERENCES `utilisateur` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_candidature_admin`
    FOREIGN KEY (`traitee_par_id`) REFERENCES `utilisateur` (`id`)
    ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `candidature_matiere` (
  `candidature_id` BIGINT UNSIGNED NOT NULL,
  `matiere_id` BIGINT UNSIGNED NOT NULL,
  `est_validee` TINYINT(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (`candidature_id`, `matiere_id`),
  CONSTRAINT `fk_cand_mat_candidature`
    FOREIGN KEY (`candidature_id`) REFERENCES `candidature_tuteur` (`id`)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_cand_mat_matiere`
    FOREIGN KEY (`matiere_id`) REFERENCES `matiere` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `contenu_essai` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `candidature_id` BIGINT UNSIGNED NOT NULL,
  `matiere_id` BIGINT UNSIGNED NOT NULL,
  `type_essai` ENUM('FICHE', 'QCM', 'REDACTIONNEL') NOT NULL,
  `titre` VARCHAR(200) NOT NULL,
  `corps_markdown` MEDIUMTEXT NOT NULL,
  `source` VARCHAR(255) NOT NULL,
  `annee_universitaire` VARCHAR(20) NOT NULL,
  PRIMARY KEY (`id`),
  CONSTRAINT `fk_essai_candidature`
    FOREIGN KEY (`candidature_id`) REFERENCES `candidature_tuteur` (`id`)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_essai_matiere`
    FOREIGN KEY (`matiere_id`) REFERENCES `matiere` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `habilitation_tuteur` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `utilisateur_id` BIGINT UNSIGNED NOT NULL,
  `matiere_id` BIGINT UNSIGNED NOT NULL,
  `validee_par_id` BIGINT UNSIGNED NOT NULL,
  `validee_le` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `revoquee_le` DATETIME NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_habilitation_tuteur_matiere` (`utilisateur_id`, `matiere_id`),
  CONSTRAINT `fk_habilitation_tuteur`
    FOREIGN KEY (`utilisateur_id`) REFERENCES `utilisateur` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_habilitation_matiere`
    FOREIGN KEY (`matiere_id`) REFERENCES `matiere` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_habilitation_admin`
    FOREIGN KEY (`validee_par_id`) REFERENCES `utilisateur` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. CONTENUS SOURCÉS (HÉRITAGE JOINED)

CREATE TABLE `contenu` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `chapitre_id` BIGINT UNSIGNED NOT NULL,
  `auteur_id` BIGINT UNSIGNED NOT NULL,
  `type_contenu` ENUM('FICHE', 'QUESTION') NOT NULL,
  `source` VARCHAR(255) NOT NULL,
  `annee_universitaire` VARCHAR(20) NOT NULL,
  `statut` ENUM('PUBLIE', 'EN_REVISION', 'ARCHIVE') NOT NULL DEFAULT 'PUBLIE',
  `est_a_verifier` TINYINT(1) NOT NULL DEFAULT 0,
  `version` INT UNSIGNED NOT NULL DEFAULT 1,
  `cree_le` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `modifie_le` DATETIME NULL ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_contenu_catalogue` (`chapitre_id`, `statut`, `type_contenu`),
  CONSTRAINT `fk_contenu_chapitre`
    FOREIGN KEY (`chapitre_id`) REFERENCES `chapitre` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_contenu_auteur`
    FOREIGN KEY (`auteur_id`) REFERENCES `utilisateur` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `fiche` (
  `id` BIGINT UNSIGNED NOT NULL,
  `type_fiche` ENUM('SYNTHESE', 'SCHEMA_REFERENCE', 'ERRATUM') NOT NULL,
  `titre` VARCHAR(200) NOT NULL,
  `corps_markdown` MEDIUMTEXT NOT NULL,
  `chemin_image_webp` VARCHAR(255) NULL,
  `criteres_auto_eval` JSON NULL,
  PRIMARY KEY (`id`),
  CONSTRAINT `fk_fiche_contenu`
    FOREIGN KEY (`id`) REFERENCES `contenu` (`id`)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `question` (
  `id` BIGINT UNSIGNED NOT NULL,
  `type_question` ENUM('QCU', 'QCM', 'REDACTIONNEL') NOT NULL,
  `enonce_markdown` TEXT NOT NULL,
  `explication_markdown` TEXT NOT NULL,
  `grille_auto_eval` JSON NULL,
  PRIMARY KEY (`id`),
  CONSTRAINT `fk_question_contenu`
    FOREIGN KEY (`id`) REFERENCES `contenu` (`id`)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `proposition` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `question_id` BIGINT UNSIGNED NOT NULL,
  `libelle` TEXT NOT NULL,
  `est_correcte` TINYINT(1) NOT NULL DEFAULT 0,
  `ordre` TINYINT UNSIGNED NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_proposition_question_ordre` (`question_id`, `ordre`),
  CONSTRAINT `fk_proposition_question`
    FOREIGN KEY (`question_id`) REFERENCES `question` (`id`)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


-- 4. ENTRAÎNEMENT SM-2 & MODÉRATION

CREATE TABLE `progression_sm2` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `utilisateur_id` BIGINT UNSIGNED NOT NULL,
  `contenu_id` BIGINT UNSIGNED NOT NULL,
  `repetitions` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  `facteur_facilite` DECIMAL(4,2) NOT NULL DEFAULT 2.50,
  `intervalle_jours` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  `derniere_qualite` TINYINT UNSIGNED NOT NULL,
  `prochaine_revision_le` DATE NOT NULL,
  `modifie_le` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_sm2_utilisateur_contenu` (`utilisateur_id`, `contenu_id`),
  KEY `idx_sm2_file_revision` (`utilisateur_id`, `prochaine_revision_le`),
  CONSTRAINT `chk_sm2_facteur_facilite` CHECK (`facteur_facilite` >= 1.30),
  CONSTRAINT `chk_sm2_qualite` CHECK (`derniere_qualite` <= 5),
  CONSTRAINT `fk_sm2_utilisateur`
    FOREIGN KEY (`utilisateur_id`) REFERENCES `utilisateur` (`id`)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_sm2_contenu`
    FOREIGN KEY (`contenu_id`) REFERENCES `contenu` (`id`)
    ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `signalement` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `contenu_id` BIGINT UNSIGNED NOT NULL,
  `auteur_id` BIGINT UNSIGNED NOT NULL,
  `traite_par_id` BIGINT UNSIGNED NULL,
  `motif` ENUM('ERREUR_SCIENTIFIQUE', 'DIVERGENCE_COURS', 'SCHEMA_COULEURS', 'COQUILLE') NOT NULL,
  `justification` TEXT NOT NULL,
  `statut` ENUM('OUVERT', 'TRAITE', 'REJETE') NOT NULL DEFAULT 'OUVERT',
  `cree_le` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `traite_le` DATETIME NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_signalement_contenu_auteur` (`contenu_id`, `auteur_id`),
  KEY `idx_signalement_moderation` (`statut`, `cree_le`),
  CONSTRAINT `fk_signalement_contenu`
    FOREIGN KEY (`contenu_id`) REFERENCES `contenu` (`id`)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_signalement_auteur`
    FOREIGN KEY (`auteur_id`) REFERENCES `utilisateur` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_signalement_modérateur`
    FOREIGN KEY (`traite_par_id`) REFERENCES `utilisateur` (`id`)
    ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 5. EXAMENS BLANCS & COPIES FIGÉES

CREATE TABLE `examen_blanc` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `matiere_id` BIGINT UNSIGNED NOT NULL,
  `auteur_id` BIGINT UNSIGNED NOT NULL,
  `titre` VARCHAR(200) NOT NULL,
  `nb_questions` TINYINT UNSIGNED NOT NULL,
  `duree_minutes` SMALLINT UNSIGNED NOT NULL,
  `statut` ENUM('BROUILLON', 'PUBLIE', 'CLOTURE') NOT NULL DEFAULT 'BROUILLON',
  `cree_le` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `publie_le` DATETIME NULL,
  PRIMARY KEY (`id`),
  KEY `idx_examen_matiere_statut` (`matiere_id`, `statut`),
  CONSTRAINT `chk_examen_nb_questions` CHECK (`nb_questions` IN (20, 40)),
  CONSTRAINT `fk_examen_matiere`
    FOREIGN KEY (`matiere_id`) REFERENCES `matiere` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_examen_auteur`
    FOREIGN KEY (`auteur_id`) REFERENCES `utilisateur` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `examen_question` (
  `examen_id` BIGINT UNSIGNED NOT NULL,
  `question_id` BIGINT UNSIGNED NOT NULL,
  `ordre` TINYINT UNSIGNED NOT NULL,
  PRIMARY KEY (`examen_id`, `question_id`),
  UNIQUE KEY `uk_examen_question_ordre` (`examen_id`, `ordre`),
  CONSTRAINT `fk_exam_q_examen`
    FOREIGN KEY (`examen_id`) REFERENCES `examen_blanc` (`id`)
    ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_exam_q_question`
    FOREIGN KEY (`question_id`) REFERENCES `question` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE `tentative_examen` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `examen_id` BIGINT UNSIGNED NOT NULL,
  `etudiant_id` BIGINT UNSIGNED NOT NULL,
  `score_brut` DECIMAL(5,2) NOT NULL,
  `note_finale` DECIMAL(4,2) NOT NULL,
  `snapshot_copie` JSON NOT NULL,
  `debut_le` DATETIME NOT NULL,
  `soumise_le` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_tentative_examen_etudiant` (`examen_id`, `etudiant_id`),
  CONSTRAINT `chk_tentative_note_finale` CHECK (`note_finale` BETWEEN 0.00 AND 20.00),
  CONSTRAINT `fk_tentative_examen`
    FOREIGN KEY (`examen_id`) REFERENCES `examen_blanc` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_tentative_etudiant`
    FOREIGN KEY (`etudiant_id`) REFERENCES `utilisateur` (`id`)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;