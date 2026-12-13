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
- **Mode toilettes** : la Survie pour jouer assis. Les zombies n'arrivent que de face, sur un arc de
  160° (±80°, `TOILET_HALF_ARC_DEG` dans `source/Config.mc`). Le devant, c'est la direction où tu regardes
  quand la vague commence : il se recale à chaque vague, si tu as bougé. Les bords de l'arc sont des
  traits orange sur le bandeau-boussole (rose dans Lick Attack!) et des traits gris sur le radar. Ce mode
  a son propre record (score et vague), à côté de celui de la Survie.
- **Aventure** : 12 niveaux définis à l'avance, en 4 mondes de 3 niveaux, avec un boss à la fin de chaque
  monde. Une histoire, des caisses à bonus, des pouvoirs et un atelier pour améliorer l'arbalète (voir
  [Aventure](#aventure)). +2 PV entre deux niveaux. La progression est enregistrée : « Aventure » reprend
  au dernier niveau atteint, « Nouvelle aventure » repart du prologue (la ferraille et les améliorations
  sont perdues). Le meilleur score et la meilleure vague de Survie ne sont pas touchés par l'Aventure.

Dans le menu principal, chaque entrée a son icône : un badge rond de couleur, rouge pour la Survie (une
tête de zombie), bleu pour le mode toilettes, vert pour l'Aventure (un drapeau sur une montagne), orange
pour l'atelier (un engrenage), gris pour « Nouvelle aventure » et les options. Autour de l'icône de
l'Aventure, un anneau jaune montre les niveaux terminés ; il est plein quand l'Aventure est gagnée. Le titre
reprend les couleurs de l'écran titre. Lick Attack! a ses propres couleurs et dessins (un chaton, un
bonbon).

## Zombies

| Type     | PV | Vitesse | Dégâts | Points | Particularité |
|----------|----|---------|--------|--------|---------------|
| Rôdeur   | 1  | lente   | 1      | 10     | |
| Coureur  | 1  | ×2      | 1      | 20     | |
| Brute    | 3  | lente   | 2      | 50     | |
| Boss     | 8  | lente   | 2      | 250    | 5 / 7 / 9 / 14 PV dans l'Aventure, selon le monde |
| Rampant  | 1  | rapide  | 1      | 25     | Aventure, dès le monde 2 : petit, plus dur à viser |
| Cracheur | 2  | moyenne | 1      | 40     | Aventure, dès le monde 3 : s'arrête à distance et crache de l'acide toutes les 2,5 s |
| Gonflé   | 2  | lente   | 2      | 40     | Aventure, monde 4 : éclate au contact ; abattu, il éclabousse les zombies voisins |

Une Brute ou un Boss touché recule un peu. Les touches consécutives font monter le combo jusqu'à ×3 ; un
tir raté ou un coup reçu le remet à ×1. Le crachat d'un Cracheur se voit venir : sa gorge s'allume vert
une seconde avant, puis la boule d'acide vole vers l'écran.

## Aventure

![Venu 3 : la ville en ruine, le marais, le labo et une page d'histoire ; la plage, le pic enneigé, le pays des bonbons et une page d'histoire de Lick Attack!](docs/screenshots-adventure.png)

*Monde 2 (rampants, caisse, gel prêt, message radio), monde 3 (cracheurs, rafale en cours, soin ramassé),
monde 4 (Patient Zéro, gonflés, bouclier) et une page d'histoire, dans les deux jeux.*

### Mondes et histoire

| Monde (niveaux) | Zombie Shooter FPS | Lick Attack! | Nouvel ennemi | Boss (niveau) |
|-----------------|--------------------|--------------|---------------|---------------|
| 1 (1-3)   | le cimetière, la nuit | la prairie | — | le Fossoyeur / Gros Matou (3) |
| 2 (4-6)   | la ville en ruine : ciel rouge, braises, immeubles éventrés, voitures brûlées | la plage : la mer, palmiers, parasols, châteaux de sable | Rampant / crabe | le Boucher / le Roi Crabe (6) |
| 3 (7-9)   | le marais : brume verte, lucioles, saules, flaques | le pic enneigé : montagnes, neige qui tombe, sapins, bonshommes de neige | Cracheur / pingouin (boules de neige) | le Roi du marais / le Chat Yéti (9) |
| 4 (10-12) | le labo : clôture, fûts toxiques, projecteurs, gyrophare | le pays des bonbons : ciel rose, sucettes, sucres d'orge, château-cupcake | Gonflé / mouton tout doux | le Patient Zéro / le Roi Chat (12) |

