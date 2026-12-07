# Crossings

Ouvrir `/crossings` (les anciennes commandes `/oche` et `/ocheck` restent valables). Les identifiants internes `ZoneGate` et le préfixe réseau restent inchangés.

## Version 1.10.3 : /oche clean vide toute la carte

- Après `/oche clean`, la carte est entièrement noire, même sur les lieux que la fiche d'un MJ vous apprend. Seuls ce que vous parcourez ensuite, et ce qu'un MJ vous apprendra ensuite, s'ouvrent à nouveau. Les noms de la fiche du MJ restent connus.
## Version 1.10.2 : l'univers en haut de la carte

- La carte du joueur (M) n'a plus de vue « Tout ce que je connais », qui posait ensemble des continents de mondes différents.
- Le menu du haut liste chaque **univers**, puis ses continents en retrait, puis les continents qui ne sont dans aucun univers. Un univers ne montre que ce qu'il range : ses continents et les pays posés directement dedans.
- Clic droit pour remonter : région, pays, continent, puis univers. Un continent hors de tout univers est le plus haut niveau de son monde.
- `/oche clean` remet la carte du joueur à zéro (brouillard et noms appris par ce personnage). Les noms qu'un MJ vous a appris restent connus : c'est à lui de les faire oublier. L'ancien `/oche clean` des thèmes devient `/oche cleanthemes`.
## Version 1.10.1 : la liste de l'auteur fait foi

- **Connaissances** : l'auteur diffuse avec ses cartes la liste de qui connaît chaque région et chaque lieu. Reçue, elle fait foi : le joueur voit exactement ce que la fiche Connaissances de l'auteur indique, même s'il était déconnecté ou si des messages ont été perdus. Les cartes d'un auteur plus ancien gardent l'ancien fonctionnement.
- **Carte et brouillard** : un lieu dont on connaît le nom s'ouvre dans le brouillard, sans avoir à y marcher. Le reste de la région reste caché.
- **Réseau allégé** : le jeu ne laisse passer qu'environ un message d'extension par seconde. Les connaissances partent donc dans un petit paquet à part, prioritaire, sans aucun identifiant : les régions et lieux de l'auteur sont numérotés de la même façon des deux côtés, et chaque joueur tient en une ligne (son nom, puis un bit par région ou lieu, six par caractère). Une empreinte de la liste garantit que les numéros correspondent ; sinon le paquet est ignoré et l'état complet, qui porte les mêmes listes, fait foi, une seule fois par série d'envois (plus un message par nom). Les cartes ne sont plus diffusées en triple (groupe, guilde, canal) mais sur le seul canal global, et un joueur qui se connecte est servi par une diffusion commune au lieu d'un envoi complet chuchoté à chacun. Une diffusion identique déjà en route n'est plus recommencée.
## Version 1.10.0 : profils d'auteur

Les cartes (régions, pays, continents, univers, thèmes) appartiennent désormais à un **profil**, plus à un personnage. Le bouton **Profil** en haut à gauche du panneau permet de choisir son profil, d'en créer, de le renommer ou de le supprimer.

- Tous les personnages du compte réglés sur le même profil modifient et diffusent les mêmes cartes.
- Au premier passage, chaque personnage reprend un profil à son nom avec les cartes qu'il avait créées : rien n'est perdu ni converti.
- Un profil qui porte encore des cartes ne se supprime pas.
- La connaissance des noms et le brouillard restent propres à chaque personnage.
- Sur le réseau, l'état diffusé annonce son profil (ligne `AUTEUR`). Un client plus ancien l'ignore et range les cartes sous le personnage qui les envoie.
- **Connaissances** : les noms appris partent un par un et sont réessayés si le jeu les refuse (avant, au-delà d'une dizaine d'un coup, ils étaient perdus mais notés « connus »). « Apprendre » renvoie aussi les noms déjà notés connus.
## Version 1.9.0 : les nouveautés des Contes Malveillants

Le noyau (`Core.lua`) est repris de l'overlay Les Contes Malveillants ; ce qui est propre à Omega tient dans `ZG.Host`. Là où la suite de ce fichier dit autre chose, cette section prime.

- **Continents et univers** : un continent range des pays, un univers réunit des continents (menu « Univers » de la fiche Continent). La planche de l'univers n'existe que dans l'overlay.
- **Contour de région, portes, bâtiments, pièces et étages** : un lieu naît avec sa zone. Les étages se distinguent par l'altitude que donne le serveur Epsilon.
- **Carte des zones** dans le panneau : sommets à déplacer, à insérer et à souder entre deux zones.
- **Carte du joueur** (M) : continent, pays, région, bâtiment. Elle montre votre position ; les noms sont dans l'infobulle.
- **Brouillard** : on ne voit que ce qu'on a approché à moins de 60 yards. Les MJ du Journal de quête et les auteurs d'une région voient tout. Réglages dans `Core.lua` : `ZG.BROUILLARD` et `ZG.RAYON_DE_VUE`.

