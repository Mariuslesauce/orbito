# Orbito – app iOS

Jeu à une touche emballé avec Capacitor 9 (projet Xcode en Swift Package Manager, sans CocoaPods).

- `www/` : le jeu (un seul fichier HTML + la police)
- `ios/` : projet Xcode généré par Capacitor (Info.plist déjà réglé : AdMob, SKAdNetwork, suivi ATT, portrait, iPhone uniquement)
- `assets/` : icône 1024 et écran de démarrage sources
- `codemagic.yaml` : compilation et envoi sur TestFlight depuis le cloud, sans Mac
- `GUIDE-PUBS.md` : passage aux vraies pubs AdMob

Commandes (Node 24) :
```
npm ci
npx cap sync ios      # après chaque modification de www/
npx cap open ios      # sur un Mac, ouvre Xcode
```

## Site web
- `docs/` : version jouable dans le navigateur, publiée avec GitHub Pages
- `store/` : fiche App Store, captures, icône, pages confidentialité et aide (à publier dès que l'adresse e-mail de contact est choisie)