Les ennemis changent aussi de tenue d'un monde à l'autre (vêtements des zombies ; lunettes de soleil,
écharpe ou nœud pour les animaux).

L'histoire se raconte en pages de texte qui s'écrivent lettre à lettre sur le décor du monde : un prologue
avant le niveau 1, un chapitre au début de chaque monde, une page avant chaque niveau, un épilogue après
la victoire. START ou un tap affiche la page entière puis la suivante, RETOUR passe l'histoire. Une page
trop longue pour l'écran (petits écrans, grandes polices du Venu Sq) n'est pas coupée : elle continue sur
un deuxième écran, partagée en parts égales (`StoryView.splitScreens`). Une page
n'est racontée qu'une fois : rejouer un niveau perdu ne la remontre pas. Pendant la partie, des messages
radio s'affichent sous le numéro de niveau (début de niveau, nouvel ennemi, boss, première caisse,
premier pouvoir).

Zombie Shooter FPS : la nuit tombe sur le vieux cimetière et les morts se lèvent. À la radio, le
Dr Vale te guide jusqu'au labo de la colline, où un remède attend… Lick Attack! : les animaux de la vallée
ont attrapé la fièvre des câlins ; Mamie Chouette t'envoie au château des bonbons, où tout a commencé.

### Caisses et pouvoirs

Des caisses (des cadeaux sous un ballon cœur dans Lick Attack!) apparaissent dans le décor : un ennemi
abattu en laisse parfois une (une Brute souvent, un boss toujours), et chaque niveau en prévoit une à
partir du niveau 2. On tire dessus pour l'ouvrir ; elle disparaît au bout de 9 s (elle clignote les 2
dernières). Elles sont aussi des points jaunes sur le bandeau-boussole et le radar. L'icône sur la caisse
montre ce qu'elle contient :

