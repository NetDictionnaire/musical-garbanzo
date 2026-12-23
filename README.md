# PulseWave — Lecteur Audio iOS (style Spotify)

Lecteur audio local 100 % natif **iOS 17+ / SwiftUI / SwiftData / AVAudioEngine** (zéro dépendance externe), compilé automatiquement en **`.ipa` non signé** pour **LiveContainer** via GitHub Actions (`macos-15`).

## Fonctionnalités
- **Interface sombre style Spotify** : écran d'accueil, bibliothèque (titres, playlists CRUD, favoris), mini-lecteur flottant, lecteur plein écran, lecture en arrière-plan & contrôles écran verrouillé (`MPRemoteCommandCenter`).
- **Ajusteur de vitesse audio** (`AVAudioUnitTimePitch`) : `0.75x`, `0.9x`, `1x`, `1.15x`, `1.25x`, `1.5x` + slider fin `0.5x–2.0x` + option **pitch lié (effet vinyle)** pour de vrais rendus *Slowed* et *Nightcore*.
- **Equalizer 10 bandes + Réverbération** (`AVAudioUnitEQ` + `AVAudioUnitReverb`) :
  - Préréglages : `Flat`, `Bass Boost`, `Vocal Bright`, `Deep Bass`, `Slowed + Reverb`, `Nightcore Bright`, `Car`, `Earbuds`, `Speaker`, `Custom`.
  - Sliders interactifs (`32 Hz → 16 kHz`, `-12/+12 dB`) avec retour haptique et **sauvegarde de profils personnalisés**.
  - Réverbération réglable (`0–80 %`, Studio / Grande salle / Cathédrale).
- **Mix avec un autre son (Dual-Deck DJ)** : `Deck A` + `Deck B`, crossfader en temps réel (courbe puissance constante), volumes séparés et enchaînement automatique réglable (`1–12 s`).
- **Personnalisation totale par titre** : renommer titre/artiste/album, changer la pochette, arrière-plan dynamique (**Couleur auto/custom**, **Image floutée**, **GIF animé**, **Vidéo en boucle style Spotify Canvas**).
- **File d'attente complète** : *Lire ensuite*, *Ajouter à la file*, réorganisation, shuffle, repeat (`Off / Tout / Un titre`).
- **Onglet Importer** :
  - **Depuis Fichiers** (`MP3, M4A, WAV, FLAC, AAC, MP4, MOV`)
  - **Depuis Photos** (extraction audio AAC HQ + option fond vidéo Canvas)
  - **Coller un lien** : **TikTok, Instagram, YouTube, YouTube Shorts** (via ton serveur **Cobalt v10** configurable dans *Réglages*, clé API sécurisée dans le Keychain iOS) ou **lien audio/vidéo direct**.

## Installation sur iPhone (LiveContainer)
1. Télécharge **`PulseWave-ipa`** depuis l'onglet **Actions** → dernier run vert.
2. Dézippe dans **Fichiers** pour obtenir **`PulseWave.ipa`**.
3. Ouvre **LiveContainer** → **`+`** → sélectionne **`PulseWave.ipa`**.