## Pays, régions, lieux et passages

- **Pays** : un classeur qui range les régions dans la colonne de gauche. Il n’apparaît jamais dans la bannière. Supprimer un pays conserve ses régions, qui passent dans « Sans pays ».
- **Région** : la base de données de la zone. Elle porte son nom, sa bannière par défaut, la révélation de son nom, ses **lieux** et ses **passages**.
- **Lieu** : un nom (par exemple « Le bois des Anciens »), une bannière facultative (sinon celle de la région), une action au passage (message, commande ou aura, à l’arrivée et / ou au départ), un sort Arcanum et la révélation de son nom.
- **Passage** : uniquement de la géométrie, un **passage droit** ou un **périmètre libre**, posé à la position du personnage. On choisit le lieu atteint **en entrant** (côté vert, ou intérieur du périmètre). Un passage droit a aussi un lieu atteint **en sortant** (côté rouge), qui peut être **aucun** et appartenir à n’importe quelle autre de vos régions. Un périmètre n’en a pas : ce qu’on trouve en le quittant dépend du périmètre voisin, de l’autre côté de la frontière commune. La bannière affiche « Région / Lieu » du lieu atteint.

Un franchissement quitte le lieu de départ (action et sort Arcanum de départ), puis entre dans le lieu d’arrivée (bannière, son, action et sort d’arrivée). Sans lieu d’arrivée, seul le son de sortie du lieu quitté est joué. Plusieurs passages peuvent mener au même lieu : ses effets sont réglés une seule fois.

Dans la colonne de gauche, pays, régions et « Sans pays » se replient et se déplient comme un accordéon (bouton +/−, mémorisé par personnage) ; la recherche déplie tout. Glisser une région sur un pays l’y range, sur « Sans pays » la retire de son pays, sur une autre région la range dans le même pays.

Toute création (pays, région, lieu, passage) ouvre d’abord une fenêtre qui demande le nom ; rien n’est créé avant **Créer**. Un clic droit sur un pays, une région ou un lieu ouvre un menu : ouvrir, créer dedans, supprimer. Supprimer une région qui contient des lieux affiche un tableau : pour chaque lieu, une autre de vos régions où le ranger, ou « Ne pas garder » (avec « Tout affecter à » pour tout régler d’un coup). Rien ne change avant **Exécuter** ; les passages de la région sont supprimés, ceux d’autres régions qui menaient aux lieux déplacés continuent de fonctionner.

La fiche d’une région a trois onglets : **Lieux**, **Passages** (tracé en direct, largeur ou points du périmètre, lieux d’entrée et de sortie, déplacement, duplication) et **Bannière et découverte**. La fiche d’un lieu a quatre onglets : **Bannière**, **Effets**, **Sort Arcanum** et **Découverte**. La recherche ne porte que sur les noms connus du joueur. Les champs sont enregistrés automatiquement. Les suppressions demandent confirmation. Les paramètres d’un autre auteur restent en lecture seule. La fenêtre s’adapte à la taille de l’écran.

**Reprise de l’existant** : au chargement, chaque ancien checkpoint devient un lieu (son nom d’entrée, sinon son nom) et un passage « Passage vers … » qui y mène. Si un nom de sortie était rempli, il devient un second lieu atteint en sortant. Les checkpoints d’un même village (même nom, même bannière) partagent un seul lieu. Les noms déjà révélés aux joueurs restent connus. Les checkpoints reçus d’un auteur dont l’addon n’est pas à jour sont convertis de la même façon. En revanche, un joueur dont l’addon n’est pas à jour ne reçoit plus les passages : tout le monde doit passer à la version 1.7.0.

`Tests/panel-test.js` charge le vrai cœur et vérifie les pays, régions, lieux, passages, liens entre régions, la découverte, la recherche sans révélation de noms inconnus, les droits et la confirmation de suppression. `UI_Style.lua` applique une palette bleu-gris et bronze uniquement aux éditeurs de ce module.

## Atelier des bannières

Ouvrir `/crossings`, puis **Atelier des bannières**. La galerie propose 42 modèles sur sept pages : six compositions initiales, douze paysages (dont les quatre saisons en forêt) et six univers de jeu originaux, puis huit thèmes sobres inspirés des ambiances de jeux vidéo, quatre thèmes asiatiques et six du Moyen-Orient. Les flèches de la galerie changent de page ; cliquer sur une vignette ouvre un brouillon dans le builder. Le bouton « + » et « Dupliquer » ouvrent aussi un brouillon, sans création automatique. Personnaliser et nommer le thème, puis cliquer sur **Créer le thème** pour l’enregistrer dans la bibliothèque. **Abandonner le brouillon** ou fermer l’atelier ne crée rien. Les brouillons ne sont ni sauvegardés ni synchronisés ; sélectionner un thème existant quitte également le brouillon. Les compositions sont propres à Omega ; les anciens thèmes restent disponibles.

