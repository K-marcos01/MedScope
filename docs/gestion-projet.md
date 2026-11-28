# Gestion de projet — MedScope

## 1. Méthodologie de pilotage
Le projet est conduit selon une approche **itérative en flux tiré (Kanban)** adaptée au développement en autonomie :
* **Limitation du travail en cours (WIP) :** Maximum **2 tâches simultanées** dans la colonne `In Progress` afin d'éviter la dispersion et de garantir des livrables terminés avant d'en ouvrir de nouveaux.
* **Qualité en continu (*Shift-Left*) :** L'environnement Docker, les analyseurs statiques (`PHPStan`, `PHP-CS-Fixer`), les tests (`PHPUnit`) et la pipeline CI (`GitHub Actions`) sont mis en place dès le socle technique et exécutés sur chaque Pull Request — et non repoussés en fin de projet.
* **Traçabilité CDA :** Chaque incrément fonctionnel est rattaché aux compétences professionnelles du référentiel CDA (CP1 à CP11) et borné au périmètre **MVP v1.0** (les évolutions non critiques sont isolées en **v1.1**).

---

## 2. Outils collaboratifs & Tableau Kanban
* **Gestion de versions & CI/CD :** Git & GitHub (`https://github.com/K-marcos01/MedScope`)
* **Suivi des tâches :** GitHub Projects (`MedScope - Suivi`) structuré en 5 colonnes :
  1. `Backlog` : User Stories priorisées (MVP v1.0 et v1.1).
  2. `Todo` : Tâches prêtes pour l'itération en cours.
  3. `In Progress` *(WIP ≤ 2)* : Tâches en cours de réalisation.
  4. `In Review / CI` : Pull Request ouverte, relecture de code et exécution automatique de la CI.
  5. `Done` : Code fusionné sur `develop` et conforme à la *Definition of Done*.

