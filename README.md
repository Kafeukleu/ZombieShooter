# Zombie Shooter FPS

Jeu de tir à la première personne pour montres Garmin (Connect IQ, Monkey C).

Le joueur **tourne réellement sur lui-même** : la boussole de la montre oriente la caméra. Des zombies
arrivent de toutes les directions. On les abat à l'arbalète avant qu'ils ne soient au contact, sinon ils
attaquent et retirent des points de vie.

![Fenix 7 : partie, attaque, intro de niveau, titre, fin de partie](docs/screenshots-fenix7.png)

<img src="docs/screenshot-venu3-game.png" width="300" alt="Venu 3 (AMOLED)"> <img src="docs/screenshots-venusq2.png" width="500" alt="Venu Sq 2 (écran rectangulaire)">

*Captures du simulateur Connect IQ (Fenix 7, Venu 3, Venu Sq 2), générées par le workflow « Screenshots ».*

Le dépôt contient aussi une version mignonne du même jeu, **Lick Attack!** (« Attaque de bisous ! » en
français) : on envoie des cœurs à des animaux avant qu'ils viennent nous lécher. Voir
[Lick Attack!](#lick-attack-la-version-mignonne) plus bas.

## Modes de jeu

- **Survie** : vagues infinies, de plus en plus difficiles : plus de zombies, plus rapides, et des types
  plus coriaces. +1 PV à chaque vague. Le meilleur score et la meilleure vague sont enregistrés.
- **Campagne** : 10 niveaux définis à l'avance, avec un boss au niveau 10. +2 PV entre deux niveaux. La
  progression est enregistrée : « Campagne » reprend au dernier niveau atteint, « Nouvelle campagne »
  repart du niveau 1.

## Zombies

| Type    | PV | Vitesse | Dégâts | Points |
|---------|----|---------|--------|--------|
| Rôdeur  | 1  | lente   | 1      | 10     |
| Coureur | 1  | ×2      | 1      | 20     |
| Brute   | 3  | lente   | 2      | 50     |
| Boss    | 8  | lente   | 2      | 250    |

Une Brute ou un Boss touché recule un peu. Les touches consécutives font monter le combo jusqu'à ×3 ; un
tir raté ou un coup reçu le remet à ×1.

## Commandes

| Action                    | Boutons                 | Écran tactile            |
|---------------------------|-------------------------|--------------------------|
| Viser                     | tourner sur soi-même    | tourner sur soi-même     |
| Tirer                     | START / ENTER           | tap                      |
| Pause                     | RETOUR (ou MENU)        | bouton retour            |
| Tourner (mode manuel)     | HAUT / BAS (±20°)       | faire glisser le paysage |

### Écran de jeu

- **En haut** : bandeau-boussole (N, NE, E…), avec un point orange ou rouge par zombie dans cette zone.
  En dessous, le numéro de vague ou de niveau.
- **Bord gauche** : points de vie. **Bord droit** : recharge de l'arbalète, verte quand elle est prête.
- **Réticule** : il devient rouge quand un zombie est dans la ligne de tir.
- **Radar** en bas à gauche : l'avant est en haut. Chaque zombie autour de toi y est un point, rouge
  quand il est proche.
- **Flèches rouges** sur les côtés : un zombie dangereux hors du champ de vision. Tourne-toi du côté de
  la flèche.

L'écran reste éclairé pendant toute la partie, même sans toucher la montre : le jeu rallume le
rétroéclairage chaque seconde (`BACKLIGHT_MS`). Sur les écrans AMOLED, la montre refuse au bout d'environ
une minute pour protéger l'écran du marquage. Les réglages de la montre reprennent alors la main : un
bouton ou un geste du poignet rallume l'écran.

## Glance

Dans la liste des glances (à côté du cadran), le jeu affiche le meilleur score de Survie et le niveau
de Campagne en cours. Ajoute-le depuis les réglages des glances de la montre. Sur les montres étroites,
les libellés raccourcissent (« Survie », « Niveau 3/10 », « ZOMBIE SHOOTER »).

Les montres dont le système est antérieur à Connect IQ 4 (Fenix 6, Forerunner 745 / 945, Venu,
Vivoactive 4) n'ont pas de glance pour les applications : le jeu s'y lance seulement depuis la liste des
applications. Dans le simulateur, **Settings → Glance Launch Mode** choisit entre le glance et le jeu.

## Boussole et mode manuel

Le jeu lit `Sensor.getInfo().heading` à chaque image et lisse la valeur. Si la montre ne donne aucun cap
pendant 3 s (pas de magnétomètre…), le jeu passe tout seul en **mode manuel**. On peut aussi forcer ce
mode dans **Options → Contrôle manuel**. Le simulateur, lui, donne un cap fixe (le nord) : il faut y
activer cette option pour pouvoir tourner.

En mode manuel, la visée est plus tolérante (`MANUAL_AIM_ASSIST_DEG`, 10°) : avec des pas de 20°, une des
positions vise toujours le zombie. Sur écran tactile, le paysage suit le doigt.

La fréquence de mise à jour du cap dépend du modèle de montre. Les réglages sont dans `source/Config.mc` :

- `HEADING_SMOOTHING` : lissage, de 0 à 1. Plus la valeur est haute, plus la vue réagit vite.
- `HEADING_POLL_EVERY` : lecture du capteur toutes les N images, si `getInfo()` est lent sur ta montre.
- `FRAME_MS` : cadence du jeu (66 ms, soit environ 15 images par seconde).

Pense à calibrer la boussole de la montre si la vue dérive.

## Lick Attack!, la version mignonne

<img src="cute/store/cover.png" width="200" alt="Lick Attack! : un chaton tout près de l'écran"> <img src="cute/store/screen-1-aim.png" width="200" alt="Lick Attack! en jeu">

Le même jeu, avec les mêmes règles, modes, records, glance et options, dans une prairie ensoleillée. Les
zombies deviennent des animaux qui veulent te lécher, et l'arbalète une baguette qui envoie des cœurs.
Un animal qui reçoit assez de cœurs est conquis : il ferme les yeux, rougit et s'en va sous un grand cœur.
Une léchouille retire un point de vie (bord rose autour de l'écran).

| Animal      | Rôle (comme le…) | Cœurs | Vitesse | Léchouille |
|-------------|------------------|-------|---------|------------|
| Chaton      | Rôdeur           | 1     | lente   | 1          |
| Chiot       | Coureur          | 1     | ×2      | 1          |
| Ourson      | Brute            | 3     | lente   | 2          |
| Chat géant  | Boss (niveau 10) | 8     | lente   | 2          |

Au-dessus de l'ourson et du chat géant, une rangée de petits cœurs se remplit à chaque cœur reçu.

C'est une application à part : son propre identifiant, son nom, son icône, sa fiche du store
([cute/store/listing.md](cute/store/listing.md)) et ses records. Elle est construite à partir du même code
(`source/`). Seuls le dessin du monde, des ennemis et de l'arme (`cute/source/WorldArt.mc`), les couleurs de
l'interface (`cute/source/Theme.mc`), les textes et l'icône changent. Sur les écrans AMOLED, la prairie claire
consomme plus de batterie que la nuit de Zombie Shooter FPS ; sur les écrans MIP (Forerunner 255…), rien ne change.

## Montres prises en charge

Fenix 6 Pro, Fenix 7 / 7 Pro, Fenix 8, Fenix E, Epix 2 / Pro, Forerunner 165, 255, 265, 745, 945,
955, 965, Venu 2 / 2 Plus / 3 / Sq 2, Vivoactive 4 / 5. La liste exacte est dans `manifest.xml`. Les
montres à écran monochrome (Instinct…) ne sont pas prises en charge. Sur les montres sans boussole, le
jeu passe en mode manuel.

## Compiler et installer

### Avec la CI (sans rien installer)

Chaque push lance le workflow GitHub Actions **Build** (`.github/workflows/build.yml`). Il utilise
l'image Docker communautaire `ghcr.io/matco/connectiq-tester`, qui contient le SDK, les fichiers des
montres et le simulateur. Il :

1. compile un `.prg` pour chaque montre du manifest, ainsi que le paquet `.iq`, pour les deux jeux, dans
   deux tâches en parallèle ;
2. lance les tests unitaires (`source/test/`) dans le simulateur ;
3. publie les fichiers dans les artefacts **ZombieShooterFPS** et **LickAttack** de l'exécution.

Ces fichiers sont signés avec une clé jetable : ils suffisent pour installer le jeu à la main, pas pour
le Connect IQ Store.

Le workflow **Screenshots** (`.github/workflows/screenshots.yml`) lance une version de démonstration
(`ci/demo`) dans le simulateur sur 5 montres. Il capture chaque scène et vérifie que l'app ne plante
pas. Il se lance à la main (« Run workflow ») ou pour tout commit dont le message contient `[screenshots]`.
Les images se trouvent dans l'artefact **screenshots**.

### En local

1. Installe le [SDK Connect IQ](https://developer.garmin.com/connect-iq/sdk/) et VS Code avec l'extension
   **Monkey C**.
2. Génère une clé développeur avec la commande VS Code « Monkey C: Generate a Developer Key », ou :
   ```sh
   openssl genrsa -out developer_key.pem 4096
   openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
   ```
3. Lance le simulateur avec « Monkey C: Run » et choisis une montre. En ligne de commande :
   ```sh
   monkeyc -f monkey.jungle -d fenix7 -o bin/ZombieShooterFPS.prg -y developer_key.der
   connectiq &
   monkeydo bin/ZombieShooterFPS.prg fenix7
   ```
   Dans le simulateur, active **Options → Contrôle manuel** pour tourner avec HAUT/BAS.

   Pour Lick Attack!, même chose avec le jungle de `cute/` :
   ```sh
   monkeyc -f cute/monkey.jungle -d fenix7 -o bin/LickAttack.prg -y developer_key.der
   monkeydo bin/LickAttack.prg fenix7
   ```
4. Pour les tests unitaires (la logique est commune aux deux jeux) :
   ```sh
   monkeyc -f monkey.jungle -d fenix7 -o bin/test.prg -y developer_key.der -t
   monkeydo bin/test.prg fenix7 -t
   ```

### Sur la montre

Branche la montre en USB, puis copie le fichier `ZombieShooterFPS-<ta montre>.prg` (ou
`LickAttack-<ta montre>.prg`) dans le dossier `GARMIN/APPS` de la montre. L'app apparaît dans la liste des
applications.

## Organisation du code

| Fichier                        | Rôle |
|--------------------------------|------|
| `source/ZombieShooterApp.mc`   | point d'entrée |
| `source/Config.mc`             | constantes de réglage |
| `source/GameModel.mc`          | logique du jeu : vagues, tirs, dégâts, score. Sans affichage, testée |
| `source/WaveDirector.mc`       | composition des vagues de Survie et table des 10 niveaux de Campagne |
| `source/Zombie.mc`             | types de zombies, zombie, carreau d'arbalète |
| `source/HeadingProvider.mc`    | boussole, lissage, mode manuel |
| `source/RenderBase.mc`         | mise en page et projection, communes aux deux jeux |
| `source/GameRenderer.mc`       | interface (boussole, PV, radar, score, messages), commune aux deux jeux |
| `source-zombie/WorldArt.mc`    | dessin vectoriel de Zombie Shooter FPS : décor, zombies, arbalète |
| `source-zombie/Theme.mc`       | couleurs de l'interface, de l'écran titre, de fin et de la glance |
| `cute/`                        | Lick Attack! : manifest, jungle, `source/WorldArt.mc` et `source/Theme.mc` (prairie, animaux, baguette), textes, icône, fiche du store |
| `source/GameView.mc`           | boucle de jeu, vibrations et sons, entrées |
| `source/Menus.mc`              | menus principal, options et pause, navigation |
| `source/TitleView.mc`, `source/ResultView.mc` | écran titre et écran de fin |
| `source/GlanceView.mc`         | glance : record de Survie et niveau de Campagne |
| `source/Prefs.mc`              | records, progression et options enregistrés sur la montre |
| `source/test/GameLogicTest.mc` | tests unitaires (Run No Evil) |
| `ci/`                          | scripts de la CI : compilation, annotations, captures d'écran |
| `store/`                       | fiche du Connect IQ Store (`listing.md`) et ses images : GIF animés et PNG de secours |
| `tools/store/`                 | génération des images du store (voir plus bas) |

## Images du store

Les captures du store sont celles du vrai jeu, dans le simulateur (Forerunner 570 42 mm, écran de
390 px affiché pixel pour pixel). Une version scriptée (`tools/store/app`) joue des scènes avec le
`GameModel` et le `GameRenderer` du jeu, image par image. `tools/store/capture.ps1` les capture sans
cliquer ni toucher au clavier. Sous Windows, avec le SDK et Pillow :

```sh
python tools/store/make_store.py          # captures (environ 3 min par passage) puis store/screen-*.gif / .png
python tools/store/make_store.py resume   # reprend une capture interrompue, sans refaire les images gardées
python tools/store/make_store.py screens  # recompose les GIF à partir des images gardées
python tools/store/make_art.py            # hero, couverture et icônes, dessinés avec les formes du jeu
```

Pour Lick Attack!, les mêmes outils écrivent dans `cute/store/` (images intermédiaires dans
`tools/out/store-cute/`). `make_art_cute.py` dessine aussi l'icône de lancement
(`cute/resources/drawables/launcher_icon.png`) :

```sh
python tools/store/make_store.py cute     # captures puis cute/store/screen-*.gif / .png
python tools/store/make_art_cute.py       # hero, couverture, icônes, icône de lancement (world_cute.py)
```

Le simulateur peut prendre du retard si le PC travaille à côté : une image affichée en retard est
rejetée, et la scène est rejouée (jusqu'à 4 fois) pour la compléter. Mieux vaut laisser le PC au repos
pendant la capture.

Chaque GIF respecte les limites relevées sur le forum Garmin : 150 Ko par capture, 300 Ko pour la
couverture, 1,5 Mo pour le hero.
