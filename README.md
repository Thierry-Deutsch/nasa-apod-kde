# NASA APOD pour KDE Plasma 5

Fond d'écran KDE Plasma 5 qui affiche chaque jour l'**Astronomy Picture of the Day** (APOD) de la NASA,
sur le modèle de l'extension GNOME
[NASA APOD](https://github.com/Elinvention/gnome-shell-extension-nasa-apod).

*Projet non officiel, sans lien avec la NASA. Certaines images sont soumises à droit d'auteur :
le crédit est affiché dans la légende.*

## Fonctionnalités

- Récupère l'image du jour et la met en fond d'écran, puis vérifie régulièrement (toutes les 3 h par défaut)
  si une nouvelle image est publiée.
- Images en **haute définition** ou en résolution standard.
- **Jours où l'APOD est une vidéo** : au choix, on garde l'image précédente (par défaut, avec un message
  dans la légende), ou on utilise la miniature de la vidéo (YouTube).
- **Légende** optionnelle sur le bureau : titre, date, crédit, et si on veut l'explication ; position réglable.
- Images conservées dans `~/.cache/nasa-apod/` (dossier réglable), nommées `AAAA-MM-JJ-Titre.jpg` comme
  dans l'extension GNOME : la dernière image reste affichée sans réseau.
- Possibilité d'**épingler une date** (afficher l'APOD d'un jour précis).
- Entrées dans le **menu contextuel du bureau** : actualiser, ouvrir la page APOD, ouvrir l'image,
  ouvrir le dossier des images.
- Positionnement comme le fond d'écran « Image » de KDE (rogné, ajusté, étiré, centré, mosaïque) et couleur de fond.
- Interface en anglais et en français.

## Prérequis

- KDE Plasma **5** (écrit pour Plasma 5.27 ; Plasma 6 n'est pas pris en charge).
- `kpackagetool5` (fourni avec Plasma 5).
- `curl` ou `wget` pour enregistrer les images (sans eux, l'image est affichée directement depuis le site de la NASA,
  sans copie locale).
- Facultatif : `msgfmt` (paquet `gettext`) pour l'interface en français.

## Installation

```bash
git clone https://github.com/Thierry-Deutsch/nasa-apod-kde.git
cd nasa-apod-kde
./install.sh
```

Le script installe le fond d'écran pour l'utilisateur courant (dans `~/.local/share/plasma/wallpapers/`),
ou le met à jour s'il est déjà installé, et installe la traduction française.

Redémarrez ensuite Plasma pour qu'il prenne en compte le nouveau fond d'écran :

```bash
kquitapp5 plasmashell; kstart5 plasmashell
```

Puis : clic droit sur le bureau → **Configurer le bureau et le fond d'écran…** → **Type de fond d'écran** :
**NASA APOD** → **Appliquer**.

### Installation manuelle

```bash
kpackagetool5 --type Plasma/Wallpaper --install package     # première installation
kpackagetool5 --type Plasma/Wallpaper --upgrade package     # mise à jour
```

### Désinstallation

```bash
./install.sh --remove
```

Les images déjà téléchargées restent dans `~/.cache/nasa-apod/`.

## Réglages

| Réglage | Défaut | Rôle |
|---|---|---|
| Positionnement | Redimensionnée et rognée | Comme le fond d'écran « Image » de KDE |
| Couleur de fond | Noir | Visible autour de l'image si elle ne remplit pas l'écran |
| Haute définition | Oui | Image HD ou version réduite |
| Quand l'APOD est une vidéo | Garder l'image précédente | Ou miniature YouTube de la vidéo |
| Légende | Oui | Titre, date, crédit ; explication en option ; position |
| Fréquence de vérification | 3 h | De 1 à 24 h ; une image déjà téléchargée n'est pas retéléchargée |
| Afficher l'APOD du | Aujourd'hui | Ou une date fixe `AAAA-MM-JJ` |
| Dossier de téléchargement | `~/.cache/nasa-apod` | `~` est accepté |
| Clé api.nasa.gov | `DEMO_KEY` | Utilisée seulement par la source de secours |

## Sources des images

1. `https://science.nasa.gov/wp-json/wp/v2/apod-basic` : la source utilisée actuellement par l'extension GNOME,
   sans clé d'API.
2. En cas d'échec, `https://api.nasa.gov/planetary/apod` (API historique). La clé `DEMO_KEY` est très limitée ;
   une clé personnelle gratuite s'obtient sur <https://api.nasa.gov>.

En cas d'erreur réseau, un nouvel essai a lieu 10 minutes plus tard, et l'image précédente reste affichée.

## Dépannage

Les messages du fond d'écran sont préfixés par `nasa-apod` dans le journal de Plasma :

```bash
journalctl --user -b | grep -E "nasa-apod|kf.kio|nasaapod"
```

Pour tester sans redémarrer toute la session : `plasmashell --replace &` dans un terminal affiche les messages directement.

## Développement

```
package/                 paquet Plasma (installé tel quel par kpackagetool5)
  metadata.desktop/json  description du plugin
  contents/config/main.xml  réglages (KConfigXT)
  contents/ui/main.qml   le fond d'écran
  contents/ui/config.qml la page de réglages
  contents/ui/apod.js    logique sans dépendance Plasma (API, vidéos, noms de fichiers, téléchargement)
po/fr.po                 traduction française
tests/test_apod.js       tests de apod.js
```

Tests (Node.js ≥ 18) :

```bash
node --test tests/test_apod.js
```

## Différences avec l'extension GNOME

- Pas d'icône dans le panneau : les actions sont dans le menu contextuel du bureau, les infos dans la légende.
- Pas encore de notification à chaque nouvelle image, ni d'historique dans les réglages, ni de nettoyage
  automatique des anciennes images.
