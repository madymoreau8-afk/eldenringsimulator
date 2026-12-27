# Glasmorne

Jeu d'action-exploration exigeant pour Roblox : monde ouvert, six gardiens, treize armes. C'est une création originale (nom, île, boss, armes, musique). Le genre s'inspire des soulslikes ; rien n'est repris d'Elden Ring, car Roblox supprime les copies de licences.

## Le mettre sur ta place « elden ring »

1. Télécharge `dist/Glasmorne.rbxl` et ouvre-le dans Roblox Studio.
2. Teste avec **F5**. L'île se construit toute seule au démarrage.
3. **File → Publish to Roblox As…**, puis choisis **uniquement** l'expérience « elden ring ». Publier remplace le contenu de la place choisie ; les autres expériences ne bougent pas.
4. **Game Settings → Security → Enable Studio Access to API Services** pour tester la sauvegarde depuis Studio.

L'ancienne version de la place reste récupérable dans **Creator Hub → Place → Version History**.

## Commandes

| Action | Clavier / souris | Manette |
|---|---|---|
| Attaque légère / lourde (maintenir : charger) | Clic / F | R1 / R2 |
| Garde, parade au bon moment | Clic droit | L1 |
| Esquive / saut / course | Espace / V / Maj | B / A / L3 |
| Compétence / chant / changer de chant | Q / C / X | L2 / croix haut / croix gauche |
| Fiole / verrouiller / interagir | R / Tab / E | X / R3 / Y |
| Monture / arme secondaire | G / T | croix bas / croix droite |
| Le Glas (Résonance III) | Z | L1 + R1 |
| Sac / carte | I / M | Start / Select |

Les touches désignent des positions QWERTY ; en jeu, l'aide affiche la lettre de ton clavier (AZERTY : Q devient A, Z devient W). Sur mobile, les boutons apparaissent seuls.

## La boucle

Frapper, parer et esquiver au dernier instant remplit la **Résonance**. Trois paliers libèrent **le Glas**. Les ennemis laissent des **Échos** : on les dépense en niveaux et en forge, on les perd en mourant, on les récupère là où on est tombé. Trois gardiens ouvrent la cité centrale. Après la fin, chaque **cycle** rend l'île plus dure et plus généreuse. À la **Treizième Heure**, tout frappe plus fort et rapporte double.

## Régler le jeu

| Quoi | Où |
|---|---|
| Vitesses, endurance, Résonance, délais | `src/shared/Config.luau` |
| Armes, objets, ennemis, quêtes, régions | `src/shared/Defs/` |
| Relief, routes, bâtiments | `src/shared/World/` |
| Sons personnels (remplacer les sons intégrés) | table `CUSTOM` de `src/client/Controllers/Audio.luau` |

Pour figer l'île dans la place et accélérer le démarrage, barre de commande de Studio : `require(game.ServerScriptService.Server.Bake)()`.

## Construire et tester

```bash
rojo build default.project.json -o dist/Glasmorne.rbxl
```

```bash
lune run tests/server.luau
```

```bash
lune run tests/client.luau
```

`tests/client.luau` fait jouer serveur et client ensemble dans un faux moteur : combat, treize armes, défense, monture, menus, six gardiens, mort. Il ne remplace pas un essai dans Studio.
