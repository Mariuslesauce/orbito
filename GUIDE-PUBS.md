# Passer des pubs de test aux vraies pubs

Le jeu utilise pour l'instant les IDs de test officiels de Google (les pubs affichent « Test Ad »). Ne jamais cliquer sur ses propres vraies pubs : Google peut fermer le compte.

Quand le compte AdMob existe, il faut 3 identifiants (Claude s'en occupe, il suffit de les lui donner) :
1. **ID de l'application** (forme `ca-app-pub-XXXXXXXX~YYYYYYYY`) → `ios/App/App/Info.plist`, clé `GADApplicationIdentifier`
2. **Bloc interstitiel** (forme `ca-app-pub-XXXXXXXX/ZZZZZZZZ`) → `www/index.html`, `AD_CONFIG.interstitial`
3. **Bloc vidéo avec récompense** → `www/index.html`, `AD_CONFIG.rewarded`

Puis `AD_CONFIG.testing` passe à `false`.

Dans AdMob, il faut aussi :
- créer le message de consentement RGPD (Confidentialité et messages > RGPD > Créer, associer à l'app Orbito, publier)
- créer le message ATT (même menu > Demande d'autorisation de suivi iOS) – optionnel mais augmente les revenus
- ajouter le fichier `app-ads.txt` sur le site de l'app (Google donne la ligne à copier)
