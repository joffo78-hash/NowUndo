# Dripsody (ex-NowUndo) — mémoire de projet pour Claude

> **Résumé à jour au 9 déc. 2026.** L'historique complet (toutes les sessions du 16 nov. au 9 déc.,
> décisions, causes de bugs, détails de chaque fonction) est dans **`docs/HISTORIQUE.md`** : le lire **seulement** pour la partie
> touchée (chercher le mot-clé : `grep -n "Slicer" docs/HISTORIQUE.md`), pas en entier (185 Ko).
> À chaque fin de tâche : ajouter **quelques lignes** dans « Journal récent » ci-dessous ; quand il dépasse ~40 lignes, déplacer les
> plus anciennes dans `docs/HISTORIQUE.md`.

Looper 8 instances synchronisées pour **REAPER** : un JSFX (moteur audio) + scripts Lua (Launchpad, Twister, MIDI Learn, 8Waves,
Scenario / Rushes, SL25, ponts web) + une télécommande web (`NowUndo.html`).
**Utilisateur** : francophone (tutoiement), musicien, teste tout lui-même dans REAPER (Windows, buffer 128 ; portable Realtek + ASIO4ALL
= « pires conditions » ; vieille machine i7-3770K pour le CPU).

## Branches

- **`dripsody-dev3`** = branche de travail courante (le 9 déc. au soir, identique à `claude/elegant-ritchie-w1eber`) (créée le 9 déc. depuis `claude/magical-carson-398z7u`, qui contient TOUT :
  `dripsody-dev2` + éditeur d'effet, inhibe groupe, claviers, rushes `xgrid` / `drop`, dub D...). Le dépôt se clone à part
  (le dossier REAPER de l'utilisateur n'est pas un dépôt git).
- `claude/magical-carson-398z7u` (7-9 déc.), `dripsody-dev2` (6-8 déc.), `ccr-f1fd7d65-mh4fv4` (5-6 déc.), `dripsody-dev` (2-5 déc.) :
  figées, ne plus y écrire. (`claude/magical-pasteur-gox6po` = 1re version de l'éditeur d'effet, remplacée.)
- **`dripsody-dev`** = ancienne branche de travail du 2 au 5 déc. (créée depuis `nowundo-sends`, qui contient TOUT : `main`, `nowundo-v3.26`,
  `nowundo-v3.27`, `nowundo-dashboard` en sont des ancêtres). Les anciennes branches sont figées, ne plus y écrire.
- `main` = paquet ReaPack publié (1er nov., très ancien). **Ne jamais fusionner sur `main` sans l'accord de l'utilisateur** (la fusion
  publie le paquet ReaPack « Dripsody »).
- Le dépôt GitHub a changé d'adresse : `https://github.com/joffo78-hash/NowUndo.git` (le push marche, message « moved » sans gravité).

## Nom

Renommé « **Dripsody** » le 24 nov. : seuls les textes **affichés** changent. Identifiants internes = « NowUndo » / « nowundo »
(ExtState, gmem `nowundo_sync`, dossiers `Data/NowUndo_*`, **noms de fichiers**, préfixe `NU_`) : **ne jamais les renommer** sans demande.

## Où est quoi

- `NowUndo/NowUndo_V3.27.jsfx` : **JSFX courant** (les V3.19..3.26 ont été supprimées le 2 déc., voir l'historique git).
- `NowUndo/NU_DropCapture.jsfx` (drop), `NU_MidiTap.jsfx` (tap MIDI posé avant l'instrument d'une entrée), `NU_Clavier.jsfx` (piste
  Clavier → bus MIDI n), `NU_SH.jsfx` (S&H rapide, posé / retiré tout seul par `nowundo_mod.lua`), `NU_Drummer.jsfx` (batteur MIDI façon Drummer de Logic, à poser avant un instrument de batterie ; styles appris dans `NowUndo/Drummer/*.txt` → local `Data/NowUndo_Drummer/`, faits par `tools/drum_learn.py`), `master_synchro` (**MSV3**, seul maître de la synchro + Auto-Tempo), `Effects/NU_*.jsfx` (effets du pack, MIT ; **`NU_Spectral`** = freeze spectral + décalage des aigus, FFT).
- `NowUndo/Scripts/V3.21/` (nom historique) :
  | Fichier | Rôle |
  |---|---|
  | `virtuallaunchpad_main.lua` | Launchpad Mini MK3 + fenêtre + serveur web. Cœur : pages, groupes, routing, FX, sends aux, instruments / claviers, drop, file `NowUndo_VLcmd/q`. |
  | `Virtual_Launchpad_secondary.lua` | Miroir (n'écrit jamais sur les pistes). |
  | `Virtual_Launchpad_routing.lua` | Miroir **pages 2 + 3 fixes**, empilées (9 déc.). |
  | `twisterinoutreset.lua` | Midi Fighter Twister (pages 1..9, 7a..7d Custom, 9 = Looper). |
  | `nowundo_midi_learn.lua` | MIDI Learn (onglets, une cible par looper) + raccourcis clavier + MIDI des rushes. |
  | `NowUndo_8Waves.lua` | 8 formes d'onde interactives + colonne des entrées + sends + import audio + piano roll + édition MIDI dans REAPER. |
  | `NowUndo_Scenario.lua` | Scénarios + **Rushes** (langage de macros, pages a..z de la page 4 du Launchpad). |
  | `NowUndo_Twister_Web.lua` | Pont web : onglets Twister / Loopers / **Dashboard** / **Slicer**. |
  | `NowUndo_SL25.lua` | Station Novation SL MkII. |
  | `NowUndo_Performance.lua` | Enregistrement d'un concert + découpe par cycle + grille alignée (après coup). |
  | `NowUndo_VirtualPedalBoard.lua`, `NowUndo_Latency.lua`, `FX_Router_v2.lua`, `NowUndo_Setup.lua` (paquet ReaPack) | |
  | `NowUndo.html` | Télécommande web (va dans `reaper_www_root`). |
- `tools/` : bancs de test (voir en bas). `docs/HISTORIQUE.md` : tout le détail.

## Pistes du projet de l'utilisateur

1 inputs · **2-9 entrées** (container 1 = instrument + tap, puis 4 containers d'effets = slots FX 1-4) · 10 MSV3 · **11-18 loopers** ·
**20-23 aux** (sends, `aux_track_first = 20`) · pistes « Clavier n » en fin de projet (créées par le bouton CLAV).
Pistes 2-9 / 11-18 **armées en monitoring** (`I_RECMODE` 2) : c'est l'armement qui fait passer le signal → **ne jamais désarmer une piste armée**.

## Protocoles

**gmem `nowundo_sync`**, bloc looper/part `b = 1000 + i*600 + part*200` (i 0..7, part 0..2) :
`+2` état (0 stop, 1 rec, 2 play, 3 dub, 4 replace, 5 auto-rep, 6 multiply, 7 attente, 8 sync) · `+8` mode (1 slicer, 2 one-shot) ·
`+17` rev · `+18` pp · `+19` fdbk · `+20` dégradation · `+21` stéréo · `+22` out vol · `+24` cloud · `+25` fraction BR · `+42` part active ·
`+43` auto · `+44/+45/+46` In / largeur / longueur · `+47` pos % · **`+48` commande, `+49` argument** · `+50..149` forme d'onde ·
`+155` BPM estimé · `+156..158` warp · `+159` dub A/D · `+160..162` édition In/Out (cmd, args) · `+172/+173` VU · `+178/+179` zone Cloud ·
**`+180/+181`, `+195/+196`, `+197/+198`** = 3 boîtes paramètre/valeur · `+182..184` sync maître · `+186` srate · `+189` BR on · `+194` BR mix · `+199` mute.
Bloc plein → zone en plus **`112000 + (i*3+part)*20`** : +0 lissage LFO · +3 gamme · +4/+5/+6 In/Out fictifs (looper vide) · +7 one-shot ·
+8 slice density · +9 MIDI live · +10 nb de notes · +11 signature des notes ; `112000 + i*60 + 1/2` CPU (ms / étape) ·
`+12` compteur de clear · `+13/+14/+15` réglage bougé (id, compteur, valeur) · `+16/+17/+18` diag In/Out venus de REAPER (nb, Out, In) · `+19/+20/+21` Out % / In % / BR (valeur + 1, 0 = rien) poussés par `M.io_push_tick`.
Sliders modulables du looper : 76 In %, 77 Out %, 78 Beat Repeat on/off (réécrits seulement si l'état réel change par une autre voie).
Ids publiés (`M.ID2P` de `nowundo_mod.lua`) : 59 fraction BR, 90/91 In/Out, 92 rev, 93 pp, 94 slicer, 95 cloud, 96 link, 97 warp, 98 BR.
Paramètres en plus : `110000 + (i*3+part)*60`.

Global : `0..24` Master Sync par part (`so = part*10` : `[so]` 1 maître looper / 2 Host, `[so+2]` période, `[so+3]` phase en samples) ·
`100+i` vivant · `130+i` battement · `921` battement MSV3 · `917-919` Auto-Tempo · `950/951` heure de l'appui + adresse cible (REC calé) ·
`955-959` latence / calibration · `300.. / 380-397` drop · `1000000` import (LD_BASE) · tableau de bord du Launchpad : `6000+i` groupe,
`6010+i`/`6020+i` sources, `6030+i` FX looper, `6040+n` FX entrée, `6050+n` in mute, `6060/6061` sélection (clavier), `6062` entrée
sélectionnée, `6063` mode IN, `6070+L` mode Width du Twister, `6098/6099` aux, `6100..` sends loopers, `6164..` sends entrées, `6228..` aux→looper ·
**`200000 + i*300`** table rythmique du looper pour le batteur (+0 compteur, +1 nb de pas, +2 part*10, +3 joue, +10.. graves, +140.. aigus) · `116000..123999` copie Slicer (cmd 41) · `125000..125539` presse-papiers Slicer, `125990-992` fichiers · `126000 + (i*3+part)*4` fenêtre In/Largeur retenue par le Twister en mode Launch (+0 présent, +1 In, +2 largeur ; 8Waves l'affiche en fantôme gris) · `129900+n` mode MIDI de l'entrée,
`129910+n` cible clavier, `129930`, `129940+n` canal, `129960+n` contrôleur actif, `129970+n` All Notes Off (compteur) · `130000` anneau du tap · `150000 + L*3000` piano roll · `180000` édition MIDI.

**Commandes (+48)** : 1 rec/dub · 2 clear · 3 stop/play · 4 reverse · 5 ping-pong · 6 slicer · 7 cloud · 8 link · 9 replace (→ auto-replace si
Auto) · 10 auto-replace · 11 clear full · 12 part · 13 multiply · 14 undo · 15 redo · 16 restart · 17 re-rec · 18 one-shot (une passe) ·
19 auto · 20 speed step · 21 pitch step · 22 full loop · 23 quantise · 24 reset · 30 exclu · 31/32 import · 33 beat repeat · 34-36 drop ·
37 mute · 38 warp · 39 dub A/D · 41 copie slicer · 42/43 copier/coller slicer · 44 clear all slicer · 45 quitter one-shot (boucle arrêtée) ·
47 quantize des notes · 48 édition MIDI · **49 Auto intelligent** (arg 0 bascule, 1 ON, 2 OFF : looper vide = REC en attente d'un signal, boucle = Auto-Replace, OFF = sortie / annulation ; 19 = Auto brut, gardé pour Scenario / rushes) · **50 Reverse intelligent** (arg 0 court : sort de l'AUTO REV sinon reverse on/off ; arg 1 long : AUTO REV) · **51 REC long** (prise vide annulée + mode REC>DUB, arg 1 on / 2 off) · **52 overdub pour cette prise** (rush `overdub`) · **53 bascule du mode REC>DUB** (arg 0 / 1 / 2, anti-rebond 0,3 s). Mode REC>DUB = **gmem 6090** (global, 6091 = anti-rebond) : sa surveillance (fin du 1er REC → overdub) est **dans le JSFX** (`rd_prev`, `rd_once`). **Paramètres (+180)** : 3 speed, 4 pitch calé, 5 mix, 7 fade, 19 fdbk, 20 dégr., 21 stéréo, 22 out vol,
26-28/35-41/62-64 cloud, 29 rec density, 49 preset slicer, 59 quant, 60 BR mix, 61 slicer mix, 65/66 warp, 67 dub A/D, 68 lissage LFO,
69 pitch absolu, 70 gamme, 71 slice density, 72 loop beats.

**ExtState** : `nowundo_vl` (Launchpad) · `NowUndo_VLcmd/q` (commandes vers le Launchpad, lignes `nom\ttemps`) · `nowundo_tw` (Twister + web) ·
`NowUndo_MIDILearn` · `NowUndo_Scn` (`mcr` = déclenchements de rushes, `cx_<id>` rushes continus) · `NowUndo_Macros` (rushes : `set`,
lignes `M` / `L case id mode` / `P n nom`) · projet : `Dripsody_Dash`, `Dripsody_Perf`, `Dripsody_In`.
Modulation : `Dripsody_Mod` (registre), `nowundo_vl/mod_target`, `mod_sel`, `mod_state`, `mod_prev`. File Launchpad en plus : `mod_*`,
`mod_panel`, `mod_win`, `tpo_x2` / `tpo_d2` (rushes `xtpo` / `/tpo`).

## Règles absolues (répétées par l'utilisateur)

- **In / Out / Width** : mode **Width** = In et Out aimantés (commande d'édition 5) ; mode **Out** = In et Out **autonomes** (1 = In, 2 = Out,
  3 = Width). Sans notion de mode (MIDI Learn, rushes, 8Waves poignées, web) = autonomes. Erreur du 24 nov. (tout en 5) à ne pas refaire.
- **L'utilisateur est toujours prioritaire** : ne jamais écraser un réglage fait à la main. **Sends aux 100 % manuels** (rien d'automatique).
- **One-Shot ne relance jamais la boucle**, seul Play le fait.
- **Porte d'Auto-Replace basique** (seuil Auto Thresh), pas de comparaison avec la boucle ni de plancher de bruit.
- **Aucun message qui interrompt le jeu** (live) : diagnostics dans des fichiers `Dripsody_*_diag.txt` (dossier de REAPER) ou le bandeau.
- Groupes : un looper groupé fait suivre son groupe (mêmes règles partout : Launchpad, web, MIDI Learn, Twister, rushes).

## Pièges de code

- **EEL2** : noms insensibles à la casse (`cl_W` = `cl_w`) ; `min` / `max` = 2 arguments ; pas d'écriture scientifique (`1e12` interdit) ;
  parenthèses autour des branches `? :` qui contiennent des affectations ; une fonction doit être définie avant d'être appelée.
  Après chaque modif du JSFX : `python3 tools/eelcomment.py f.jsfx` et `python3 tools/eelorder.py f.jsfx`.
- **Lua** : 200 locales max au niveau principal (`python3 tools/lualoc.py f.lua`) : Scenario **192 = presque plein** (ranger dans `H._xxx` / `ED`),
  Launchpad ≈ 148 (`VL.*`, `LPF.*`), Twister ≈ 172 ; une `local function` n'est visible qu'après sa déclaration.
- `nowundo_mod.lua` est chargé par dofile (Launchpad + Twister) : même dossier que les scripts ; `[nomain]` dans Setup.
- `CU_KNOBS` / `CU_BTNS` / `CU_FAM_NAME` identiques dans `nowundo_midi_learn.lua` et `twisterinoutreset.lua`.
- Un seul Launchpad / FX Router (verrous `nowundo_vl/lp_hb`, `FXRouter/hb`).
- Web : **jamais de longue valeur en une requête** (`main.js` de REAPER regroupe tout : découper en morceaux).
- `PreventUIRefresh` toujours équilibré (pcall autour du code entre les deux).
- Un JSFX copié : **rouvrir le projet** ; un script : le relancer.

## Préférences de l'utilisateur

- Français simple, sans jargon ; il teste et revient avec des captures / fichiers de diagnostic.
- **Proposer des alternatives quand son idée n'est pas optimale**, avec une recommandation.
- Pas de réglage « +1 par clic » sur beaucoup de valeurs (menu ou champ) ; pas de boutons géants ; hiérarchie claire.
- Pas d'ergonomie « à l'envers » ; toujours un Retour arrière / Undo.
- **Livraison** : commit + push sur `dripsody-dev3`, PUIS copier soi-même les fichiers modifiés dans son REAPER portable
  `P:\nowundosoft\pas touche` (voir « Dossier REAPER local »), dire clairement ce qui n'a **pas** été testé dans REAPER
  (presque tout est testé au banc seulement) et ce qu'il doit faire (relancer un script, rouvrir le projet).

## Dossier REAPER local (`P:\nowundosoft\pas touche`, copie directe depuis le 5 déc.)

- Scripts `NowUndo/Scripts/V3.21/*.lua` → `Scripts/claude scripts memorisent leur place/` ; **sauf** `twisterinoutreset.lua` →
  **`twisterinoutreset (1).lua`** (seule copie locale).
- `NowUndo/NowUndo_V3.27.jsfx` → **`Effects/NowUndo/aNowUndo_V3.6`** (seule copie locale, sans extension) ; `NU_*.jsfx` → `Effects/NowUndo/`.
  REAPER affiche le looper sous « js fx addons/mises à jour du 19 octobre/aNowUndo_V3.6 » (dossier introuvable : il le retrouve par le nom).
- `NowUndo.html` → `reaper_www_root/` ; `CLAUDE.md` → racine du dossier ; diagnostics `Dripsody_*_diag.txt` à la racine.
- Ne jamais recréer `NowUndo_V3.27.jsfx` ni `twisterinoutreset.lua` en local. **Avant d'écraser** : le fichier local doit être égal à
  HEAD du dépôt (`if ! diff -q --strip-trailing-cr <(git show HEAD:f) local; then echo STOP; exit 1; fi`), sinon demander ;
  sauvegarde dans le scratchpad avant chaque copie.
- **P: est un pCloud Drive** (lecteur cloud) : tout accès disque y est lent. **Jamais de grosse lecture de fichier dans le fil audio**
  (JSFX : charger par petits morceaux, voir `lib_step` du batteur) ; samples des instruments **en local / en RAM** (sinon pics
  « RT longest-block » de plus d'1 s, clic + gel : vu le 6 déc. avec la batterie).
- Cette machine : Python seulement (**Lua via `pip install lupa`** depuis le 9 déc., `tools/luarun.py` ; **pas de node**) : Lua vérifié par `luabal.py` /
  `lualoc.py` et relecture, web testé dans le navigateur intégré (`python -m http.server` + faux `wwr_onreply`).

## État au 9 déc. 2026 (fait, NON testé dans REAPER sauf mention)

- **JSFX V3.27** : dub A/D, warp, slices « à l'oreille », Slicer (presets complets + fichiers + clear all, Slice Density ≠ Rec Density,
  grille stable après overdub, Auto = grille sur note tenue, Quantize Replace façon Echoplex), One-Shot refait, pitch lisse en Free,
  In/Out pré-réglables sur looper vide, Clear du maître garde la synchro, CAL / LAT, hasard propre à chaque looper, CPU allégé (bandeau CPU).
- **MIDI dans le looper** : entrées en mode AUDIO / MIDI, claviers (CLAV), tap avant l'instrument (container 1 des entrées), notes
  enregistrées / rejouées (reverse, BR, Slicer), bounce MIDI → audio, quantize des notes, vélocité × Out Vol, 1re note plus mangée au REC,
  doublons de note-on ignorés, piano roll dans 8Waves, **édition en direct dans l'éditeur MIDI de REAPER** (8Waves clic droit, item 17).
  *Premiers essais REAPER du 30 nov. : ça marche dans l'ensemble.*
- **Rushes** : cibles (`l1`, `g2`, `all`, `in1`), pages a..z, mode par pad (normal / toggle / gate), rushes continus (plages `a..b`),
  `*` / `*1/4` / `*2` quantisés sur le cycle du looper, **sur un looper vide = cycle du maître** (`rec, rec off *2` = 2 cycles puis sortie ;
  `rec, rec off *2, rev` = reverse juste après la sortie).
- **Web** : onglets Launchpad / Twister / Loopers / **Dashboard** (objets libres, grille fine, pages par appareil) / **Slicer**.
- **Sends aux** (manuels), page 1 du Launchpad IN / LOOPER, 8Waves complet, SL25, Performance (concert + grille alignée), paquet ReaPack préparé.
- **Modulation** (3-5 déc.) : `mlfo` / `mside` / `moff` / `mwin` / `mp` / `go tmod`, page Twister 10, panneau `dripsody_modulations.lua`,
  S&H (Lua jusqu'à 4 Hz, `NU_SH.jsfx` au-dessus, jusqu'à 20 Hz), cible = réglage touché dans REAPER ou bougé dans Dripsody.
  *Vérifié dans REAPER : LFO sur le pitch, base des JSFX.*
- **Tempo** : rushes `xtpo` / `/tpo` (×2 / ÷2, calés sur la phase du maître). **Dashboard** : boutons Preset Slicer 1..4, GATE tactile.
- **Batteur `NU_Drummer.jsfx`** (5-6 déc.) : batterie MIDI façon Drummer de Logic. 7 personnalités + **style appris** (18 styles tirés du
  Groove MIDI Dataset par `tools/drum_learn.py`, fichiers `Data/NowUndo_Drummer/*.txt` un nombre par ligne, **chargés en arrière-plan**
  dans une 2e banque), Discret↔Bavard, Fills (+ bouton Fill), Doux↔Fort, Swing, Humain, Variation, Cymbale.
  Horloge : **la boucle maître commande** (avant REAPER, même en lecture) ; temps par boucle = ceux de l'Auto-Tempo (×2 / ÷2 suivis) ;
  continue seul au Stop du maître (ou s'il disparaît) ; **s'arrête au Clear du maître** ; tempo joué affiché en gros ; voyant
  « DÉCALÉ » si la piste est calculée à l'avance. **Écoute des loopers** (étape 2) : table rythmique `gmem 200000 + i*300` publiée
  par chaque looper (graves / aigus par double-croche du cycle du maître), cases L1..L8, Réaction, kick Unisson / Complément,
  Bavard auto, fills quand les boucles se taisent. *Vérifié dans REAPER : calage sur la boucle (après « Prevent anticipative FX »).*
- **REAPER suit la boucle maître** (Launchpad) : Play calé (curseur au début de la mesure, départ au prochain temps 1 de la boucle),
  1re boucle → REAPER part à 0, verrou `VL.lock_tick` sur la mesure (> 40 ms, au plus 1 fois / 5 s), `VL.drum_tick` coupe le FX
  anticipatif sur la piste du batteur ; diagnostic `Dripsody_clock_diag.txt` ; chrono des fonctions (`NowUndo_Clock/prof = "1"`).
  Launchpad build **`6dec-pf2`**. *Vérifié dans REAPER : REAPER et boucle calés à ~6 ms.*

- **Ajouté du 7 au 9 déc.** (détail : historique, « Journal du 6 au 9 déc. ») :
  - **Rushes** : `drum` (batteur), `xgrid` (grille de sortie du REC synchro du MSV3, pads exclusifs), `drop` (DROP du Launchpad) ;
    Scenario lancé sans fenêtre au démarrage (`__startup.lua`). SYNC sur loopers vides = Host direct ; batteur sous Host.
  - **Launchpad** (build **`9dec-inst`**) : éditeur d'effet (appui long FX SLOT / SEND + Twister page 11), inhibe groupe partagé
    (pad GROUP tenu), REC long = REC>DUB (aussi looper vide, aussi MIDI Learn), RESTART long = tous, NORMAL / REVERSE / AUTO REV
    refait (une commande par looper et par cycle : `VL.queue_op`), page 3 orientée comme la page 2, miroir `Virtual_Launchpad_routing.lua`.
  - **Claviers** : l'entrée MIDI des pistes IN (choisie dans REAPER) définit le contrôleur ; en page 2, affecter une entrée coupe
    les autres entrées du même contrôleur (tous les loopers) et le contrôleur la joue (gmem `129960+k`) ; menu CLAV (entrées
    cochées) sauvé dans le projet (`Dripsody_Clav`, valeurs sans retour à la ligne). *Exclusivité testée par l'utilisateur : OK.*
  - **Twister** (**`3.18-web`**) : Link P/S en magenta qui pulse, Grain du pitch 20..2000 ms (log), Cloud Size 1..1000.
  - **Looper V3.27** : Multiply garde les notes MIDI ; **dub D** = tête neutre (vitesse 1, à l'endroit, tout le buffer, quelle que
    soit la lecture), collée dans la boucle dès l'écriture ; porte d'Auto-Replace publiée (gmem `114000 + i*3 + part`).
  - **8Waves** : AUTO REV orange, Auto-Replace vert (rien n'entre) / orange (ça enregistre). Batteur : 20 styles + percussions + fenêtre complète.

## En attente / à vérifier avec l'utilisateur

- Édition MIDI : IGNTEMPO accepté, action 40466 (zoom), `JS_MIDIEditor_ListAll` ; **question posée** : deux taps sur une entrée / clavier
  aussi en entrée MIDI de la piste (cause des notes en double) ?
- Reverse envoyé juste après une sortie de REC (`rec, rec off *2, rev`) : la boucle repart bien en reverse ?
- Enregistrer aussi **CC / pitch bend / aftertouch** (demandé, pas fait).
- ReaPack : 1re vraie installation (chemins `../../`, Setup, `__startup.lua`) ; modèle de projet ; notice.
- **5 déc., en attente de retours** : (1) **Out / In modulés** : poussés par le script (module `5dec-33`), à réécouter ; (2) GATE OK ;
  (3) S&H > 4 Hz : `NU_SH` apparaît bien en fin de chaîne et le réglage le suit ? (4) `xtpo` / `/tpo` OK ; (5) BR bien visé
  (plus Loop Quantize) ; (6) **question posée** : que doit faire une modulation de Loop Quantize ? (7) bandeau SURVEILLANCE avec un VST,
  `mside` sur un VST en container, page RC-505 (4a) disparue, son de l'IN1 dans le looper 2 (capture Routing).
- Essai CPU de l'utilisateur (`NowUndo_V3.28_CPU_Experiment_01`) : à fusionner à la main dans V3.27 (avis favorable, pas fait).
- **Batteur, à essayer dans REAPER** : écoute des loopers (étape 2 : réglages à l'oreille, Réaction, Unisson / Complément), chargement
  de style en arrière-plan, arrêt au Clear. **À faire** : étape 3 = piloter le batteur depuis Launchpad / Twister / rushes (Marche, Fill,
  personnalité, Bavard, Fills) ; batteur sur l'horloge de REAPER sans maître pour l'écoute ; si l'utilisateur veut garder le FX
  anticipatif : faire compenser l'avance par le batteur (le looper publierait sa position REAPER).
- **8 déc. (session éditeur d'effet + inhibe groupe)** : travail poussé sur `claude/fx-editor-1796554505` (2 commits : éditeur
  d'effet `8dec-fxed`, inhibe groupe `8dec-inhib`), **fusionné dans `dripsody-dev2`** (avance simple, accord de l'utilisateur).
  Fichiers envoyés à l'utilisateur, **pas copiés
  dans `P:`** (machine non reliée). À vérifier dans REAPER : appui long FX SLOT / SEND, page Twister 11, retour de page à la fermeture,
  Gate intact, pad GROUP maintenu → Twister sur le looper seul. **À faire si demandé** : appui long éditeur sur les pads de rushes
  qui allument un seul effet ; flèches de banque de la page 11 aussi sur le Twister matériel.
- **7-9 déc., à vérifier dans REAPER** (tout est au banc seulement) : dub D (tête neutre + collage immédiat), menu CLAV gardé après
  réouverture (`7dec-ckv2`), rush `drop`, rush `xgrid` (après réouverture du projet : MSV3 changé), couleurs Auto-Replace de 8Waves,
  inhibe groupe sur le vrai Twister (diagnostic `Dripsody_inhib_diag.txt`), patchs pages 2 / 3 (cause non confirmée).
  **Questions ouvertes** : la sélection sur la rangée IN doit-elle aussi déconnecter les autres entrées du même contrôleur ?
  Slicer aussi en tête neutre pour le dub D ? Rush `drop` : viser `l3` / `g2` plutôt que la sélection ?
- Idées en suspens (détail dans l'historique) : « tout est rush », « Quantize global », warp étape 2, miroir 8Waves sur le web,
  Net Session (Ableton Link via reablink), step séquenceur du Slicer, objets animés du Dashboard, onglet web Modulation,
  bouton Launchpad pour la page 10, autres gains CPU (tanh, passe-bas, `exp()`).

## Journal récent (ajouter ici, quelques lignes par tâche)

- **9 déc. (journée complète, détail : historique « Journal du 9 déc. »)** : réinjection L → L à 0 dB + compensation de niveau du pitch
  granulaire (`gr_agc`) ; All Notes Off au branchement d'un synthé (page 2) ; couleurs des groupes (1 orange, 2 bordeaux, 3 vert,
  4 magenta) ; Twister : couleur du looper, pastilles de groupe, Dub A/D + Gate dans le Custom, famille « mod » (page 10 Modulation),
  knob double (push tenu), noms de pages, instruments + favoris (EDITION FX, onglets FAVORIS / TOUS) ; miroirs du Launchpad sans
  modulation ; Dashboard : objets globaux, commande libre (knob), valeur par looper, **MIDI Learn depuis le web** (icône DIN, onglet
  Dashboard du MIDI Learn) + **retour MIDI** ; rushes `overdub`, pad AUTO, REPLACE gate ; courbe de fader en dB partout ;
  **8Waves** : `Q 1/8` à droite (gmem +25, sinon réglage Loop Quantize lu dans REAPER), pitch / vitesse en pastilles **à gauche**
  après l'étiquette (magenta ondulant en Link P/S), dub D = **fond métal brossé gris**. Tout est au banc seulement.
- **Fil à reprendre (9 déc. soir)** : (1) « Q » : `Dripsody_8waves_diag.txt` (9dec-q2, reçu) = gmem+25 **et** réglage Loop Quantize à 0 / 0 sur les 8 loopers (réglage trouvé, pas -1) → la lecture marche, les loopers sont en Free (neutre = pastille masquée) ; **confirmé OK par l'utilisateur (« Q ok »)** ; (2) knobs d'envoi aux du Dashboard : **confirmé OK par l'utilisateur (« 2 ok »)** ; (3) vrai retour MIDI des lignes Return classiques : **fait** (`RT.poll`, MIDI Learn `9dec-retour2`, banc `tools/tretour_classic.lua`, détail dans l'historique) — à tester dans REAPER ; (4) rendu du métal brossé et de l'ondulation : **confirmé OK par l'utilisateur (« 4 ok »)**.

- **9 déc. (soir)** : **Auto intelligent généralisé** = commande JSFX **49** (avant : décision dans `VL.auto_pad` du Launchpad seulement). Envoyée par Launchpad (pad AUTO), MIDI Learn, Twister (Custom), web (Dashboard), pédalier. **Scenario / rushes (`auto`) gardent la cmd 19 brute** (ils combinent `rec` / `replace` à la main). JSFX V3.27 à recharger (rouvrir le projet) ; bancs `tools/tauto_smart.py`, `trepgrp.py`.

- **9 déc. (soir, 2)** : **REC>DUB et Reverse/Auto Reverse généralisés** (JSFX cmd 50..53). MIDI Learn : appui long 1 s sur un REC / Reverse appris sans le Launchpad, cible « Rec -> Overdub (mode) » directe ; Twister Custom + web : boutons « Reverse » (intelligent) et **nouveau « REC>DUB (mode) »** (allumé = mode actif) ; rush `overdub` direct (Scenario) ; pédalier. Launchpad : LED du mode synchronisée sur gmem 6090. **Rushes `rev` / `pp` / `rec`** gardent leur logique explicite on / off. Banc `tools/trecdub.py` (19), `tretour_classic.lua` (14), `toverdub.lua`. JSFX à recharger (rouvrir le projet) ; le mode REC>DUB est écrit dans gmem par le Launchpad / MIDI Learn au démarrage (perdu sans eux).

- **9 déc. (soir, 3)** : **pads perso, étape 1** (projet : page 1 du Launchpad convertie en pads de rushes réagençables, valable aussi pour le Dashboard ; ordre convenu : 1 allumage + gestes, 2 page 1 d'usine décrite en rushes, 3 sauvegardes nommées + page par défaut + restauration, 4 ancienne page 1 gardée en secours). Fait : **options par pad de rush** (page 4 du Launchpad, `VL.popt_*`, ExtState persistant `NowUndo_Macros/opt` = `case<TAB>led<TAB>long<TAB>double`) : **règle d'allumage** `led` (`VL.LEDR` : rec, overdub, play, replace, multiply, auto, rev, autorev, mute, slicer, cloud, link, oneshot, recdub = état réel du looper visé), **appui long** (rush libre lancé après 1 s, le pad lance toujours son rush à l'appui), **double appui**, jamais sur un pad GATE ; clic droit sur un pad occupé = menu Allumage / Appui long / Double appui. Les rushes libres passent par la file `mtx` du Scenario (comme les objets « commande libre » du Dashboard). Limite : les options sont rangées par numéro de case côté Launchpad (un déplacement fait dans le Scenario ne les suit pas). **Dashboard fait aussi** : champ **Allumage** dans les propriétés d'un bouton de rush (`rush_N`) ou de commande écrite (`t:`), 10e champ facultatif de l'objet dans la disposition (`...,lab,led`, absent = disposition inchangée) ; règles du web = rec, overdub, play, replace, multiply, auto, rev, autorev, mute, slicer, cloud (calculées côté page avec l'état + les drapeaux du looper visé ; **link / oneshot / recdub** seulement sur le Launchpad), et retour MIDI du pont (`DB.LEDR`, `DB.ledmap`). Web **v4.16**. Bancs `tdash_led.js`, `tdash_bridge.lua`. **Reste** : étapes 2-4 (page 1 d'usine en rushes, sauvegardes nommées + page par défaut + restauration, ancienne page 1 en secours). Banc `tools/tpadopt.lua`. **Étape 1 testée par l'utilisateur dans REAPER : OK.**
- **9 déc. (soir, 4)** : **pads perso, étape 2 : page 1 du Launchpad personnalisable** (build Launchpad à recharger). Clic droit sur un pad des lignes 2-8 de la page 1 = menu : remplacer par un de tes rushes / par un rush écrit, Normal / Toggle / Gate, Allumage, Appui long, Double appui, Retirer, « Restaurer TOUTE la page 1 d'usine ». Réglages rangés dans ExtState persistant `NowUndo_Macros/p1o` (`VL.p1o_*`, cases 2000+(ligne-1)*8+col, pad d'usine gardé dans `VL.p1o.fact`, Ctrl+clic = retirer). Nécessite Scenario lancé pour exécuter les rushes. Limites : ligne 1 (statuts) non remplaçable ; **pads d'usine déplaçables** : menu « Mettre un pad d'usine ici » (kind `f` dans `p1o`, même bind / couleur / nom que l'original : Auto, Replace, sends aux, Reverse… gardent leur comportement) ; **page 1 pilotée par le Scenario** (build `9dec-p1scn`) : page de rushes « Launchpad 1 » (créée par Scenario au démarrage, flag `p1_page`) ; ses cases lignes 2-8 = pads de la page 1 du Launchpad (glisser un rush, mode n / t / g de la case, comme la page 4 ; gagne sur le clic droit ; `VL.p1o_lay` / `p1o_install`) ; **cases vides** (kind `x`, « Vider ce pad ») et **échange de 2 cases** (`VL.p1o_swap`, garde mode / allumage / long / double) ; miroirs non mis à jour. Banc `tools/tpage1.lua`. **Au banc seulement. Reste** : étape 3 (sauvegardes nommées + page par défaut + restauration), étape 4 (ancienne page 1 en secours).

- **9 déc. (soir, 5)** : **rush `inhib`** (Scenario) = inhibe groupe comme le pad GROUP tenu : `inhib` bascule, `inhib on` / `off` ; GATE = tant que tenu, TOGGLE = on / off ; état partagé `nowundo_vl/group_inhibit_ml` (déjà lu par Launchpad, MIDI Learn, Twister ; **ajouté au pont web**). Banc `tools/tinhib_rush.lua` (9). **Page 1** : glisser-déposer d'un rush sur la page 1 (`VL.drop_poll`, page « Launchpad 1 » créée par le Launchpad si absente, diag `Dripsody_drop_diag.txt`, build `9dec-p1drop4`), PAGE 1 tenue + pad = bascule Toggle / Gate, Gate sur pads d'usine simples. Au banc seulement.

- **9 déc. (soir, 6)** : **rush `mside` seul = mode non ciblé** : looper sélectionné → `mside` (arme, source = ce looper) → toucher / bouger le réglage (REAPER ou Dripsody) → relâcher / ré-appuyer pour valider ; même geste sur un réglage déjà modulé = retire la modulation. Code : `M.touch_probe` / `M.side_pick` (nowundo_mod), `mod_sidemode_*` (Launchpad, build `9dec-mside`), ExtState `nowundo_vl/mside_armed`. Bancs `tmside_mode.lua`, `tmside_rush.lua`, `tmside_lp.lua`. Au banc seulement. **2e mute = rush `silent`** (alias `iso` ; `silent` / `silent on` / `silent off`, toggle / gate) : le looper sort de sa piste parent (B_MAINSEND 0) et de ses sends vers les aux 20-23 ; sends L→L gardés ; ce qui a été coupé est noté dans la piste (`P_EXT:nowundo_iso`) et `off` ne remet QUE ça (`VL.set_looper_iso`, build `9dec-silent`). Bancs `tiso_rush.lua`, `tiso_lp.lua`. Au banc seulement ; pas encore de pad / MIDI Learn / Twister pour iso.
- **9 déc. (soir, 7)** : rush `a` / `d` en toggle corrigé (cmd 39 envoyée avec arg 0 : un ancien argument de gmem +49 la forçait) ; **modulation neuve (mlfo / mside) démarre à profondeur 0** (`M.DEF.start`, LFO / S&H / force du side-chain) et **ouvre la page Modulation du Twister** (page 10) dès qu'elle est posée (build `9dec-mpage`, retour de page : `go tmod` / `twpage_back`). Au banc seulement.
- **9 déc. (soir, 8)** : page Twister 10 : **knobs inutiles grisés** selon le type (LFO / S&H : Attaque, Relâche, Seuils grisés ; side-chain : Vitesse, Forme, Phase, Sync grisés ; Base / Profondeur / Direction / Paramètre toujours actifs) : `inactive` dans `CU.p10_cell` (fenêtre atténuée, web « d », knob bloqué, LED du vrai Twister éteinte, renvoi des couleurs quand le type change). Banc `tmodcu.lua`. Au banc seulement.
- **9 déc. (soir, 9)** : pad `mside` seul allumé aussi quand le réglage visé est déjà en side-chain ; `mside` armé puis relâché **sans rien toucher** sur un réglage déjà modulé = l'arrête (`M.side_pick`). Le pad `mlfo` (toggle) s'allumait déjà sur LFO / S&H et l'arrête d'un appui. Pas fait : allumage côté Twister (boutons) / MIDI Learn / Dashboard.
- **9 déc. (soir, 10)** : Scenario : bouton **> SCRIPT** (barre du haut, à droite de EDIT) = ouvre l'assistant sur un texte vide, **LANCER (Entrée)** exécute le texte tout de suite (cible = sélection) **sans l'ajouter à la liste** (`ED.run`, `H._script_open`, `H._run_script` : même moteur que les lignes libres du Dashboard, rush fantôme 900000+). Banc `tscript_run.lua`. Au banc seulement (le bouton lui-même n'est pas testé). Template / macros / toolbar de l'utilisateur ajoutés dans `NowUndo/Template/`.
- **9 déc. (soir, 11)** : rushes : **listes / plages d'aux et d'effets** (`H._norm`, développées en `aux1/aux2/...`) : `aux1/4` (ou `aux1-4`) = aux1..4, `aux1.2` / `aux1.3.4` = seulement ceux-là, même valeur pour tous ; **`fx` seul = les 4 effets** (`all fx off`) ; pareil `e1/4`, `e1.3`, `fx 1/4` ; `cut` = `off` (`onoff`). `from aux1/2` aussi ; pad toggle allumé si TOUS les aux de la liste sont dans l'état voulu (non testé au banc). Banc `taux_multi.lua`. Au banc seulement.
- **9 déc. (soir, 12)** : rush **`exclu`** (alias `excl`) = mode EXCLU du Launchpad (pad C2) : `exclu` bascule, `exclu on` / `off`, `exclu super` = SUPER EXCLU, **`sexclu`** (alias `superexclu`, `sexcl`) = bascule SUPER EXCLU (`sexclu on` / `off` ; build `9dec-sexcl`) ; GATE = tant que tenu ; pad allumé via ExtState `nowundo_vl/excl_state` ("" / 1 / 2 publié par `VL.excl_poll`) ; commandes `excl_*` (Launchpad, build `9dec-excl`). `fx` seul = 4 effets, `from aux1/2`, bouton Scenario `> SCRIPT` : voir plus haut. Bancs `texclu_rush.lua`, `texclu_lp.lua`. Au banc seulement.
- **9 déc. (soir, 13)** : `rec, rec off *2` sortait au bout de **3 cycles** (retour utilisateur) : l'avance de 30 ms sur la sortie ne suffisait pas (latence boucle de script + bloc audio + calage du REC) et le JSFX arrondit au cycle supérieur. Maintenant la sortie part **jusqu'à 120 ms avant** (au plus la moitié d'une unité de grille) : le JSFX reste en état 8 et ferme sur le point (`sync_ready`, branche 1er REC). Banc `tmaster_star.lua` (tolérances mises à jour). **Hypothèse non confirmée** (pas de mesure dans REAPER) : à re-tester ; si ça sort encore à 3, demander `Dripsody_clock_diag.txt` / le tempo / la grille de sortie MSV3.
- **9 déc. (soir, 14)** : (1) **`rec*, rec off*2, rev*3`** : les actions `*` d'une même pression sur un looper partaient **ensemble** dès que la 1re partait (`q.released`) → rec off et rev tout de suite, REC jamais fermé. Maintenant elles ne partent ensemble que si **même valeur de `*` et sans REC** (`q.rqv` / `q.rkey` dans `sync_ready`) ; sinon chacune attend son tour (`rev*3` = prochain point à 3 cycles après la sortie ; pour « juste après la sortie », `rev` sans étoile). Banc `tmaster_star_seq.lua`. (2) **MIDI Learn / clavier : cible « Scenario : Script instantané »** (`act:scn_script` → file `NowUndo_Scn/cmd` « script » → `H._script_cmd` ouvre la saisie du bouton > SCRIPT, rouvre la fenêtre si fermée ; Learn clavier = même liste d'actions). Au banc seulement.

- **9 déc. (soir, 15)** : page 1 du Launchpad : **glisser un pad sur un autre (lignes 2-8) à la souris = échange** (comme la page 4 ; `VL.p1o_swap`, build `9dec-p1mv`). Le pad glissé se déclenche une fois à l’appui. Au banc seulement.

- **9 déc. (soir, 16)** : rush **`sel`** = sélectionne looper / entrée comme la rangée du haut du Launchpad ; **une cible seule (`in1`, `l3`, `g2`) fait pareil** (avant : « action manquante ») ; pad allumé = déjà sélectionné (gmem 6062 / ExtState `sel_looper`). Commandes `sel_l_N` / `sel_in_N` (Launchpad, build `9dec-sel`). Groupe `g2` : sélectionne ses loopers un à un (le dernier reste). Banc `tsel_rush.lua`, `tsel_lp.lua`. Au banc seulement.

- **9 déc. (soir, 17)** : pad `inN` seul : **appui long = `inN mute` par défaut** (`VL.popt_eff`, sauf si un appui long est défini) ; **exclusif looper / entrée** : `sel_in_N` passe la rangée du haut en mode ENTREES, `sel_l_N` en mode LOOPERS ; pad `inN` allumé seulement en mode ENTREES, pad `lN` seulement en mode LOOPERS (build `9dec-sel2`). Au banc seulement.

- **9 déc. (soir, 18)** : pad de rush **`inN` seul = exactement un pad de la rangée du haut en mode ENTREES** (`VL.in_rush` / `in_rush_press` / `in_top_led`, build `9dec-sel7`) : appui = `VL.in_top_press` (sélection, re-tap, GROUP tenu, HOLD, appui long = in mute), allumage identique (couleur du groupe, bleu = mute, clignote = sélectionné dans un groupe). **La rangée du haut physique ne bascule PAS** ; rangée d’`inN` et rangée de `lN` visibles en même temps, **un seul pad allumé parmi les deux** (`VL.sel_kind` = dernier choix : l’autre rangée reste atténuée). Pas de chord sur ces pads. Banc `tsel_lp.lua`. Au banc seulement.

- **9 déc. (soir, 19)** : **page 1 : tous les pads se manipulent pareil** (`VL.p1o_unlay`, build `9dec-p1free`) : un pad piloté par la page « Launchpad 1 » du Scenario est converti en pad perso (même rush, mode, allumage / long / double) dès qu’on l’échange (glisser à la souris), ou ouvre son menu clic droit ; ensuite échange / remplacement / vider / retirer marchent pour tous (rush, rush écrit, usine, vide). Le rush quitte alors la page « Launchpad 1 » du Scenario. Banc `tp1free.lua`. Au banc seulement.

- **9 déc. (soir, 20)** : **retirer un pad de rush = Alt + clic** (au lieu de Ctrl + clic, trop risqué : Ctrl = HOLD du groupe) : `VL.alt_held` (page 1 et page 4, aussi pads `inN`). Pads `inN` : 1er appui = choisit l’entrée (même si c’est la « choisie » par défaut), allumage transmis à la page 1 (build `9dec-p1alt`). Au banc seulement.

- **9 déc. (soir, 21)** : pad `go tmod` (page Modulation du Twister) : **appui long = liste des modulations** (`mp`), par défaut (`VL.popt_eff`, build `9dec-modlong`) ; l’appui long défini par l’utilisateur (clic droit → « Appui long (1 s)... », page 1 et 4) reste prioritaire. Au banc seulement.

- **9 déc. (soir, 22)** : rush **`mp`** (liste des modulations) : **pad éteint (toggle off / gate relâché) = ferme la fenêtre** (`M.close` / `M.is_open` dans `dripsody_modulations.lua`, qname `mod_panel_close`) ; le pad `mp` est allumé tant que la fenêtre est ouverte (rallumé si fermée à la main). Banc `tmp_panel.lua`. Au banc seulement (ReaImGui non testé).

- **9 déc. (soir, 23)** : rush **`lfo`** accepté comme `mlfo` (`H._norm`) ; banc `tlfoalias.lua`. Au banc seulement.

- **9 déc. (soir, 24)** : rush **`mlfo 40%`** = amplitude (profondeur) du LFO à la pose (`mlfo 2hz tri 40%`, plafonné à 100 %) : qname `mod_lfo_..._depth_N_...` → `M.lfo_last({depth})` (build `9dec-lfodepth`). Sans `%` : profondeur 0 comme avant. Bancs `tlfodepth.lua`, `tlfodepth_lp.lua`. Au banc seulement.

- **9 déc. (soir, 25)** : pad `inhib` (toggle) **suit l’état réel** de l’inhibe groupe (ExtState `group_inhibit_ml`) : allumé = réellement actif, et un pad « décalé » (se croit allumé alors que l’inhibe est coupé, ex. après le démarrage de MIDI Learn qui remet l’inhibe à 0) se rallume au lieu de rester sur OFF ; bandeau du rush : « INHIBE GROUPE : ON / OFF ». Banc `tinhib_rush.lua`. Au banc seulement.

- **9 déc. (soir, 26)** : diagnostic inhibe groupe : le Scenario écrit chaque bascule dans `Dripsody_inhib_diag.txt` (`SCENARIO 9dec-inh3 inhib_tog : avant -> après`), le Launchpad (build `9dec-modlong`+) y note chaque changement de `group_inhibit_ml` ; le bandeau du rush porte « [9dec-inh3] » pour vérifier la version. En attente du fichier de l’utilisateur (« inhib ne bascule plus » : cause non trouvée au banc).

- **9 déc. (soir, 27)** : pad `inhib` **allumé = inhibe réellement actif, quel que soit le mode du pad** (un pad en mode Normal restait toujours allumé : `macro_cell_def.state` lit `group_inhibit_ml`, build `9dec-inhled`). Au banc seulement.

- **9 déc. (soir, 28)** : pads `mside` / `mlfo` / `xgrid` en **mode Normal** : allumés seulement quand c’est vrai (état publié par le Scenario, `H._follow_txt`) au lieu de toujours allumés ; build `9dec-modled`. Bancs `tmodled.lua`, `tsel_lp.lua`. Au banc seulement. Même défaut possible sur d’autres rushes en mode Normal (à signaler par l’utilisateur).

- **9 déc. (soir, 29)** : pads `mside` / `mlfo` : allumage lu **directement** dans le Launchpad (`mod_state`, `mside_armed`), sans passer par la liste du Scenario ; avertissement + ligne dans `Dripsody_mod_diag.txt` si `nowundo_mod.lua` est trop ancien (mside impossible) ; la ligne de démarrage du diag donne la version du module (build `9dec-modled3`). Au banc seulement ; retour utilisateur : « ça marchait, ça marche plus » (cause non confirmée).

- **9 déc. (soir, 30)** : pads `mside` / `mlfo` restent allumés tant que la modulation **sélectionnée** (dernière posée / « Choix » du Twister) est de ce type, même si le dernier réglage touché n’en a pas (`mod_selkind`, build `9dec-modled4`). Cause probable de « le pad ne reste pas allumé » : l’allumage ne suivait que le dernier réglage touché. Au banc seulement.

- **10 déc.** : **mode Launch agit sur le Twister** (n'existait pas avant) : Launchpad publie `nowundo_vl/launch` ("1" tant que Launch est actif, si `lp_hb` vivant) et `launch_go` (heure du GO, dans `VL.fire`) ; Twister (`LAUNCH.*`, `write_param` / `write_edit` retenus, un réglage par looper et par cycle au GO, tout jeté à l'annulation, anneau = valeur retenue via `read_fb` quand id = offset gmem ; In/Out : fenêtre virtuelle In + largeur retenue, anneau surchargé, envoyée au GO en cmd 5 puis 3). Build Launchpad `10dec-launchtw`. Banc `tools/tlaunch_tw.lua`. Au banc seulement.

- **10 déc. (2)** : mode Launch : **activation des effets retenue** (pads FX SLOT, boutons web / Twister `fxg_` / `fxin_`) : `VL.set_fx_launch` / `VL.fx_cur`, entrée armée `{fn}` (une par effet, la dernière valeur gagne, GO = `fire_pump` exécute `fn`) ; gate : le relâchement n'annule pas. Rushes (`e1 on`) non retenus. Build `10dec-launchfx`. Banc `tools/tlaunch_fx.lua`. Au banc seulement.

- **10 déc. (3)** : mode Launch, Twister : les écritures **directes** In / Out (knobs page 1, souris, pairs de groupe : `apply_peers_io`) passent maintenant par `LAUNCH.edit` / `LAUNCH.io` (avant : seul `write_edit` était retenu, d'où In / Out non appliqués au GO). Au banc seulement.

- **10 déc. (4)** : Launch : le pad d'effet **clignote** (état « armed ») quand un changement est mémorisé (`VL.fx_armed`, build `10dec-launchfx2`). Au banc seulement.

- **10 déc. (5)** : Launch / In : au GO la fenêtre virtuelle part en **cmd 1 (In) puis cmd 2 (Out absolu)** (avant cmd 5 puis 3 : la cmd 5 gardait la largeur et bloquait In à 0 quand la fenêtre couvrait toute la boucle). Au banc seulement.

- **10 déc. (6)** : Launch : **8Waves affiche en fantôme gris** (zone + traits pointillés) la fenêtre In / Out retenue par le Twister (`LAUNCH.publish` → gmem `126000 + (i*3+part)*4`). Les poignées de 8Waves elles-mêmes ne sont pas retenues par Launch (pas demandé). Au banc seulement.

- **10 déc. (7)** : rush **`all in midi` / `all in audio`** (aussi `all midi`, `all audio`, `in all midi`) = TOUTES les entrées en MIDI / AUDIO (`inmode_99_*` → boucle sur les entrées, Launchpad build `10dec-allin`). Banc `tools/tinm_rush.lua`. Au banc seulement.

- **10 déc. (8)** : **`all in` partout pour les entrées** : `all in X` / `in all X` = `in1-8 X` (`H._norm`), `in1.3.4` = `in1/3/4` ; listes / plages pour `midi` / `audio` / `ch` (`in1/4 midi`, `in1-4 audio`, `in1/3 ch 2`, `all in ch 5` → commandes `inmode_1x4_midi`, `inch_1x3_2`, listes séparées par « x » (le point était coupé par la lecture du nom de commande), Launchpad build `10dec-allin3`) ; `all in mute`, `all in e1 off`, `all in fx off` marchent via les cibles existantes. Pas d'action volume / sends pour les entrées. Banc `tools/tinm_rush.lua`. Au banc seulement.

- **10 déc. (9)** : rushes : **`in1,2,3` = `in1/2/3`** (idem `l1,2,3`, `g1,2` : une virgule suivie d'un simple numéro prolonge la liste de cibles, `H._norm`) ; cible seule multiple (`in1,2,3`, `in1-3`) = `sel` de chacune dans l'ordre (la dernière reste sélectionnée ; vraie multi-sélection non faite). Au banc seulement.

- **10 déc. (10)** : Scenario : **LANCER (bouton > SCRIPT, MIDI Learn « Script instantané ») ferme la fenêtre du Scenario** (`H._autoclose`, les rushes continuent en arrière-plan) ; éditer / valider un rush ne la ferme pas. Banc `tscript_run.lua`. Au banc seulement.

- **10 déc. (11)** : rushes **`midi` / `audio` seuls** (aussi `midi off`) = l'entrée sélectionnée (`inmode_0_*`, `H._inm`). Banc `tinm_rush.lua`. Au banc seulement.

- **10 déc. (12)** : **entrées groupées : le groupe suit** pour les effets (`fxin_*`) et le mute (`inmute_*`) des rushes / web / Twister : `VL.in_group_list(k)` (membres du groupe d'entrées, sauf inhibe groupe) ; `tog` sur un groupe = même état pour tous (celui de l'entrée visée). Build `10dec-ingrp`. Banc `tools/tin_group.lua`. Au banc seulement.

- **10 déc. (13)** : JSFX V3.27 : **1er REC en A sans Link avec Pitch ≠ 0 compensé** (avant : boucle rejouée au même pitch = décalée, ex. +12 → octave au-dessus ; seul l'overdub était compensé). L'entrée est décalée de -Pitch par un décaleur à 2 têtes (`ps_tick`, fenêtre 2048, `tape_write_first`) juste avant l'écriture ; durée de la boucle inchangée, A+Link / D / Slicer inchangés. Limites : décaleur simple (sinus pur ±5 % en bas, artefacts type harmoniseur), ~20 ms de retard de contenu, pré-roll non décalé. Banc `tools/trecpitch.py` (220 Hz +12 : 442 → ~205 Hz). JSFX : rouvrir le projet. Au banc seulement.

- **10 déc. (14)** : **nouveau script `NowUndo_DashboardMirror.lua` = fenêtre miroir du Dashboard web** (client du pont `NowUndo_Twister_Web.lua` : lit `db_cat` / `db_vals` / `db_layout` / `db_rev` / `db_ack` / `db_mmap` / `db_err`, écrit `db_cmd` avec son propre sid, sauve la disposition par `db_save`, sélection de looper par `web_cmd` `SEL`) : même disposition (projet), mêmes valeurs, mêmes commandes, modifs vues des deux côtés. JOUER (boutons appui / gate, knobs, sliders, double clic = défaut, L1..L8, pages) ; EDITION (déplacer, redimensionner, sélection multiple, copier / coller / annuler, réglages par menus) ; **rushes en un clic** (clic droit sur le vide > « Un de tes rushes » / rush continu, ou Fonction > Tes rushes) ; **MIDI Learn** (bouton MIDI, ou clic droit sur l'objet) ; bandeau d'erreur / pont absent ; zoom + / -. Fenêtre gfx (position / dock gardés, ExtState `NowUndo_DashWin`), diag `Dripsody_dashmirror_diag.txt`. Banc `tools/tdashmirror.lua` (15, contre le vrai pont). Au banc seulement (rendu gfx non vu, menus gfx.showmenu non testés dans REAPER).

- **10 déc. (15)** : pad de rush **`lN` seul = exactement le pad LOOPER N de la rangée du haut** (comme `inN` pour les entrées) : l'appui appelle le vrai code du pad du haut (`VL.l_rush_press` → `on_pad_pressed(0, N)` avec la rangée physique forcée hors mode ENTREES le temps de l'appel ; relâchement par `d.l_rel` dans `on_pad_released`) = sélection / re-tap, **GROUP tenu**, **chord (tenir un looper + appuyer un autre = groupe)**, HOLD / Ctrl, appui long du pad ; allumage `VL.l_top_led` = **couleur du groupe**, curseur / membre, **exclusif avec les entrées** (`VL.sel_kind`). Plus de passage par le Scenario pour ce pad. Un appui long défini par l'utilisateur reste prioritaire ; Alt + clic = retirer. Build `10dec-lrush`. Banc `tools/tl_rush_pad.lua` (14). Au banc seulement.

- **10 déc. (16)** : miroir du Dashboard : **sélection L1..L8 corrigée** (la commande `SEL` était écrite dans la mauvaise section : `web_cmd` est dans `nowundo_vl`, pas `nowundo_tw` ; maintenant renvoyée jusqu'à l'accusé `web_ack`) ; **MIDI Learn des boutons L1..L8** (en mode MIDI : clic sur le bouton ; ou clic droit sur le bouton) = commande écrite `lN` (sélection comme la rangée du haut) apprise par le MIDI Learn (onglet Dashboard) ; nécessite Scenario lancé (le rush `lN` fait la sélection). Banc `tools/tdashmirror.lua` (19). Au banc seulement.

- **10 déc. (17)** : miroir du Dashboard : **échelle stable** (déplacer l'objet le plus à droite redimensionnait tout : le zoom auto suivait l'étendue des objets) : minimum 48 colonnes comme la page + échelle gelée pendant un déplacement / redimensionnement. Banc `tools/tdashmirror.lua` (21). Au banc seulement.

- **10 déc. (18)** : miroir du Dashboard : **zoom manuel à la place de l'ajustement auto** (défaut 20 px / case, boutons Z- / Z+, `+` / `-` / `0`, Ctrl + molette ; défilement horizontal Maj + molette / molette latérale) ; **Ctrl+L (ou Cmd+L) = bascule JOUER / EDITION seulement quand la souris est au-dessus de la fenêtre**. Banc `tools/tdashmirror.lua` (25). Au banc seulement.

- **10 déc. (19) BLINDAGE DES RÉGLAGES** (l'utilisateur a perdu une journée de réglages : REAPER n'écrit les ExtState persistants (`reaper-extstate.ini`) qu'à la fermeture NORMALE et les données de projet qu'à l'enregistrement du projet → plantage / fermeture brutale / projet pas sauvé = tout perdu : MIDI Learn, pads perso `p1o` / `opt`, disposition du Dashboard, modulations...). Nouveau **`nowundo_persist.lua`** (dofile en 1re ligne de Launchpad, MIDI Learn, Twister, Twister_Web, Scenario, Performance ; à copier dans le dossier des scripts) : patche `SetExtState(..., true)` et `SetProjExtState` pour doubler **immédiatement** chaque écriture dans `Data/NowUndo_Persist/ext__*.txt` / `proj__<projet>__*.txt` (+ `.prev`), et restaure au démarrage (1er script après le lancement de REAPER : le fichier gagne sur le .ini ; ensuite seules les valeurs vides ; projet sans donnée = lue dans le fichier). Pas de valeur vide ressuscitée. **Modèle du Launchpad** (`nowundo_vl_model.txt` : routing / effets / groupes / presets) : copies de secours `.bak1..5` (au démarrage + toutes les 30 min si changé) et **fichier illisible = jamais écrasé** (avant : le 1er autosave le remplaçait par l'état vide). Build `10dec-mbak`. Bancs `tools/tpersist.lua` (10, lancer via Python avec `listdir` / `mkdirs`). **Piège banc** : les bancs du Launchpad écrivent `nowundo_vl_model.txt` DANS le dépôt (fichier suivi) : `git checkout` après un banc. Au banc seulement.

- **10 déc. (20)** : **Enregistrer le projet = tout est mis de côté** : `nowundo_persist.lua` détecte l’enregistrement (IsProjectDirty 1→0, un seul script s’en charge) et écrit `<projet>.rpp.nowundo.txt` (à côté du projet) + copie `Data/NowUndo_Persist/snapshots/`, avec TOUS les réglages Dripsody ; script `NowUndo_RestoreSettings.lua` pour les remettre. Au banc seulement. **Retours utilisateur en attente** : manips différentes entre rush d’usine et rush importé ; déplacements de pads erratiques (page 1) ; « il manque la moitié des fonctions » : à diagnostiquer avec lui.

- **10 déc. (21)** : page 1 : journal des déplacements `Dripsody_swap_diag.txt` (build `10dec-swlog`, disparition d’un rush importé déplacé 2 fois NON reproduite au banc, en attente du fichier) ; clic droit sur un pad de la page 1 = **« Convertir les 16 pads PRESETS en rushes basiques (R(n) / G(n))»** (build `10dec-presetrush`, rushes écrits, nécessite Scenario lancé). Au banc seulement.

- **10 déc. (22)** : page 1 : correctifs `p1dirty` (drapeau « à réappliquer » : le dessin relisait les pads avant le tick), `p1reset` (REMETTRE A ZÉRO complet), **`p1save` = sauvegardes de la page 1** : copie auto 3 s après chaque modif (`Data/NowUndo_Layouts/auto_*.txt`, 40 dernières, + `auto_last.txt`), sauvegardes nommées `page1__<nom>.txt` (jamais effacées), écrites aussi à côté du script ; menu clic droit « SAUVEGARDER cette page 1 sous un nom » / « RECHARGER une sauvegarde » (état d’avant gardé dans `avant_restauration.txt`). Pad d’usine **AUTO** (5,4 d’origine) manquait sur la page de l’utilisateur. Au banc seulement.

- **10 déc. (23)** : **règle des toggles** (Scenario, `H._pad_lit`) : rush AVEC cible écrite (`all a`, `l3 rev`…) = le pad a SON état (allumé ⇄ éteint à chaque appui, la fonction est envoyée à toutes les cibles, jamais recalculé sur les loopers) ; rush SANS cible = le pad reprend l’état réel du looper sélectionné (changement de sélection compris) puis chaque appui l’inverse ; effets / sends / groupes inchangés (état réel). Avant : un toggle déjà « allumé » mais jugé inactif par la sonde se rallumait au lieu de s’éteindre. Banc `tools/ttoggle_rule.lua`. Au banc seulement.

- **10 déc. (24)** : **pad de rush en toggle sur la PAGE 1 qui s’éteignait seul** : le Scenario ne publiait l’allumage (`NowUndo_Macros/on`, jetons `id@case`) que pour les cases de sa disposition ; les pads perso de la page 1 (cases 2000+, ExtState `p1o`) n’y étaient pas → allumé seulement le temps du flash (0,25 s). Maintenant `mac_poll` lit `p1o` (kind `m`, mode `t`). Journal `Dripsody_toggle_diag.txt` (Scenario `[10dec-tog4]` + Launchpad `[LP …]`). Banc `tools/ttoggle_p1.lua`. Au banc seulement.

- **10 déc. (25)** : Dashboard : **groupes signalés** sur les boutons L1..L8 (liseré aux couleurs du Launchpad, web + miroir gfx) et **appui / relâchement = vrai pad looper du haut** (ops `LP,i` / `LR,i` du pont `web_cmd` → `VL.top_looper_press` / `_release` : chord de groupe, GROUP tenu, HOLD). MIDI : rush `lN` seul en **GATE** = looper tenu (`sel_lp_N` / `sel_lr_N`, `H._lv` posé par `H._rush_live`), en TOGGLE = tenu jusqu au 2e appui, en Normal = sélection seule comme avant. Banc `tdashmirror.lua` adapté (LP,5). Au banc seulement.

- **10 déc. (26)** : Dashboard L1..L8 : **Ctrl / Cmd + clic = HOLD** (ops `H,1` puis `LP,i` / `LR,i` puis `H,0` : grouper / dégrouper comme Ctrl sur le Launchpad) et **clignotement** du looper sélectionné dans le groupe actif (web : classe `blink` ; miroir : voile qui clignote). Au banc seulement (Ctrl non testé dans REAPER).

- **10 déc. (27)** : Rec Density / Rec Density Length en famille **rouge** (`play`) partout (Twister, web, MIDI Learn). Nouveau mot de rush **`cmix`** (alias `cwet`) = Cloud dry/wet (param 36). Rush continu des 3 dry/wet : `smix 0..1, cmix 0..1, brmix 0..1`. Banc `trush_cont.lua` (6). Au banc seulement.

- **10 déc. (28)** : Scenario, fenêtre d écriture d un rush : **Ctrl+V colle** (SWS `CF_GetClipboard` ; retours à la ligne → virgules ; message si SWS absent) et **Ctrl+C copie** tout le texte (`CF_SetClipboard`). Banc `trush_cont.lua` (7, hook `SCN_TEST`). Au banc seulement (presse-papiers réel non testé).

- **10 déc. (29)** : rushes **flexibles** : réglage libre **`parN`** (N = numéro de paramètre JSFX des boîtes +180, ex. `par36 0..1`, valeur brute ou %, plage 1..255) pour piloter n importe quel réglage sans mot dédié ; alias `cloudmix`, `slmix`, `slicermix`, `brwet` ; `cmix` / `cwet` ajoutés à VALKEYS. (`p36` seul ne marche pas : conflit avec un autre mot.) Banc `trush_cont.lua` (6b). Au banc seulement.

- **10 déc. (30)** : **Dashboard : moins de réglages à la main** : (1) **allumage automatique** des boutons de rush (plus de règle « Allumage » à choisir) : le Scenario publie `NowUndo_Macros/lit` (ids des rushes dont l état est vrai : effet e1..e4 / fx1, rev, a / d, rec, slicer... lus comme un bouton bascule), le pont l envoie en `lit_<id>:1` (web + miroir + retour MIDI) ; (2) **mode AUTO** par défaut des boutons de rush / commande écrite (`H._auto_mode`) : bascule si la fonction a un état, un appui sinon (clear, undo, redo, restart, suite d actions, plage continue) ; « Normal (toujours un appui) » = valeur `x` ; le pont traduit `n` → `a` et `x` → `n` ; modes du catalogue `ntgx`. Les boutons existants en « Normal » deviennent Auto. Bancs `trush_cont.lua` (7b, 8). Au banc seulement.

- **10 déc. (31)** : rushes **`pitch next` / `pitch prev`** (aussi `up` / `down`, `suiv` / `prec`) = degré SUIVANT / PRÉCÉDENT de la gamme du Scaler (**Free = l octave ±12**, Octave = octave, Majeure 0→2→4→5…) : JSFX **cmd 54** (arg ±1, `sc_snap` + `sc_in`, borné ±48) ; **`speed next` / `speed prev`** = palier suivant / précédent de l échelle de pas **x0,25  x0,5  x1  x2  x4** (reste aux bouts, une vitesse hors échelle va au palier voisin) : **cmd 55**. Remplacent `pitch 12` / `pitch -12` pour avancer sans calculer. Bancs `tools/tpstep.py` (17, JSFX) et `trush_cont.lua` (7c). JSFX : rouvrir le projet. Au banc seulement. Pas fait : échelle de pas réglable (menu) pour la vitesse, mot pour Launchpad / MIDI Learn / Twister (les boutons `pitch_step` / `speed_step` gardent ±12 demi-tons).

- **10 déc. (32)** : rushes **`sync` seul = BASCULE** (engage / libère la part en cours comme le pad SYNC / UNSYNC) ; `sync on` / `sync off` explicites, `unsync` = `sync off` ; **`syncall`** = bascule des 3 parts, `syncall on` / `off`, `unsyncall` = off. Commandes `sync_tog` / `sync_all_tog` (Launchpad : `VL.sync_toggle`, en silence pour la capture) ; en toggle / gate le 2e appui défait (`sync on` ↔ `sync off`, une bascule se rebascule). **Change** : `sync` seul forçait ON avant. Banc `trush_cont.lua` (7d, côté Scenario seulement ; côté Launchpad non benché). Au banc seulement.

- **10 déc. (33)** : Dashboard : le catalogue (pont `DB.GC`) avait **SYNC** et **UNSYNC** séparés (boutons globaux, pas des rushes : le changement du rush `sync` ne les touchait pas). Maintenant **« SYNC (bascule) »** et **« SYNC 3 PARTS (bascule) »** (rush `sync` / `syncall` = bascule), **allumés** quand une part est en synchro (gmem 0 / 10 / 20 = 1 ou 2 ; kind `sy` de `DB.glit`) ; UNSYNC / UNSYNC 3 PARTS gardés pour les anciennes dispositions, renommés « ancien ». Au banc seulement.

- **10 déc. (34)** : bascule SYNC du Dashboard / miroir : la chaîne marche au banc (bouton `g_sync` → `mtx` « sync » → `sync_tog` → `VL.sync_toggle`), mais **l utilisateur dit que ça ne bascule pas dans REAPER** (copie à jour confirmée par capture : libellés « SYNC (bascule) »). Journal ajouté : `Dripsody_sync_diag.txt` (dossier de REAPER ; Launchpad build `10dec-synctog` : commande reçue, état de chaque part avant, ENGAGER / LIBERER, résultat de `LPF.sync_engage` / `sync_release`, looper sélectionné). **À lire dès qu il renvoie le fichier.** Banc `tools/tsync_tog_lp.lua`. Au banc seulement.

- **10 déc. (35)** : bouton Dashboard « SYNC (bascule) » ne s'allumait pas : le Launchpad publie maintenant l'état de synchro (`nowundo_vl/sync_state`, build `10dec-synclit`, comme `excl_state`) et le pont l'utilise (gmem en secours) ; boutons globaux sans règle d'allumage : `inhib` / `exclu` / `sexclu` s'allument d'après l'état réel (`DB.glit`). Au banc seulement.

- **10 déc. (36)** : **a/d (Dub A/D) du Dashboard ne basculait plus** : le bouton envoyait la cmd 39 SANS argument (`b[5]` nil dans `DB.bact`) → un ancien argument de gmem +49 (ex. +1 laissé par `pitch next`) forçait D. Maintenant arg 0 = bascule. Pas de cause trouvée pour « page 1 du Launchpad qui change / dispositions perdues » (en attente de `Dripsody_swap_diag.txt` / `Data/NowUndo_Layouts/auto_*.txt`). Au banc seulement.

- **10 déc. (37)** : page 1 : « Vider ce pad » a tout déréglé chez l'utilisateur (cause non reproduite au banc) → filet : copie d'avant chaque modif (`VL.p1_pre` → `avant_derniere_modif.txt`) + menu clic droit « ANNULER la dernière modification de la page 1 » ; sauvegardes auto `Data/NowUndo_Layouts/auto_*.txt` déjà là. Build inchangé. Au banc seulement.

- **10 déc. (38)** : page 1 : menu clic droit « VIDER les 16 pads PRESETS (ROUTING 1-8 / GROUPE 1-8) » (un geste, annulable via `VL.p1_pre`). Diag `Dripsody_swap_diag.txt` de l'utilisateur : cases à la fois dans `p1o` et dans la page « Launchpad 1 » du Scenario (la page Scenario gagne) + pads morts (bind=false) ; sauvegardes nommées toutes sous le même nom (écrasées). Cause non corrigée. Au banc seulement.

- **10 déc. (39)** : **pad « all a » / « a » / « d » qui ne basculait pas** (régression de MA règle des toggles du matin, n° 23) : un pad A / D à cible écrite avait un état « à lui » (éteint alors que les loopers étaient déjà en A → 1er appui « a on » = déjà A = rien). Maintenant `H._pad_lit` : a / d suivent le mode RÉEL des loopers visés. Bancs `ttoggle_rule.lua`, `trush_ad.lua`. Au banc seulement.

- **10 déc. (40)** : Scenario : à chaque lancement, si un MODÈLE est choisi (`NowUndo_Macros/model` = `macros.txt` chez l'utilisateur) le fichier modèle est lu À LA PLACE de `_autosave.txt` : les rushes / pages faits depuis sont perdus à chaque relance (cause du « ça m'a niqué ma config »). Filet ajouté : `_avant_demarrage_hHH.txt` (copie de la dernière séance avant chargement) et `_backup_hHH.txt` (une copie par heure) dans `Data/NowUndo_Macros/`. Sémantique du modèle inchangée. Au banc seulement.

- **10 déc. (41)** : **UNE SEULE SOURCE** : (1) Scenario : au démarrage la dernière séance (`_autosave.txt`) passe TOUJOURS avant le modèle (le modèle ne sert qu'au tout 1er démarrage ou à « Recharger le modèle ») ; (2) page 1 : tout geste sur un pad (`p1o_set` / `p1o_remove`) retire la case cachée de la page « Launchpad 1 » du Scenario sur ce pad (`VL.p1o_dropcell`) : le dernier geste gagne. Bancs : `tpage1.lua` (3 contrôles ajoutés), toute la suite LP + Scenario identique à avant (seuls 3 échecs anciens : `tauto`, `tckv`, `tlp_slfile`). Au banc seulement.

- **10 déc. (42)** : **Start Sync du MSV3 en action globale** : rush `startsync` (alias `syncstart`) = bascule, `startsync on` / `off`, GATE = actif tant que tenu ; exécuté par le Scenario (`H._ssync`, règle le paramètre « Start Sync » du MSV3, repli sur le 7e), pad allumé = gmem 94 (état réel) ; Dashboard / miroir : bouton global **START SYNC (MSV3)** (`g_startsync`, allumé = gmem 94) ; aide + assistant du Scenario. Banc `tstartsync.lua` (6) ; suite LP + Scenario identique. Au banc seulement.

- **10 déc. (43)** : **AUTO-SYNC du MSV3** (bouton « AUTO-SYNC : ON / OFF » = Auto-Tempo, gmem 95) : rush `autosync` (bascule, `on` / `off`, GATE), pad allumé = gmem 95, bouton global Dashboard / miroir **AUTO-SYNC (MSV3)** (`g_autosync`, `gm95`), aide + assistant ; écrit gmem 95 directement (`H._asyn`). Banc `tstartsync.lua` (13). Au banc seulement.

- **10 déc. (44)** : **LAUNCH / GO en rush + bouton global** : rush `launch` (= comme le pad : hors Launch il mémorise, en Launch il fait GO), `launch on` (entre en Launch), `launch go` (GO seulement si Launch actif ; alias `fire` / `exec`), `launch off` (alias `cancel`, annule sans exécuter) ; GATE : tenu = Launch, relâché = GO ; commandes `lnch_go|on|fire|off` (Launchpad, build `10dec-launchrush`), pad allumé = mode Launch (ExtState `launch`) ; Dashboard / miroir : bouton global **LAUNCH / GO** (`g_launch`) ; aide + assistant. Bancs `tlaunch_rush.lua` (10, Launchpad), `tlaunch_rush_scn.lua` (5, Scenario). Au banc seulement.

- **10 déc. (45)** : page 1 du Launchpad : **tenir un pad LOOPER (rangée du haut ou pad `lN`) + appuyer sur un pad ENTREE (`inN`) = route / dé-route IN → ce looper** (même bascule que la page 2, `VL.toggle_route`, `VL.held_looper_pad`) ; sans looper tenu, `inN` = sélection comme avant ; le chord looper + looper (groupe) est inchangé. Build `10dec-holdroute`. Banc `tools/thold_route.lua` (4). Au banc seulement.

- **10 déc. (46)** : rush **`go t11`** = page 11 du Twister (édition d effet ; sans effet ouvert le Twister retombe sur la page 6 Effets) ; `go t10` ajouté à la liste de l assistant. Build `10dec-t11`. Bancs `tmod_vl.lua`, `trush_cont.lua`. Au banc seulement.

- **10 déc. (47)** : **`go t11` = page d édition de l effet ACTIVÉ (allumé)** de la source choisie (plusieurs : le slot choisi s il est allumé, sinon le 1er allumé ; aucun allumé : le slot choisi). Avant : ouvrait toujours le slot choisi (1). Ouvre l éditeur sur l effet du slot choisi (page Effets du Twister, `VL.fx_slot`) de la source choisie (entrée ou looper, `VL.fx_editor_focus`) ; déjà ouvert = retour à la page 11 sans fermer ; slot vide = rien (ligne dans le log). Build `10dec-t11b`. Banc `tfxedit.lua` (11). Au banc seulement.

- **10 déc. (48)** : `go t11` : **le focus = le dernier effet touché** sur la source choisie (rush `fx2`, pad, web : `VL.fx_last`, posé par `set_fx` / `set_fx_launch`) ; sinon l effet allumé ; sinon le slot choisi. Build `10dec-t11d`. Banc `tfxedit.lua` (14). Au banc seulement.

- **10 déc. (49)** : `go t11` : éditeur **déjà ouvert sur un autre effet** → bascule sur l effet focus (avant : restait sur le 1er ouvert, d où « fx3 ouvre toujours fx2 ») ; `VL.fx_editor(..., keep)`. Build `10dec-t11e`. Banc `tfxedit.lua` (15). Au banc seulement.

- **10 déc. (50)** : `go t11` ferme **toutes les autres fenêtres d effet** des pistes Dripsody (entrées, loopers, aux, effets dans les containers, fenêtre looper) pour n en garder qu un d édité (`VL.fx_close_floats`) ; l appui long FX SLOT / SEND garde son comportement (inchangé). Build `10dec-t11f`. Banc `tfxedit.lua` (16). Au banc seulement.

- **10 déc. (51)** : **looper SUIVANT / PRÉCÉDENT partout** : rush `sel next` / `sel prev` (aussi `suiv` / `prec`, `H.sel(v)`, qname `looper_next` / `looper_prev`) ; Launchpad : `looper_next` / `looper_prev` dans la file (fait le tour L1..L8, groupe suivi, `sel_kind` = looper, build `10dec-lstep`) ; Dashboard / miroir : boutons globaux **LOOPER SUIVANT / PRECEDENT** (`g_lnext` / `g_lprev`) ; MIDI Learn : cibles `act:looper_next` / `act:looper_prev` (onglet Pages, file `NowUndo_VLcmd`) ; assistant + aide du Scenario. Existait déjà : pédalier, SL25. Bancs `tlstep_lp.lua` (5), `tlstep_rush_scn.lua` (4). Au banc seulement.

- **10 déc. (52)** : **ACTION QUANTIZE** (JSFX V3.27, slider 79 `act_q`, param **73**) : reverse (cmd 4 / 5 / 50), pas de pitch / vitesse (cmd 20 / 21 / 54 / 55) et In / Out venus de l extérieur (gmem +160, pas ceux que le JSFX génère de ses sliders / de la modulation) sont **mis en file (8 entrées) et rejoués sur la prochaine fraction du cycle de lecture** : 1/16, 1/8, 1/4, chaque cycle, tous les 2 ou 4 cycles (`qa_*`, compteur `qa_cyc`, rejoué en réécrivant gmem +48 / +160 au début du bloc suivant : ≤ 1 bloc de retard). **Instant (0) = comportement normal** ; repasser en Instant libère tout de suite la file ; Clear / looper arrêté = file abandonnée ; l édition In / Out : dernière valeur gagne. Valeurs de pitch / vitesse ABSOLUES (knobs) et modulation **non** quantisées. Scenario : rush `aq off|1/16|1/8|1/4|1|2|4` (toggle : valeur ↔ off ; alias `aquant`, `actq`), `aqn 0..6` = knob continu (Dashboard : objet « commande libre » `aqn 0..6`). **Pas fait** : knob Twister / MIDI Learn natifs et lecture de la valeur (pas de case libre dans le snapshot) ; la valeur n est lisible que dans REAPER (paramètre « Action Quantize »). JSFX : rouvrir le projet. Bancs `tools/tactq.py` (18, JSFX), `taq_rush.lua` (7) ; 43 bancs JSFX identiques à avant. Au banc seulement.

- **10 déc. (53)** : **Action Quantize : knob** (JSFX publie `act_q` en gmem **`127000 + looper`**, nouvelle zone) : entrée `act_q` ajoutée à `CU_KNOBS` (identique Twister / MIDI Learn : écriture param 73, lecture "z0", libellés Instant / 1/16 / 1/8 / 1/4 / 1 cycle / 2 cycles / 4 cycles), donc knob de la page 7 Custom du Twister et cible MIDI Learn (famille In / Out) ; catalogue du Dashboard : knob « Action Quantize » (lecture `z`). Les boutons de pas (Pitch ±1 / ±12, Speed ±1 oct, Reverse, Ping-Pong) sont quantisés ; les knobs de réglage restent instantanés. Banc `tactq.py` (20). Au banc seulement.

- **10 déc. (54)** : rush **`a/d`** (ou `ad`) = BASCULE A <-> D (`all a/d` = les 8) : tous les loopers visés vont dans le MÊME mode (l'inverse de celui du 1er traité), même s'ils étaient mélangés ; pad allumé = tous en D. Avant : `a/d` était lu comme une liste « a puis d » (annulait tout). `all a` / `all d` inchangés (pad `a` en toggle = `d`, règle du 10 dec. (39)). Banc `tools/trush_adtog.lua`. Au banc seulement ; cause exacte du « ne fait pas ce qu'on attend » non confirmée.

- **10 déc. (55)** : **Dashboard + miroir** : (1) **reset par accord** dans le pont (`DB.CHORD` / `DB.HELD`, op `B`) : Pitch -1 + Pitch +1 (ou -12 + +12) tenus ensemble = pitch à 0 (param 4), Speed -1 oct + +1 oct = vitesse x1 (param 3) ; le 2e appui ne fait pas son pas, relâcher réarme ; marche pareil pour la page web et le miroir (même pont). Limite : le 1er appui a déjà fait son pas, et avec Action Quantize actif ce pas en attente part encore après le reset. (2) **miroir** (build `10dec-dm2`) : charge `nowundo_persist.lua`, sauve sa place toutes les 0,4 s (avant 1 s) et ignore une taille invalide en fermeture. Banc `tdash_bridge.lua` (73). Au banc seulement ; cause exacte du « ne mémorise pas » non confirmée.

- **10 déc. (56)** : **Action Quantize : actions en attente qui CLIGNOTENT** : le JSFX publie le masque des actions en file (1 reverse / ping-pong, 2 pitch, 4 vitesse, 8 In / Out) en gmem **`127100 + looper`** (`qa_mask`) ; Launchpad (build inchangé) : pad de statut du looper en `armed` (clignote) quand le masque est non nul (`looper_status` enveloppe `looper_status0`), pads de rush dont l'action (rev / pp / pitch / speed / in / out, sans virgule) correspond au masque du looper visé (`VL.qa_kind`) ; Dashboard web + miroir : boutons reverse / ping-pong / pitch ± / speed ± clignotent (pont : `qa<looper>:<masque>` dans les valeurs G). Retour utilisateur « Action Quantize a fonctionné une fois puis plus rien » : **non reproduit au banc** (6 actions de suite sur chaque réglage OK) ; pistes : pad `aq` en toggle (2e appui = off), `act_q` remis à 0 par REAPER ; les voyants montreront si une action reste coincée. Bancs `tactq.py` (24), `tqa_blink_lp.lua` (6), `tdash_bridge.lua` (75). Au banc seulement.

- **10 déc. (57-58)** : **ACTION QUANTIZE ÉTENDU À TOUTES LES ACTIONS** : sont mises en file (≤ 8) et rejouées à la fraction du cycle toutes les commandes de jeu (`qa_cmd` : rec / dub, play / stop, reverse / pp, slicer, cloud, link, replace, multiply, one-shot, pas de vitesse / pitch, full loop, BR, mute, warp, dub A/D, auto, REC long / overdub) **et le pitch / la vitesse, knobs compris** (ids 3 / 4 / 69, et 74 / 75 = valeur fixe des rushes / boutons) : **la dernière valeur réglée est gardée et envoyée à la frontière** (dernière valeur gagne). Anti-boucle : le retour publié (gmem +3 / +4, snapshot) montre la valeur EN ATTENTE (`qa_pub_speed` / `qa_pub_pitch`), donc un contrôleur qui relit ne réécrit pas l'ancienne valeur. **Un 2e appui identique sur une bascule déjà en attente l'ANNULE** (`qa_tgl`). **Restent instantanés** : clear, undo / redo, restart, part, reset, sync / drop / import, modes, réglages (scale, quantize, mix, volume...), **looper vide / arrêté / en REC** (`qa_ok`), Action Quantize = Instant. Masque des voyants (gmem `127100 + i`) : 1 reverse, 2 pitch, 4 vitesse, 8 In/Out, 16 autres. Bancs `tactq.py`, `taq_rush.lua` (11). Au banc seulement.
- **10 déc. (59)** : Dashboard / miroir : boutons globaux **EXCLU (double appui = SUPER EXCLU)** (`g_exclu` : 1 appui = `exclu`, 2e appui < 0,4 s = `sexclu`) et **SUPER EXCLU** (`g_sexclu`), allumés d'après `excl_state`. Banc `tdash_bridge.lua` (78). Au banc seulement.

- **10 déc. (60)** : Dashboard / miroir (pont) : **double appui sur CLEAR = clear des 8 loopers** (2e appui < 0,4 s → rush `clearall` ; CLEAR FULL → `clearallfull` ; pas sur la cible « tous ») ; **REC en mode EXCLU** : le bouton `rec` ne fait plus de cmd 1 directe quand `excl_state` est actif mais envoie `dashrec_N` au Launchpad (N = looper visé, 0 = sélection) qui exécute `exec("rec_overdub", nil, cibles)` = même chemin que le pad REC (synchro, groupes en cours stoppés). Hors EXCLU : inchangé. Bancs `tdash_bridge.lua` (82), `tdashrec_lp.lua` (2). Au banc seulement (groupe en EXCLU réel non testé).

- **10 déc. (61)** : **EXCLU / SUPER EXCLU : REC sur un nouveau groupe = l'unité précédente encore en REC (états 1 / 7 / 8) sort du REC PUIS passe en STOP** (avant : sortait du REC et continuait de jouer). `LPF.excl_exit_and_stop` (cmd 1, ou cmd 2 si en attente) + `VL.excl_stops_tick` (cmd 3 dès que le looper joue, abandon après 15 s), appelés dans `VL.excl_before_rec` / `VL.excl_poll`. Banc `tools/texcl_prevstop.lua` (3). Au banc seulement (groupe EXCLU réel non testé).

- **10 déc. (62)** : (1) **Action Quantize : un bit par action** dans le masque des voyants (gmem `127100 + i`, `qa_obit` : rec 16, play/stop 32, replace 64, auto-rep 128, multiply 256, one-shot 512, auto 1024, mute 2048, dub A/D 4096, link 8192, warp 16384, slicer 32768, cloud 65536, BR 131072, full loop 262144 ; 1 rev/pp, 2 pitch, 4 vitesse, 8 In/Out) : avant, UN seul bit 16 faisait clignoter TOUS les boutons « autres » ensemble ; maintenant seul le bouton de l action en attente clignote (Dashboard, miroir, pads de rush `VL.qa_kind`). (2) **SUPER EXCLU / EXCLU : retour sur un looper DÉJÀ ÉCRIT pendant qu une autre unité enregistre** = attend la sortie du REC de l autre (phase `wait_exit` : l appui fait SORTIR l autre du REC (cmd 1, sans stop), 2e appui = annule, abandon 5 min), puis bascule normale (`VL.excl_replay`) ; un REC sur un looper VIDE (nouveau groupe) garde le comportement du (61) (l unité précédente sort du REC puis STOP). Banc `texcl_prevstop.lua` (6). Au banc seulement.

- **10 déc. (63)** : (1) JSFX : **chien de garde de la file Action Quantize** (`qa_t0`) : une file qui ne se vide pas en 6 cycles (au moins 8 s) est abandonnée (hypothèse du retour « REC>DUB clignote et la quantisation est ignorée » : file pleine à 8 = voyant bloqué + `qa_push` refuse → actions instantanées ; cause exacte non confirmée). (2) Launchpad : journal **`Dripsody_excl_diag.txt`** (dossier de REAPER) : chaque REC en EXCLU / SUPER (cibles, état / boucle / groupe des 8 loopers, job) + étapes du retour différé (`wait_exit`). Retour utilisateur en attente : « overdub impossible sur le premier looper en super exclu quand le 2e crée sa boucle » (non reproduit au banc, voir ce fichier). Au banc seulement.

- **10 déc. (64)** : EXCLU / SUPER EXCLU : **retour sur un looper déjà écrit pendant qu un autre enregistre = comme pour un looper vide** : l autre sort du REC puis passe en STOP (`excl_exit_and_stop`), et l action du looper touché (overdub) part normalement tout de suite. **Remplace la phase `wait_exit` du (62)** (supprimée du flux). Banc `texcl_prevstop.lua`. Au banc seulement.

- **10 déc. (65)** : (1) **Action Quantize coincé après un One-Shot** (cause trouvée au banc `tactq.py` n° 9) : One-Shot arrêté = la tête ne bouge plus, donc `qa_tick` n était jamais appelé et la file restait pleine (voyant qui clignote, nouvelles actions instantanées) ; maintenant une file part tout de suite tant que le One-Shot est arrêté. Le chien de garde du (63) reste en filet. (2) EXCLU / SUPER EXCLU : `excl_exit_and_stop` **libère la synchro de la part avant de sortir du REC** (sinon l autre looper attendait un point de synchro du maître = « continue d enregistrer » ; chaque looper a sa propre synchro). Au banc seulement.

- **10 déc. (66)** : **RÈGLE EXCLU / SUPER EXCLU (dite par l'utilisateur, à ne plus changer)** : REC sur un autre looper (vide ou écrit) : (a) l'autre unité **joue** → on attend la **fin de sa boucle**, elle s'arrête et le nouveau looper démarre (voie `excl_arm_switch`, le looper reprend à son début) ; (b) l'autre unité est dans son **1er enregistrement** (états 1 / 8) ou en attente de REC (7) → elle sort du REC (synchro de sa part libérée, cmd 1 ; cmd 2 si 7) et **s'arrête INSTANTANÉMENT** (`excl_exit_and_stop`, STOP dès qu'elle joue), et le nouveau looper démarre **tout de suite**. Les essais « attendre la sortie » (62) / `wait_exit` (jamais créé maintenant) étaient FAUX. Banc `texcl_prevstop.lua`. **Quantisation (Action Quantize « 1 cycle », bouton REC/DUB du Dashboard qui clignote puis actions instantanées) = problème SÉPARÉ, toujours OUVERT** (non reproduit au banc, voir 65). Au banc seulement.

- **10 déc. (67)** : EXCLU : retour sur le looper 1 pendant que le 2 fait son 1er REC = « plus moyen d enregistrer » (retour utilisateur, NON reproduit au banc ; hypothèse : le travail `rec` / `adopt` du looper 2 reverrouillait la synchro sur lui à sa sortie de REC, le 1 attendait alors un point de synchro qui ne vient jamais). Correctif : ce travail est jeté avant `excl_exit_and_stop`. **Cause non confirmée** : si ça persiste, lire `Dripsody_excl_diag.txt`. Au banc seulement.

- **10 déc. (68)** : **EXCLU / SUPER EXCLU** : (1) **PLAY/STOP = même bascule que REC mais le looper visé se met en LECTURE** (`VL.excl_before_rec(targets, play)`, JSFX cmd **26** = départ armé en lecture, 25 = arrêt armé ; seulement sur un looper ARRÊTÉ avec une boucle ; sinon STOP / PLAY normal ; l autre unité en 1er REC = sortie + stop instantanés puis play tout de suite) ; Dashboard : `stop_play` sur un looper arrêté en mode EXCLU passe par `dashplay_N` (comme `dashrec_N`). (2) **Clignotement** : le masque JSFX 127100 prend un bit quand un départ / arrêt est armé (16 = REC, 32 = PLAY/STOP) → pad REC, pad PLAY/STOP, pad de statut, boutons REC et STOP/PLAY du Dashboard clignotent en attente. (3) **JSFX : au départ armé (cmd 26 / 29) le looper repart de son DÉBUT et son horloge interne est réinitialisée** (`part_sp = 0`, `clk_cyc = 0`, `master_pos = 0`, saut à `eff_start` / fin en reverse). Bancs `texcl_prevstop.lua` (PLAY), `tactq.py` (n° 10). Au banc seulement. Pas fait : pad de statut du haut (tap) ne passe pas par cette bascule.

- **10 déc. (69)** : **sélection des 8 entrées + sends vers l entrée choisie** : Launchpad publie `nowundo_vl/sel_kind` ("in" / "l") et `sel_in` ; op `INSEL,k` (web_cmd) = `VL.select_input(k)` ; Dashboard web + miroir : boutons **I1..I8** après L1..L8 (allumé = entrée choisie, valeur `selin` du pont). Scenario : un send aux **sans cible écrite** (`aux2 0.5`) vise l entrée choisie quand le dernier choix du Launchpad est une entrée (`H._autgt`), sinon le looper / groupe comme avant ; cible écrite (`l1 aux2`) inchangée. Entrée choisie = boutons L1..L8 éteints (plus de looper actif). Pas fait : knobs d envoi du Dashboard (restent sur les loopers). Banc `tsend_insel.lua` (4). Au banc seulement.

- **10 déc. (70)** : rush **`fxwet`** (alias `wet`, `fwet`, `fxmix`, `drywet`) = **dry/wet COMMUN des 4 slots d effets** de la cible : looper = slots 1-4 des pistes 11-18, entrée = slots 2-5 des pistes 2-9 (1er container = instrument, intact) ; valeur 0..1 ou %, **plage `fxwet 0..1` = knob continu** (Dashboard : objet « commande libre », Twister Custom / MIDI Learn : rush continu) ; cible = `l3`, `g2`, `in1`, `all`, `all in`, ou sans cible = la sélection (looper OU entrée selon le dernier choix, `H._autgt`). Launchpad : `VL.fxwet_cmd` (`fxwet_l_<i>_<milliemes>` / `fxwet_in_<k>_<milliemes>`) écrit le paramètre `:wet` de chaque container (`TrackFX_GetParamFromIdent`). Les slots vides sont ignorés. Pas fait : knob natif Twister / MIDI Learn (passer par un rush continu). Bancs `tfxwet_rush.lua` (6), `tfxwet_lp.lua` (6). Au banc seulement (`:wet` réel de REAPER non testé).

- **10 déc. (71)** : **Dashboard : « Valeur au Clear » d un knob / slider** (facultative, vide = comportement inchangé) : propriété de l objet (web : champ sous Allumage ; miroir : menu « Valeur au Clear… »), rangée dans le **10e champ** de l objet (réservé à l allumage des boutons, donc sans conflit ; disposition inchangée si vide). Le pont (`DB.clear_tick`) surveille le compteur de clear du JSFX (gmem `112000 + i*60 + 12`) et, quand un looper est vidé, rejoue `V` sur les knobs qui le visent (catalogue : unité du réglage, CE looper + son groupe ; commande libre / rush continu : position 0..1, sa cible). Marche pour la page web ET le miroir (côté pont), même page fermée. Valeurs actuelles jamais modifiées. Banc `tdash_clear.lua` (9). Au banc seulement.

- **10 déc. (72)** : **knobs d envoi aux de l ENTRÉE** (Dashboard, commande libre `aux2 0..1` / `in aux2 0..1`) : le pont (`DB.realx`) lisait toujours le looper sélectionné (ou rien pour `in aux…`) → le knob gardait la valeur du looper. Maintenant sans cible + dernier choix = entrée (`sel_kind` / `sel_in`), ou `in aux…`, lisent l envoi de l entrée (gmem 6164). Launchpad : `VL.aux_publish` publie aussi la valeur **mémorisée** de l envoi propre d une entrée (`LPF.aux_own`) quand il n y a pas d envoi REAPER réel (avant : 0). Banc `tinsend_read.lua` (11). Au banc seulement (publication Launchpad non benchée).

- **10 déc. (73)** : **page 1 du Launchpad : permutations de cases « toutes seules »** : cause = l échange à la souris (relâcher sur un autre pad des lignes 2-8 = échange, boucle gfx du Launchpad) se déclenchait sur un simple clic qui glisse d un pad à l autre. Maintenant l échange exige **appui tenu ≥ 0,4 s ET relâchement au MILIEU du pad cible** (pas sur le bord) ; sinon rien ne bouge et une ligne « glisser IGNORE (tenu x s, point fx/fy) » est écrite dans `Dripsody_swap_diag.txt`. Page 4 (déplacer un rush) inchangée. Au banc seulement (boucle gfx non benchée : relue + luabal / luastr / lualoc).

- **10 déc. (74)** : **rushes écrits dans les ITEMS VIDES de REAPER** (Scenario, `H._it_poll` / `H._it_scan` / `H._it_run` / `H._curve`) : un item sans prise dont les notes ne sont pas vides = un rush (lignes jointes par des virgules, cible = sélection, pas de préfixe) exécuté quand la LECTURE franchit son début (pas sur un saut de curseur). **Item continu** (plage `a..b`, ex. `l1 fb 0.2..0.9`) : x va de 0 à 1 sur la longueur de l item, remappé par une ligne `courbe lin|exp|log|s|tri|inv|pts 0,0.5,1`. Ligne `gate` = tenu pendant la durée de l item (relâché à la fin / à l arrêt). Précision ~30 ms. Banc `tools/titem_rush.lua` (13). Scenario doit tourner ; au banc seulement (vrais items REAPER non testés).

- **10 déc. (75)** : rush **`pan`** = panoramique de la piste du looper (11-18) / de l entrée (2-9) : `pan -0.5` ou `pan -50%` (-1 gauche .. 0 centre .. 1 droite), cible `l3` / `g2` / `in1` / `all` / `all in` ou la sélection (looper OU entrée selon le dernier choix, `H._autgt`), plage `pan -1..1` = knob continu (Dashboard : commande libre). Scenario `H.pan` → commande `pan_l_N_v` / `pan_in_N_v` (v = (pan+1)*1000) → Launchpad `VL.pan_cmd` (`D_PAN` de la piste). Bancs `tpan_rush.lua` (7), `tpan_lp.lua` (5). Au banc seulement.

- **10 déc. (76)** : `pan` : le Launchpad rafraîchit l interface après `D_PAN` (`TrackList_AdjustWindows`) et écrit `Dripsody_pan_diag.txt` (`[10dec-pan2]` : commande, piste, pan avant / voulu / relu). Retour utilisateur « pan ne bouge pas dans REAPER » : cause non confirmée (Launchpad pas rechargé ? rafraîchissement ?). Au banc seulement.

- **11 déc. (77)** : rush **`gain`** = volume (`D_VOL`) de la piste d ENTRÉE 2-9 seulement : `gain -6db` / `gain 0.5` (1 = 0 dB, plafonné à +12 dB), cible `in1`, `in1/3`, `all in` / `all`, sinon l entrée choisie (`sel_in`, 1 par défaut ; jamais un looper : `l2 gain` ne fait rien) ; plage `gain -60db..0db` = knob continu (courbe de fader). Scenario `H.gain` → `gain_in_<k>_<milliemes>` → Launchpad `VL.gain_cmd`. Bancs `tgain_rush.lua` (7), `tgain_lp.lua` (4). Au banc seulement.

- **11 déc. (78)** : rushes **continus du Master Sync (MSV3)** : **`atempo`** (alias `autotempo`) = réglage « Auto-Tempo : temps forcés » (slider 10 du MSV3) : `atempo 0` = AUTO, `atempo 8` = 8 temps, **`atempo 0..64` = knob continu** (0 = auto puis le nombre de temps, entier, borné 0..64 ; GATE relâché / toggle éteint = retour en AUTO) ; **`autosync 0..1`** et **`startsync 0..1`** acceptent aussi une valeur / plage (< 0,5 = off, >= 0,5 = on, `H._knobonoff`). Exécuté par le Scenario (`H._atmp`, cherche le paramètre par son nom, repli sur le 10e si MSV3 récent). Banc `tools/tatempo.lua` (12). Au banc seulement (MSV3 réel non testé ; un ancien MSV3 sans le slider 10 donne un message).

- **11 déc. (79)** : **TAP TEMPO + « se fier au tempo de REAPER »** : rush `tap` (alias `taptempo`) = un appui de tap, tempo moyen des derniers appuis (≤ 2 s d écart, 2 appuis mini) appliqué à REAPER (`SetCurrentBPM`), `tap 120` = fixe le tempo ; rush `rtempo` (alias `hosttempo`, bascule, `on` / `off`, GATE) = nouveau réglage MSV3 **slider 11 « Auto-Tempo : se fier au tempo de REAPER »** : le nombre de temps de la boucle maître = celui dont le tempo colle le mieux à celui de REAPER (priorité sur l estimation 112 BPM et sur le Loop Beats du looper, mais pas sur `atempo N` forcé). MSV3 : rouvrir le projet. Bancs `ttap.lua` (6), `tmsv3.py` (+3). Au banc seulement.

- **11 déc. (80)** : `tap` : le tempo trouvé s affiche dans la **barre d état du Launchpad** (« TAP : xx BPM », 8 s après le dernier appui ; ExtState `nowundo_vl/tap_info` écrit par le Scenario, build `11dec-tapinfo`) en plus du bandeau du Scenario. Au banc seulement.

- **11 déc. (81)** : pad / bouton `rtempo` : **reste allumé tant que le MSV3 se fie au tempo de REAPER** (le MSV3 publie le réglage en gmem **920**, le Scenario le lit : sonde `H._probe`, mode Auto du Dashboard = bascule). `tap` reste un simple appui (pas d état). MSV3 : rouvrir le projet. Au banc seulement.

- **11 déc. (82)** : **nouvel effet `NowUndo/Effects/NU_Spectral.jsfx`** (idée AudioSculpt, validée à l'oreille sur un prototype Python : freeze spectral et décalage des aigus plaisent) : FFT 2048 (Hann, recouvrement 75 %, retard 2048 échantillons déclaré à REAPER par `pdc_delay`) ; **Freeze** (fige les amplitudes, phases au hasard, lissage réglable, « au-dessus de » = ne fige que les aigus), **Décalage** en Hz à partir d'une fréquence (rotation de phase d'une image à l'autre, sinon -3 dB ; pas de 23 Hz à 48 kHz), Mix ; sans freeze ni décalage aucune FFT (son inchangé). Réglages 1..4 = Freeze, Freeze au-dessus de, Décalage, Décalage à partir de (page d'édition du Twister / `par<N>`). Coût estimé : FFT 2048 ≈ 20 µs, 4 par 512 échantillons en actif ≈ 0,8 % d'un cœur par instance (estimation au banc, pas mesuré dans REAPER). Banc `tools/tspectral.py` (13) ; `eel2py.py` : `fft` / `ifft` (numpy) et la liste `global(...)` n'était pas comprise (prise pour des locales). Ajouté à la liste ReaPack de `NowUndo_Setup.lua`. **Pas fait** : sonagramme dans 8Waves (à mesurer d'abord : doit rester presque gratuit en CPU), effacement / flou de bandes. Au banc seulement ; JSFX nouveau : rien à rouvrir, l'ajouter à un slot.

- **11 déc. (83)** : **Action Quantize** (retour utilisateur : « marche sur quelques actions puis REC/DUB clignote et tout repart en instantané », test en lecture simple avec reverse / pitch / Link P/S, depuis des objets du Dashboard). (1) **Cause trouvée au banc, mais pas forcément la sienne** : pendant un **Multiply** la boucle s'allonge sans jamais reboucler (`wrapped` jamais vrai), donc en **1 / 2 / 4 cycles** la file ne se vidait jamais (voyant qui clignote, file pleine à 8, actions suivantes instantanées jusqu'au chien de garde de 8 s). Corrigé : chaque rallonge de Multiply compte comme un cycle (`qa_cyc`, `qa_tick(1)`) **et** filet indépendant des tours de boucle (une file en 1 / 2 / 4 cycles qui attend plus de (cycles + 1) durées de boucle part d'elle-même). (2) **Link P/S (cmd 8) n'est plus quantisé** (demande de l'utilisateur) ; le Scaler (réglage 70) ne l'a jamais été. (3) **Son cas exact (lecture simple, reverse + pitch + Link, avec / sans Scaler) NON reproduit** : 6 passes aléatoires au banc (`_qascn`, non gardé) sans blocage. Si ça revient : demander quelle valeur d'Action Quantize, si le looper était en dub, et si ça se débloque tout seul après ~8 s (= file coincée) ; piste non vérifiée : écho du Dashboard qui réécrit une valeur de pitch que le Scaler arrondit (`wr_qsame` compare avant arrondi). Banc `tactq.py` (+10 contrôles : Multiply, Link / Scaler instantanés). JSFX V3.27 : rouvrir le projet. Au banc seulement.

- **11 déc. (84)** : **Action Quantize : journal de diagnostic** (le blocage « au bout de quelques actions » de l'utilisateur n'est PAS reproduit au banc, le correctif Multiply (83) ne le concernait pas). JSFX V3.27 : `qa_log` note chaque événement de la file dans un anneau gmem **`127400 + looper*40`** (+0 compteur, 12 événements de 3 cases : code, a, b ; codes 1 mise en file, 2 REFUSÉ file pleine, 3 REFUSÉ `qa_ok` faux (état / act_q / boucle / rejeu), 4 rejoué, 5 chien de garde, 6 filet de durée, 7 annulée par doublon) ; Launchpad (build **`11dec-aqdiag`**, `VL.aq_poll`) les écrit dans **`Dripsody_aq_diag.txt`** (dossier de REAPER, 200 lignes) avec l'état du looper, act_q et les voyants. **À lire dès que l'utilisateur renvoie le fichier** après un blocage (la ligne REFUSÉ / CHIEN DE GARDE dit pourquoi). Bancs `tactq.py` (+4), `taq_diag.py` (9, Lua via lupa). JSFX : rouvrir le projet ; Launchpad : relancer. Au banc seulement.

- **11 déc. (85)** : **Action Quantize : cause trouvée dans le journal de l'utilisateur** (2e réglage de pitch resté en file, jamais rejoué, chien de garde 8 s) : `qa_pop` n'avait le droit de rejouer qu'à bloc où gmem **+48, +160 ET +180 étaient tous vides** ; un écrivain qui garde une boîte occupée (knob du Dashboard qui réécrit sans cesse, retries `DB.ptry`) affamait toute la file → voyant bloqué, file pleine, actions instantanées. Maintenant la boîte est vérifiée **par type d'entrée** dans `qa_pop` (commande : +48 ; In/Out : +160 ; réglage : la 1re libre de +180 / +195 / +197). Le journal ne note plus le « REFUSÉ qa_ok faux … rejeu 1 » (c'était le rejeu lui-même). Banc `tactq.py` n° 14 (boîte +180 réécrite à chaque bloc : avant = file bloquée). **Pas expliqué** : le voyant 16 (REC/DUB) dans le journal vient d'une action « autre » en file ou de l'armement EXCLU (`xarm` 3/4). JSFX : rouvrir le projet. Au banc seulement.

- **11 déc. (86)** : Action Quantize, **le blocage persiste après (85)** (2e journal : un pitch mis en file à 12:14:00 n'est JAMAIS rejoué ; les suivants ne fusionnent pas avec lui et partent seuls, « reste 1 » + voyant 16 jusqu'au bout ; pas de chien de garde car **`qa_t0` était remis à zéro à chaque rejeu**). Cause du non-rejeu **non trouvée** (hypothèse : l'entrée restante est d'une AUTRE part que les écritures suivantes ; le bit 16 = action « autre » ou REC armé). Ajouts pour la trouver : (1) chaque entrée porte son heure (6e case) et **`qa_expire`** abandonne une entrée coincée > 8 s (au moins 6 cycles) SANS vider les autres (la file ne reste plus bloquée) ; (2) journal : code 8 « ENTREE ABANDONNEE » et code 9 « FILE : 1re entrée restante = type / part / id ; la nouvelle = part / type » à chaque mise en file quand la file n'est pas vide. Launchpad build `11dec-aqdiag2`. **À lire dans `Dripsody_aq_diag.txt`** après un nouveau blocage. JSFX : rouvrir le projet ; Launchpad : relancer. Au banc seulement.

- **12 déc. (87)** : **Action Quantize : la MODULATION de REAPER (LFO, side-chain, enveloppe, souris sur le slider) est maintenant quantisée** pour **Pitch (slider 2) et Speed (slider 1)** (retour utilisateur : « un LFO sur mon paramètre n'est pas quantisé »). Au début de `@block`, une valeur posée par REAPER (écart avec `pitch_seen` / `speed_seen`) est mise en file (`qa_push(2, ...)`, dernière valeur gagne) et le slider est remis à la valeur tenue ; elle part à la fraction / au cycle comme un knob (un LFO = valeur échantillonnée sur la grille). Instant / looper vide ou en REC : inchangé. **Limites** : seulement Pitch et Speed (In / Out, Cloud, mix, etc. restent directs) ; un geste à la main sur ces sliders dans REAPER est aussi quantisé ; si REAPER réécrit la base du LFO quand le JSFX remet le slider, à vérifier. Banc `tactq.py` n° 15. JSFX : rouvrir le projet. Au banc seulement.

## Outils de test (`tools/`)

- Vérifs rapides : `eelcomment.py`, `eelorder.py` (JSFX), `lualoc.py`, `luabal.py`, **`luastr.py`** (Lua : chaîne coupée par un vrai retour à la ligne).
- **Piège Bash ici** : dans un heredoc, `\n` d'un script Python peut devenir un vrai retour à la ligne → toujours passer `luastr.py` après une modif Lua (bug du 6 déc., `ck2`).
- JSFX au banc : `eel2py.py` + `bench.py` traduisent le JSFX en Python ; scripts `t*.py` (copier le JSFX en `v327.jsfx` dans `tools/`,
  puis `cd tools && python3 tXXX.py . v327.jsfx …`). `tprof.py` / `tpeak.py` = coût par échantillon / par bloc.
- Lua : `pip install lupa` → `python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='<script>'; l.execute(open('tools/tXXX.lua').read())"`
  (faux `reaper` ; Launchpad avec `VL_TEST = true`, 8Waves avec `W8_TEST`).
- Web : Playwright (`node tools/*.js`, `reaper_main.js` simule le `main.js` de REAPER).