| Contenu | Effet |
|---------|-------|
| Soin (croix / cœur) | +1 PV (de la ferraille si la vie est pleine) |
| Ferraille (engrenage / bonbon) | +10 ferraille |
| Bombe (bombe / explosion de cœurs) | pouvoir : 3 dégâts à tous les ennemis à moins de 8 unités |
| Gel (flocon / glace à l'eau) | pouvoir : les ennemis s'arrêtent 4 s |
| Rafale (éclair) | pouvoir : recharge presque 3 fois plus rapide pendant 6 s |
| Bouclier (bouclier / bulle) | pouvoir : aucun dégât pendant 8 s |

Les pouvoirs arrivent avec l'histoire : la bombe dans le monde 1, puis le gel, la rafale et le bouclier.
Un pouvoir ramassé attend dans l'emplacement en haut à gauche (il clignote) jusqu'à ce qu'on le déclenche ;
en ramasser un autre le remplace. Un pouvoir en cours s'affiche par un arc autour de l'emplacement.

### Ferraille et atelier

Chaque ennemi abattu rapporte de la ferraille (des bonbons dans Lick Attack!) : 1 pour un Rôdeur, 2 pour un
Coureur ou un Rampant, 3 pour un Cracheur ou un Gonflé, 5 pour une Brute, 20 pour un boss, plus 5 + les PV
restants à la fin du niveau. Elle est gardée même si la partie est perdue. Le compteur est en haut à
droite.

L'**atelier** (la **confiserie**) s'ouvre avant un niveau quand on peut acheter quelque chose, et
depuis le menu principal pendant une aventure. Entre deux niveaux, RETOUR y fait continuer l'aventure ;
avant un niveau lancé depuis le menu ou l'écran de fin, RETOUR ramène au menu sans jouer. Les
améliorations se voient sur l'arme :

| Amélioration | Niveaux | Effet |
|--------------|---------|-------|
| Recharge rapide (baguette rapide) | 3 | recharge 0,7 → 0,6 / 0,5 / 0,4 s ; une manivelle (un ruban) sur l'arme |
| Carreaux lourds (gros cœurs) | 3 | un tir sur 3 / sur 2 / chaque tir fait 2 dégâts ; le prochain carreau lourd a une pointe rouge |
| Carreaux perçants (cœurs perçants) | 2 | le tir touche aussi 1 / 2 ennemis derrière le premier |
| Tir en éventail (éventail de cœurs) | 2 | 2 tirs de plus à ±10°, puis 2 de plus à ±20° |
| Armure (manteau câlin) | 3 | +1 PV maximum par niveau |

## Commandes

| Action                    | Boutons                 | Écran tactile            |
|---------------------------|-------------------------|--------------------------|
| Viser                     | tourner sur soi-même    | tourner sur soi-même     |
| Tirer                     | START / ENTER           | tap                      |
| Pause                     | RETOUR (ou MENU hors Aventure) | bouton retour     |
| Tourner (mode manuel)     | HAUT / BAS (±20°)       | faire glisser le paysage |
| Pouvoir (Aventure)        | HAUT / BAS ; en mode manuel, MENU (maintenir HAUT) | appui long sur l'écran |

### Écran de jeu

- **En haut** : bandeau-boussole (N, NE, E…), avec un point orange ou rouge par zombie dans cette zone.
  En dessous, le numéro de vague ou de niveau.
- **Bord gauche** : points de vie. **Bord droit** : recharge de l'arbalète, verte quand elle est prête.
- **Réticule** : il devient rouge quand un zombie est dans la ligne de tir.
- **Radar** en bas à gauche : l'avant est en haut. Chaque zombie autour de toi y est un point, rouge
  quand il est proche.
- **Flèches rouges** sur les côtés : un zombie dangereux hors du champ de vision. Tourne-toi du côté de
  la flèche.
- **Aventure** : de part et d'autre du numéro de niveau, l'emplacement du pouvoir et la ferraille ; en
  dessous, les messages radio. Un anneau bleu autour de l'écran : le bouclier est actif ; des ennemis
  bleutés : ils sont gelés.

L'écran reste éclairé pendant toute la partie, même sans toucher la montre : le jeu rallume le
rétroéclairage chaque seconde (`BACKLIGHT_MS`). Sur les écrans AMOLED, la montre refuse au bout d'environ
une minute pour protéger l'écran du marquage. Les réglages de la montre reprennent alors la main : un
bouton ou un geste du poignet rallume l'écran.

## Glance

Dans la liste des glances (à côté du cadran), le jeu affiche le meilleur score de Survie et le niveau
d'Aventure en cours (pas le record du mode toilettes). Ajoute-le depuis les réglages des glances de la montre. Sur les montres étroites,
les libellés raccourcissent (« Survie », « Niveau 3/12 », « ZOMBIE SHOOTER »).

Les montres dont le système est antérieur à Connect IQ 4 (fēnix 6, Enduro de première génération,
Forerunner 245 / 745 / 945, Venu, Venu Sq / Sq Music, vívoactive 4, D2 Air, Descent Mk2, MARQ de première
génération, Legacy Hero / Saga) n'ont pas de glance pour les applications : le jeu s'y
lance seulement depuis la liste des applications. Dans le simulateur, **Settings → Glance Launch Mode**
choisit entre le glance et le jeu.

## Avis sur le store

Le joueur peut noter le jeu depuis la montre, sur l'écran d'avis du système (`WatchUi.makeReviewTokenRequest`
puis `startUserReview`, Connect IQ 3.4.2 et plus). Comme le conseille Garmin, le jeu ne le demande qu'après
un bon moment, et seulement aux joueurs qui reviennent (`source/Review.mc`) :

- après un **nouveau record en Survie** ou l'**Aventure gagnée**, jamais après un niveau perdu, une simple
  défaite ou pendant une partie ;
- à partir de 5 parties, 3 lancements et 2 jours après le premier lancement ;
- 3 fois au plus, à 90 jours d'écart (90 jours aussi après un refus du store).

L'écran de fin reste affiché tel quel. L'écran d'avis s'ouvre à la touche suivante (START ou BACK), si le
store l'a accordé ; on revient ensuite à l'écran de fin. Il n'y a pas de question « Le jeu vous plaît ? »
avant : tous les joueurs à qui on le demande voient le même écran d'avis. **Options → Noter le jeu**
l'ouvre à tout moment. Les montres plus anciennes n'ont ni la demande ni l'option. Le store n'accorde
sans doute l'avis qu'aux applications installées depuis le store : à vérifier avec une version bêta.

## Boussole et mode manuel

Le jeu lit `Sensor.getInfo().heading` à chaque image et lisse la valeur. Si la montre ne donne aucun cap
pendant 3 s (pas de magnétomètre…), le jeu passe tout seul en **mode manuel**. On peut aussi forcer ce
mode dans **Options → Contrôle manuel**. Le simulateur, lui, donne un cap fixe (le nord) : il faut y
activer cette option pour pouvoir tourner.

En mode manuel, la visée est plus tolérante (`MANUAL_AIM_ASSIST_DEG`, 10°) : avec des pas de 20°, une des
positions vise toujours le zombie. Sur écran tactile, le paysage suit le doigt. Le glisser est
arrivé avec Connect IQ 3.3 : sur les montres dont un firmware est resté en 3.2 (D2 Air, Venu
Mercedes-Benz), un balayage vers la gauche ou la droite tourne la vue de 20°. `GameDelegate.onDrag` porte l'annotation `(:drag)`, que les lignes de ces montres
dans `monkey.jungle` et `cute/monkey.jungle` écartent (leur liste y est complète, avec celles sans écran
tactile).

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
| Gros chat   | Boss             | 8     | lente   | 2          |
| Crabe       | Rampant          | 1     | rapide  | 1          |
| Pingouin    | Cracheur (boules de neige) | 2 | moyenne | 1  |
| Mouton      | Gonflé (explose en nuage de laine) | 2 | lente | 2 |

Dans l'Aventure, le boss de chaque monde change : Gros Matou, le Roi Crabe, le Chat Yéti et le Roi Chat.
Au-dessus des animaux coriaces, une rangée de petits cœurs se remplit à chaque cœur reçu.

C'est une application à part : son propre identifiant, son nom, son icône, sa fiche du store
([cute/store/listing.md](cute/store/listing.md)) et ses records. Elle est construite à partir du même code
(`source/`). Seuls le dessin des mondes (`cute/source/Scenery.mc`), des ennemis, des cadeaux et de l'arme
(`cute/source/WorldArt.mc`), les couleurs de l'interface (`cute/source/Theme.mc`), les icônes du menu
(`cute/resources/drawables/menu.xml`), les textes, l'histoire et l'icône changent. Sur les écrans AMOLED,
la prairie claire consomme plus de batterie que la nuit de Zombie Shooter FPS ; sur les écrans MIP (Forerunner 255…), rien ne change.

## Montres prises en charge

Les montres à écran couleur sorties depuis 2019, dont le système est en Connect IQ 3.2 ou plus
(`minApiLevel`), soit 100 produits du SDK pour Zombie Shooter FPS :

- **Forerunner** : 70, 165, 170, 245 / 245 Music, 255, 265, 570, 745, 945 / LTE, 955, 965, 970 ;
- **Venu, vívoactive** : Venu, Venu Mercedes-Benz, Venu 2 / 2 Plus / 2S, 3 / 3S, 4, Sq / Sq Music, Sq 2,
  X1 ; vívoactive 4 / 4S, 5, 6 ;
- **fēnix, epix, Enduro** : fēnix 6 / 6S / 6 Pro, 7 / 7 Pro, 8, 9, E ; epix 2 / Pro ; Enduro, Enduro 3 ;
- **Instinct 3 AMOLED** ;
- **Descent, Approach, D2, MARQ** : Descent Mk2, Mk3, G2 ; Approach S50, S70 ; D2 Air, Air X10,
  Mach 1, Mach 2 ; MARQ des deux premières générations ;
- **Legacy Hero, Legacy Saga** : Captain Marvel, First Avenger, Darth Vader, Rey.

La liste exacte est dans `manifest.xml`. Sur les montres sans boussole, le jeu passe en mode manuel.

Cinq de ces montres ne laissent que 128 Ko de mémoire aux applications : fēnix 6 et 6S sans « Pro »,
Enduro de première génération, Forerunner 245 sans « Music » et Venu Sq sans « Music » (les autres en
laissent au moins 512). Le simulateur y donne 124 Ko au jeu, et Zombie Shooter FPS en occupe au plus
107 environ (vague 20 de Survie, version release comme celle du store) : il passe encore avec 15 Ko tenus
de côté sur la fēnix 6. Le code compte : il reste en mémoire pendant toute la partie. C'est pourquoi les
icônes du menu principal sont des données (`resources/drawables/menu.xml`), chargées seulement quand le
menu s'affiche et lâchées avant le début d'une partie. Le contrôle de mémoire de la CI (`ci/memory.sh`)
rejoue sur les cinq montres les moments les plus lourds du jeu en gardant 12 Ko de côté, et échoue si la
mémoire manque.
Lick Attack!, dont les décors sont plus lourds, occupe 11 Ko de plus et n'y garde pas 8 Ko de marge :
`cute/manifest.xml` reprend la même liste sans ces cinq montres, soit 95 produits. Les `.prg` de la CI,
compilés sans `-r`, occupent environ 8 Ko de plus que la version du store.

Ne sont pas prises en charge :

- les écrans monochromes (Instinct 2, Instinct 3 Solar, Instinct E, Descent G1…) ;
- l'Instinct Crossover AMOLED : ses aiguilles physiques se rangent à l'horizontale au milieu de l'écran,
  sur le réticule et l'horizon ;
- la génération de la fēnix 5 (2017-2018 : fēnix 5 / 5S / 5X / 5 Plus, fēnix Chronos, Forerunner 645 /
  645 Music, 935, vívoactive 3 / 3 Music, D2 Delta, Descent Mk1) : le jeu s'y compile et tourne dans le
  simulateur, y compris en mémoire sur celles qui n'ont que 128 Ko, mais le simulateur ne dit pas s'il
  reste fluide sur ce matériel plus ancien. Elles attendent un essai sur une vraie montre ; la liste est
  en commentaire dans `manifest.xml` ;
- pour l'instant, l'Enduro 4, l'Approach S72 et la MARQ (Gen 3) : la CI les compile, mais le paquet du
  store est exporté sur un PC dont le SDK Manager ne les a pas encore téléchargées. Elles sont en
  commentaire dans les deux manifests, à remettre dans la liste après ce téléchargement ;
- la Forerunner 55 : son écran n'affiche que 16 couleurs ;
- les montres restées en Connect IQ 3.0 ou avant (Approach S62, D2 Charlie, Forerunner 230 / 235…) :
  il leur manque `Graphics.fitTextToArea`, qui met en page les textes ;
- les compteurs vélo Edge et les GPS de randonnée.

## Compiler et installer

### Avec la CI (sans rien installer)

Chaque push lance le workflow GitHub Actions **Build** (`.github/workflows/build.yml`). Il utilise
l'image Docker communautaire `ghcr.io/matco/connectiq-tester`, qui contient le SDK, les fichiers des
montres et le simulateur. Il :

1. compile un `.prg` pour chaque montre du manifest, ainsi que le paquet `.iq`, pour les deux jeux, dans
   deux tâches en parallèle ;
2. lance les tests unitaires (`source/test/`) dans le simulateur, sur une fēnix 7 et sur une D2 Air (le
   plus ancien système pris en charge, Connect IQ 3.2) ;
3. contrôle la mémoire sur les cinq montres à 128 Ko (`ci/memory.sh`, voir « Montres prises en
   charge ») : un pilote automatique (`ci/memory`) y joue les vagues 20 de Survie et du mode toilettes,
   des niveaux d'Aventure, l'histoire, l'atelier, la pause et l'écran de fin, avec 12 Ko tenus de côté ;
4. publie les fichiers dans les artefacts **ZombieShooterFPS** et **LickAttack** de l'exécution.

Ces fichiers sont signés avec une clé jetable : ils suffisent pour installer le jeu à la main, pas pour
le Connect IQ Store.

Le workflow **Screenshots** (`.github/workflows/screenshots.yml`) lance une version de démonstration
(`ci/demo`, une pour chaque jeu) dans le simulateur sur 5 montres. Il capture chaque scène (partie,
attaque, intro, titre, fin, puis un niveau de chaque monde de l'Aventure, le mode toilettes et une page
d'histoire) et
vérifie que l'app ne plante pas. Il se lance à la main (« Run workflow ») ou pour tout commit dont le message contient `[screenshots]`.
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
| `source/GameModel.mc`          | logique du jeu : vagues, tirs, dégâts, score, caisses, pouvoirs, ferraille, arc du mode toilettes. Sans affichage, testée |
| `source/WaveDirector.mc`       | composition des vagues de Survie et table des 12 niveaux de l'Aventure |
| `source/Zombie.mc`             | types de zombies, zombie, carreau d'arbalète |
| `source/Pickup.mc`             | caisses et leur contenu |
| `source/Adventure.mc`          | règles de l'Aventure : mondes, améliorations et leurs prix, butin, messages radio |
| `source/Story.mc`              | textes de l'histoire par niveau, messages radio, écran d'histoire |
| `source/Workshop.mc`           | atelier, et enchaînement atelier → histoire → niveau |
| `source/HeadingProvider.mc`    | boussole, lissage, mode manuel |
| `source/RenderBase.mc`         | mise en page et projection, communes aux deux jeux |
| `source/GameRenderer.mc`       | interface (boussole, PV, radar, score, pouvoir, radio, messages), commune aux deux jeux |
| `source-zombie/Scenery.mc`     | les 4 mondes de Zombie Shooter FPS, en dessin vectoriel |
| `source-zombie/WorldArt.mc`    | dessin vectoriel des zombies, des caisses, des icônes de pouvoir et de l'arbalète |
| `source-zombie/Theme.mc`       | couleurs de l'interface, de l'écran titre, de fin et de la glance |
| `cute/`                        | Lick Attack! : manifest, jungle, `source/Scenery.mc`, `source/WorldArt.mc` et `source/Theme.mc` (mondes, animaux, baguette), textes, histoire, icône, fiche du store |
| `resources*/strings/story.xml` | textes de l'histoire et messages radio (un fichier par jeu et par langue, mêmes identifiants) |
| `resources/drawables/menu.xml`, `cute/resources/drawables/menu.xml` | icônes du menu principal de chaque jeu : couleurs et formes, en données JSON (format en tête du fichier) |
| `source/GameView.mc`           | boucle de jeu, vibrations et sons, entrées |
| `source/Menus.mc`              | menus principal, options et pause, navigation |
| `source/MenuIcon.mc`           | icônes et titre en couleur du menu principal |
| `source/TitleView.mc`, `source/ResultView.mc` | écran titre et écran de fin |
| `source/GlanceView.mc`         | glance : record de Survie et niveau d'Aventure |
| `source/Prefs.mc`              | records, progression et options enregistrés sur la montre |
| `source/Review.mc`             | demande d'avis sur le store : quand demander, jeton et écran d'avis |
| `source/test/GameLogicTest.mc` | tests unitaires (Run No Evil) |
| `ci/`                          | scripts de la CI : compilation, annotations, captures d'écran |
| `store/`                       | fiche du Connect IQ Store (`listing.md`) et ses images : GIF animés et PNG de secours |
| `tools/store/`                 | génération des images du store (voir plus bas) |

## Images du store

Les captures du store sont celles du vrai jeu, dans le simulateur (Forerunner 570 42 mm, écran de
390 px affiché pixel pour pixel). Une version scriptée (`tools/store/app`) joue des scènes avec le
`GameModel` et le `GameRenderer` du jeu, image par image ; l'histoire, l'atelier, le menu principal, l'écran
de fin, le titre et la glance sont aussi les vrais écrans du jeu (l'atelier et le menu sont de vrais `Menu2`,
posés par-dessus le temps de leurs images). `tools/store/capture.ps1` les capture sans cliquer ni toucher
au clavier. Huit captures, par ordre d'importance : viser en se tournant, un niveau de chacun des 4 mondes
de l'Aventure, une caisse et son pouvoir (la bombe), le boss du labo et la victoire, une attaque de dos,
une page d'histoire puis l'atelier, un nouveau record, la glance puis le menu principal. Le hero
(1440 x 720) est dessiné par le `WorldArt` du jeu sur un écran simulé de cette taille : les 4 mondes côte
à côte, en 24 tuiles capturées puis recollées. Sous Windows, avec le SDK et Pillow :

```sh
python tools/store/make_store.py          # captures (environ 4 min par passage) puis store/screen-*.gif / .png et store/hero.png
python tools/store/make_store.py resume   # reprend une capture interrompue, sans refaire les images gardées
python tools/store/make_store.py screens  # recompose les GIF et le hero à partir des images gardées
python tools/store/make_art.py            # couverture et icônes, dessinées avec les formes du jeu
```

Pour Lick Attack!, les mêmes outils écrivent dans `cute/store/` (images intermédiaires dans
`tools/out/store-cute/`). `make_art_cute.py` dessine aussi l'icône de lancement
(`cute/resources/drawables/launcher_icon.png`) :

```sh
python tools/store/make_store.py cute     # captures puis cute/store/screen-*.gif / .png et cute/store/hero.png
python tools/store/make_art_cute.py       # couverture, icônes, icône de lancement (world_cute.py)
```

Le simulateur peut prendre du retard si le PC travaille à côté : une image affichée en retard est
rejetée, et la scène est rejouée (jusqu'à 4 fois) pour la compléter. Mieux vaut laisser le PC au repos
pendant la capture.

Les images respectent les limites relevées sur le forum Garmin : 150 Ko par capture, 300 Ko pour la
couverture, 1,5 Mo pour le hero. Une capture trop lourde perd des images (réglage `thin` de `make_store.py`) :
les décors de Lick Attack! coûtent plus cher que ceux de Zombie Shooter FPS.
