# Politique de Confidentialité - Dino Game V2

**Dernière mise à jour :** 18 juillet 2026

## 1. Introduction

Bienvenue dans Dino Game V2. Cette politique explique quelles données peuvent être traitées lorsque vous utilisez l’application, notamment via la publicité, les achats intégrés et l’analyse d’usage.

## 2. Informations que nous collectons

### 2.1 Informations stockées localement sur votre appareil
- **Préférences de jeu** : audio, thème, difficulté
- **Progression** : pièces, objets possédés, inventaire de power-ups, scores locaux
- **Achats** : indicateur « supprimer les pubs », pack starter (si acheté)
- **Défi quotidien** : date et nombre de tentatives

### 2.2 Publicités (Google Mobile Ads / AdMob)
Lorsque les publicités sont actives (et si vous n’avez pas acheté « Supprimer les pubs »), Google peut traiter :
- Identifiant publicitaire de l’appareil
- Données techniques (modèle, OS, version de l’app)
- Interactions avec les publicités (impressions, clics)

Des **identifiants de test AdMob** sont utilisés en builds debug. Les builds release Android utilisent les unités de production (bannière, interstitiel, rewarded). Les unités iOS restent en test jusqu’à configuration AdMob iOS.

### 2.3 Achats intégrés
Les achats (packs de pièces, supprimer les pubs, pack starter) sont traités par **Google Play Billing** et/ou **Apple In-App Purchase**. Nous ne recevons pas vos données de carte bancaire. Le magasin peut nous transmettre un reçu / identifiant de produit pour délivrer l’achat.

### 2.4 Analytique
L’application inclut une **facade d’analytique locale** (événements journalisés sur l’appareil / console de debug) pour préparer le suivi DAU / ARPDAU.

**Firebase Analytics est activé** lorsque Firebase démarre correctement (fichier `google-services.json` Android). Peuvent être envoyés à Google Firebase, selon les événements du jeu : ouverture d’app, activité quotidienne (DAU), écrans consultés, impressions / rewarded ads, gains/dépenses de pièces, et achats (identifiant produit). Aucune donnée de carte bancaire n’est envoyée via Analytics.

## 3. Comment nous utilisons ces informations

- Faire fonctionner le jeu et sauvegarder votre progression localement
- Afficher des publicités (sauf si « Supprimer les pubs » est acheté)
- Délivrer les achats intégrés
- Comprendre l’usage (événements agrégés) afin d’améliorer le jeu et l’équilibre économique — **localement pour l’instant**

## 4. Partage des informations

Nous ne vendons pas vos données personnelles.

Selon les fonctionnalités actives, des partenaires techniques peuvent traiter des données :
- **Google Mobile Ads** — publicités
- **Google Play / Apple** — achats intégrés
- **Firebase (Google)** — Analytics (et éventuellement Crashlytics si activé)

## 5. Conservation

- **Données de jeu locales** : tant que l’app est installée (ou jusqu’à réinitialisation)
- **Données publicitaires** : selon les politiques de Google
- **Reçus d’achat** : gérés par les stores

## 6. Vos choix

- Acheter **Supprimer les pubs** pour désactiver les publicités de l’app
- Limiter le suivi publicitaire dans les réglages iOS / Android
- Désinstaller l’application pour supprimer les données locales
- Contacter-nous pour toute question (coordonnées ci-dessous)

## 7. Enfants

Le jeu est un jeu casual. Nous ne collectons pas sciemment d’informations personnelles d’enfants au-delà de ce que les SDKs publicitaires / stores peuvent traiter selon leurs propres politiques. Configurez les contrôles parentaux de l’appareil le cas échéant.

## 8. Modifications

Nous pouvons mettre à jour cette politique. La date en tête de document sera actualisée. Les changements importants liés aux pubs, achats ou analytics seront reflétés ici avant activation en production.

## 9. Contact

**Email :** privacy@dinogame.com  
**Site / dépôt :** (à compléter)

---

**Dino Game V2 Team**  
© 2026