Choisir un thème dans la bibliothèque, puis modifier sa typographie, ses couleurs, ses ornements, sa composition, sa largeur, son animation, sa position et ses sons. Les changements sont enregistrés automatiquement. Assigner ensuite le thème à une région ou à un lieu dans le panneau Crossings.

L'aperçu permet de changer le texte et le fond, de rejouer, de mettre en pause et de parcourir l'animation. **Voir en jeu** affiche une démonstration agrandie au centre de l’écran, au-dessus de l’éditeur (strate TOOLTIP), sans modifier les bannières de franchissement ni le thème enregistré. L'aperçu n'émet pas de son ; les boutons de test sonore sont explicites. L'historique Annuler/Rétablir concerne le thème ou le brouillon sélectionné pendant cette session ; Dupliquer prépare une copie indépendante à valider.

Les réglages supplémentaires sont transmis avec les thèmes. Les anciens messages restent lisibles ; tous les participants doivent disposer de la version 1.4.2 pour voir les nouvelles compositions.

Les 42 fichiers TGA de `Media/Designs` sont les textures utilisées en jeu. Les SVG sont leurs sources ; `Tools/designs.js` permet de les reconstruire avec Sharp. `Tools/gallery.js` produit la planche d'aperçu. Aucun atlas d'animation ni cache de génération n'est nécessaire.

Les tests de `Tests` vérifient les opérations sur les thèmes, l'aperçu indépendant, l'historique, le démarrage de l'éditeur et la compatibilité des échanges. La validation visuelle finale doit être faite dans le client de jeu.

Le bloc titre/sous-titre est centré verticalement. Le décor adapte sa hauteur au texte et sa largeur à partir du minimum choisi. Les paysages réservent leurs côtés aux arbres, reliefs et emblèmes. Les textures sont chargées à la demande.


Le tracé en direct garde le personnage au centre, flèche toujours vers le haut : c’est le décor qui tourne. Tant que le tracé est affiché, la minimap du jeu sert de fond à la même échelle (zoom choisi pour montrer tout le passage) et pivote avec le personnage ; elle reprend sa place et ses réglages à la fermeture. Un passage droit montre une flèche verte « ENTRÉE » et une flèche rouge « SORTIE ». Les sommets d’un périmètre sont numérotés et le prochain segment apparaît en pointillés pendant la construction. La distance est calculée jusqu’au segment ou au contour, avec un statut de position.