### Definition of Done (DoD)
Une tâche n'est déplacée dans `Done` que si l'ensemble des critères suivants est satisfait :
* Critères d'acceptation fonctionnels et règles métier (v3.0) validés.
* Contrôles sécurité et conformité respectés (validation DTO, droits d'accès/Voters, protection XSS/CSRF, RGPD / Loi 2019-014).
* Style de code conforme (`PHP-CS-Fixer`) et analyse statique sans erreur (`PHPStan`).
* Tests unitaires et/ou fonctionnels associés écrits et verts (`PHPUnit` / `Playwright` sur les parcours critiques).
* Pipeline CI GitHub Actions au vert et Pull Request fusionnée proprement dans `develop`.

---

## 3. Stratégie de branches (GitFlow)
* `main` : code stable, validé et prêt pour la production / démonstration jury (protégée, fusion par PR uniquement).
* `develop` : branche d'intégration continue des fonctionnalités terminées.
* `feature/*` : développement isolé d'une fonctionnalité ou d'un bloc documentaire (créée depuis `develop`, fusionnée via Pull Request après passage de la CI).
* `release/*` : gel fonctionnel, recette finale et stabilisation d'une version avant fusion sur `main` et `develop`.
* `hotfix/*` : correction urgente d'un bug critique en production (créée depuis `main`, réintégrée dans `main` et `develop`).

---

## 4. Convention de commits (*Conventional Commits*)
Format strict : `<type>(<scope-optionnel>): <description concise à l'impératif/infinitif>`

* `feat:` nouvelle fonctionnalité métier (ex. `feat(sm2): ajout du calcul d'intervalle SM-2`)
* `fix:` correction d'anomalie (ex. `fix(examen): verification serveur de la date limite`)
* `docs:` conception, cahier des charges, UML, documentation (ex. `docs(cp5): ajout matrice RBAC`)
* `chore:` configuration, dépendances, Docker
* `ci:` pipelines GitHub Actions, qualité de code et déploiement
* `test:` ajout ou mise à jour de tests unitaires, fonctionnels ou E2E
* `refactor:` amélioration interne du code sans modification du comportement métier

---

## 5. Feuille de route prévisionnelle (MVP v1.0 — 8 semaines)

| Jalon | Période | Objectifs et livrables clés | Compétences CDA |
| :--- | :--- | :--- | :--- |
| **J1 — Cadrage & Conception** | S1 – S2 | Cahier des charges v3.0, diagrammes UML (cas d'utilisation, séquences, classes), matrice RBAC, maquettes Wireframes/UI, modélisation MySQL (MCD/MLD) & schémas MongoDB. | CP1, CP5, CP7 |
| **J2 — Socle technique & CI** | S3 | Stack Docker (`Nginx`, `PHP 8.3/Symfony 7`, `MySQL 8.0`, `MongoDB 7`), configuration sécurité (sessions stateful, CSRF, Argon2id), pipeline GitHub Actions (`PHPStan`, `PHP-CS-Fixer`, `PHPUnit`). | CP6, CP8, CP11 |
| **J3 — Comptes, RGPD & Catalogue** | S4 | Inscription + validation email, reset mot de passe, export JSON & anonymisation RGPD, CRUD catalogue (matières, barèmes, chapitres) et candidatures tuteurs (upload sécurisé + 3 essais + purge `unlink` + `JournalAudit`). | CP2, CP3, CP6, CP8 |
| **J4 — Contenus sourcés & Entraînement SM-2** | S5 – S6 | Fiches (`SYNTHESE` / `SCHEMA_REFERENCE` / `ERRATUM`), rendu sécurisé Markdown + KaTeX + WebP, CRUD QCU/QCM & questions rédactionnelles, modération anti-sabotage, moteur SM-2 (QCM + grilles d'auto-évaluation). | CP2, CP3, CP6, CP8 |
| **J5 — Examens blancs résilients & Tableaux de bord** | S7 | Moteur de notation *Strategy* (`QCM_PENALITE` / `QCM_SANS_PENALITE`, 20 ou 40 QCM, plancher 0), sauvegarde `localStorage` + `SessionExamen` MongoDB (TTL +24h), snapshot JSON MySQL, classement anonymisé. | CP2, CP3, CP6, CP8, CP9 |
| **J6 — Tests E2E, Sécurité & Recette** | S8 | Suite complète PHPUnit + tests E2E Playwright (parcours examen, candidature/purge, modération), audit OWASP/RGAA/éco-conception, branche `release/v1.0.0`, déploiement et finalisation du dossier projet. | CP9, CP10, CP11 |

---

## 6. Gestion des risques projet

| Risque identifié | Impact | Probabilité | Mesure de prévention / Plan de parade |
| :--- | :---: | :---: | :--- |
| **Dérive fonctionnelle sur les schémas d'Anatomie** (tenter une correction graphique automatique) | Élevé | Moyenne | Périmètre figé dès la v3.0 : schémas WebP de référence + grille d'auto-évaluation guidée (orientation, code couleur, légendes) reliée à SM-2. |
| **Complexité de la double persistance MySQL + MongoDB** | Élevé | Moyenne | Séparation stricte des responsabilités : MySQL pour les données métier ACID, MongoDB uniquement pour `SessionExamen` (brouillons temps réel) et `JournalAudit` (TTL). Environnement reproductible via Docker Compose. |
| **Faille de sécurité (XSS via Markdown/LaTeX ou upload malveillant)** | Critique | Faible | Pipeline strict `Extraction math → Marked.js → DOMPurify → KaTeX (trust: false)`. Upload contrôlé par *magic bytes* (`finfo`), stocké hors `/public`, streamé puis détruit (`unlink`). |
| **Coupure réseau pendant un examen blanc** (contexte mobile Afrique de l'Ouest) | Élevé | Élevée | Persistance immédiate dans `localStorage` + synchro MongoDB + tolérance serveur de 30s + TTL MongoDB à `dateLimite + 24h` + soumission idempotente. |
| **Retard planning en développement solo** | Moyen | Moyenne | Limite WIP à 2 tâches, découpage strict MVP v1.0 vs v1.1 (import CSV/JSON et export PDF reportés en v1.1). |