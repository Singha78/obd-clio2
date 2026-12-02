# OBD Clio – diagnostic OBD2 pour Renault Clio 2 (iPhone)

Application iOS (SwiftUI) pour lire **toutes les valeurs OBD2/EOBD** que fournit le calculateur moteur de la
Clio 2, **enregistrer les trajets** (CSV + GPS) et **lire / effacer les codes défauts** avec leur description en français.

## Fonctions

| Onglet | Contenu |
|---|---|
| **Tableau** | Compte-tours et compteur, tuiles personnalisables (température d'eau, charge, papillon, pression d'admission, avance, sondes lambda, corrections de richesse, tension batterie, consommation instantanée/moyenne…), bouton **Enregistrer** |
| **Données** | Toutes les valeurs supportées par le calculateur, en direct, classées par catégorie (fréquence de lecture réglable par appui long) |
| **Défauts** | Témoin moteur, codes mémorisés (mode 03) et en attente (mode 07), ~970 descriptions en français + pistes fréquentes sur Clio 2, arrêt sur image (mode 02), tests de préparation, effacement (mode 04) |
| **Trajets** | Liste des enregistrements, résumé (distance, consommation, vitesse/régime max), graphique de chaque valeur, parcours GPS, partage du CSV |
| **Plus** | Connexion, identification (mode 09), tests embarqués (mode 06), terminal ELM327, journal de communication, réglages, aide |

Spécial Clio 2 :
- protocoles ligne K (ISO 14230-4 KWP2000 init rapide / 5 bauds, ISO 9141-2) avec recherche automatique « KWP d'abord » ;
- optimisation « 1 réponse » de l'ELM327 pour accélérer le relevé sur la ligne K (~8-10 mesures/s) ;
- profils moteurs D7F, D4F, E7J/K7J, K4J, K7M, K4M, F4R (RS), L7X (V6), K9K (1.5 dCi), F9Q, F8Q pour l'estimation de consommation ;
- mode **Démo** : simulateur d'ELM327 + Clio 2 1.2 16V pour essayer l'app sans la voiture.

## Adaptateur OBD compatible iPhone

⚠️ Les adaptateurs ELM327 **Bluetooth « classique »** (Bluetooth 2.0, code d'appairage 1234) **ne fonctionnent pas** avec un iPhone.
Il faut un adaptateur **WiFi** ou **Bluetooth 4.0 / BLE** (ex. Vgate iCar Pro BLE, OBDLink CX, Veepeak OBDCheck BLE+).
Les clones « v2.1 » bas de gamme gèrent souvent mal la ligne K de la Clio 2.

## Installation avec Sideloadly

1. Télécharger **OBDClio.ipa** : page *Releases* du dépôt GitHub (version `latest`) ou artefact de la dernière compilation.
2. Ouvrir **Sideloadly** sur le PC, brancher l'iPhone en USB, glisser `OBDClio.ipa`, saisir son identifiant Apple, cliquer **Start**.
3. Sur l'iPhone : *Réglages > Confidentialité et sécurité > Mode développeur* → activer (iOS 16+), redémarrer.
4. *Réglages > Général > VPN et gestion de l'appareil* → faire confiance au profil de son identifiant Apple.
5. Avec un identifiant Apple gratuit, l'app expire au bout de 7 jours : la réinstaller avec Sideloadly (les trajets sont conservés si on installe par-dessus sans supprimer l'app). En cas de conflit d'identifiant, changer le *Bundle ID* dans les options avancées de Sideloadly.

## Utilisation

1. Brancher l'adaptateur sur la prise OBD (côté conducteur, généralement derrière le cache de la boîte à fusibles), mettre le contact.
2. WiFi : connecter l'iPhone au réseau WiFi de l'adaptateur. BLE : rien à appairer dans les réglages iOS.
3. Dans l'app : *Tableau* → toucher le bandeau de connexion → choisir le type → *Se connecter* (BLE : *Rechercher* puis choisir l'adaptateur).
4. *Enregistrer* pendant que vous roulez. Les CSV sont dans l'onglet *Trajets* et dans l'app **Fichiers > Sur mon iPhone > OBD Clio > Trajets**
   (format Excel français `;` par défaut, une colonne par valeur, plus latitude/longitude/altitude/vitesse GPS).

## Compilation (sans Mac)

L'IPA est compilée par **GitHub Actions** sur un Mac dans le cloud (`.github/workflows/build.yml`) à chaque `push` sur `main` :
1. tests automatiques du cœur OBD (`Tests/CoreTests.swift` : analyse des trames, décodage, codes défauts, scénario complet avec le simulateur) ;
2. génération du projet Xcode avec **XcodeGen** (`project.yml`) ;
3. compilation non signée et création de `OBDClio.ipa` (signée ensuite par Sideloadly) ;
4. publication dans la release `latest`.

Script Windows tout-en-un : `scripts\publier.ps1` (connexion GitHub, création du dépôt, envoi, attente de la compilation, téléchargement de l'IPA).

## Structure

```
OBDClio/Core/        protocole ELM327, analyse des trames, PID, codes défauts, simulateur (Foundation pur, testé en CI)
OBDClio/Connection/  liaisons Bluetooth LE (CoreBluetooth) et WiFi (Network)
OBDClio/Services/    orchestration (OBDManager), réglages, enregistrement CSV, GPS
OBDClio/Views/       écrans SwiftUI
Tests/               tests du cœur
tools/               génération de la table des codes défauts et de l'icône
```

## Limites

- Seules les données **OBD2/EOBD standard** du calculateur moteur sont lues. Les calculateurs ABS, airbag, UCH, etc. et les
  paramètres spécifiques Renault (protocole constructeur) ne sont pas décodés ; le terminal permet d'envoyer des commandes brutes.
- La consommation est une **estimation** (moteurs essence : régime + pression d'admission + température d'air), à calibrer dans les réglages.
  Sur diesel, elle n'est affichée que si le calculateur fournit le débit de carburant.
- Les Clio 2 très anciennes (avant ~2000 en essence, ~2003 en diesel) peuvent ne pas être conformes EOBD.