La touche de la carte du jeu (M par défaut) ouvre la **carte du pays** où vous vous trouvez : toutes ses régions, une couleur chacune, avec leur nom (« ????? » s’il est inconnu). Un clic sur une région ouvre sa carte : ses lieux remplis de couleur et nommés, et les passages droits ; un clic droit sur la carte revient au pays. Le menu de l’en-tête indique le pays affiché, par défaut celui où vous êtes, et permet d’en choisir un autre (les régions sans pays sont sous « Sans pays »). Tant que c’est le pays où vous êtes, la carte vous suit si vous en changez. Volontairement, rien n’y indique où vous vous trouvez. Molette pour zoomer autour du curseur, glisser pour déplacer, **Vue d’ensemble** pour recadrer. **Carte du jeu** passe à la carte habituelle, qui porte un bouton **Carte de région** pour revenir. Les raccourcis du joueur ne sont pas modifiés : Crossings pose une surcharge, retirée quand le module est coupé. Pendant le tracé en direct, seul le terrain de la minimap passe dans le cadre du tracé : son cadre et ses boutons (zoom, addons) restent dans le coin de l’écran et restent utilisables, puis tout reprend sa place. Commandes : `/oche carte`, `/oche savoir` (Connaissances), `/oche auras` (auras des passages), `/oche clean` (remet votre carte à zéro : tout repasse dans le brouillard, y compris les lieux qu'un MJ vous a appris, et les noms appris par ce personnage sont oubliés ; les noms de la fiche d'un MJ restent connus), `/oche cleanthemes` (retire les thèmes de galerie de la bibliothèque, l'ancien `/oche clean`).

Le panneau **Connaissances** (bouton de l’en-tête, `/oche savoir`, ou **Gérer les connaissances…** depuis une région ou un lieu) apprend des noms par lots. À gauche, on coche les joueurs : ceux qui connaissent déjà un nom, les membres connectés du groupe ou du raid (**Tout le groupe**), et ceux ajoutés par leur nom, utile hors groupe. À droite, toutes vos régions, repliées en accordéon : le **+** (ou un clic sur la rangée) déplie une région pour montrer ses lieux, et une recherche déplie tout ce qui correspond ; **+ ses lieux** coche une région et tous ses lieux, et la déplie. Chaque nom indique combien des joueurs cochés le connaissent déjà. **Apprendre** et **Faire oublier** s’appliquent immédiatement, sans renvoyer ce qui est déjà dans l’état voulu. Un joueur qui ne connaît pas un nom voit des « ????? » à sa place, pour la région comme pour le lieu. Le personnage auteur connaît toujours les noms.

La détection conserve le dernier côté stable dans la marge du bord des périmètres : une traversée lente déclenche désormais les effets une seule fois. Sortir latéralement d’une ligne, changer d’instance ou désactiver un passage réinitialise son état et libère ses lieux. `Tests/crossing-test.js` vérifie les bannières, sons et actions dans les deux sens, la sortie vers un autre lieu ou vers aucun, les passages enchaînés, les hésitations au bord et les contrôles de direction.

## Sort Arcanum du lieu

Dans la fiche d’un lieu, l’onglet **Sort Arcanum** lie un sort Arcanum (SpellCreator) au lieu. Il est lancé dès que le joueur y arrive, quel que soit le passage emprunté (y compris à la connexion ou après un `/reload` à l’intérieur d’un périmètre). Il est retiré quand le joueur quitte le lieu, change d’instance, ou quand le passage qui l’y a mené est désactivé ou supprimé. Cela sert par exemple à changer le ciel ou l’ambiance d’un lieu.

Arcanum ne sait pas annuler un sort en général : renseignez un **sort de départ** qui défait l’effet. Au départ, le sort d’arrivée encore en cours est interrompu, puis le sort de départ est lancé. Sans sort de départ, l’effet suit sa propre durée. Utilisez de préférence le **coffre de phase** : un sort du coffre personnel n’existe que chez son auteur. Si le coffre de phase n’est pas encore chargé, le sort est relancé automatiquement dès qu’il devient disponible. **Tester** lance le sort immédiatement.

Pendant que le joueur est dans le lieu, un petit cadre déplaçable « Effet de région » propose **Retirer**, puis **Remettre**. Sans sort de départ, il propose seulement **Relancer**. L’auteur peut désactiver ce choix. `Tests/arcanum-test.js` vérifie l’arrivée, le retrait, la remise, le départ, le changement d’instance, le chargement du coffre, les passages droits, les passages vers un autre lieu, la synchronisation et la conversion des anciens checkpoints.

## Frontières entre périmètres

Un périmètre compte jusqu’à 1500 sommets. Chaque sommet est un point de frontière ; **Nommer un sommet** lui donne un nom facultatif (« Gué du Nord »), affiché en bleu sur le tracé. Pendant la construction d’un périmètre, **Reprendre une frontière…** propose vos autres périmètres de la même instance, puis un point de départ, un point d’arrivée et le chemin à suivre le long de leur contour : dans un sens ou dans l’autre, y compris par la fermeture d’un contour validé (47 → 1 → … → 6). Tout le tronçon est ajouté à la suite du tracé, aux coordonnées exactes et avec les noms des sommets : les deux zones se touchent sans trou ni chevauchement. **Gérer les frontières…** (panneau et fenêtre de tracé) nomme un tronçon de son propre contour (« Frontière Nord », du point 47 au point 6, par l’un ou l’autre chemin) avant même qu’un voisin existe ; il apparaît en bleu clair sur le tracé, est transmis aux autres joueurs, et figure en tête de « Reprendre une frontière… », qui préremplit alors les deux points et le chemin. Un nouveau périmètre libre démarre vide. S’il existe des frontières déclarées dans l’instance, la fenêtre de tracé propose aussitôt d’en **partir** : le tronçon devient le début du contour, renuméroté à partir de 1 (47 → 1 → … → 7 devient 1 → 2 → … → 8), et **Inverser** permet de partir de l’autre extrémité. On poursuit ensuite le tracé à la main. Franchir cette frontière commune est un passage direct de A vers B : une seule bannière (celle de B), un seul son, l’action de départ de A puis l’action d’arrivée de B.

Le tracé crée ses sommets à la demande, n’affiche les numéros que jusqu’à 30 points (les noms toujours) et ne dessine pas les segments hors du cadre. L’état est envoyé morceau par morceau au rythme toléré par le jeu : un grand périmètre peut mettre une à deux minutes à arriver chez les autres joueurs ; une modification plus récente remplace un envoi encore en attente.

## Formes

Deux formes restent disponibles : **passage droit** et **périmètre libre**. Le cercle a été retiré. Au chargement, chaque ancien cercle devient un périmètre fermé de 16 points, avec le même centre et le même rayon. Un cercle reçu d’un auteur dont l’addon n’est pas à jour est converti de la même façon.
