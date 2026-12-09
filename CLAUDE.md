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

- **`dripsody-dev3`** = branche de travail courante (créée le 9 déc. depuis `claude/magical-carson-398z7u`, qui contient TOUT :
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
  Clavier → bus MIDI n), `NU_SH.jsfx` (S&H rapide, posé / retiré tout seul par `nowundo_mod.lua`), `NU_Drummer.jsfx` (batteur MIDI façon Drummer de Logic, à poser avant un instrument de batterie ; styles appris dans `NowUndo/Drummer/*.txt` → local `Data/NowUndo_Drummer/`, faits par `tools/drum_learn.py`), `master_synchro` (**MSV3**, seul maître de la synchro + Auto-Tempo), `Effects/NU_*.jsfx` (effets du pack, MIT).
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
**`200000 + i*300`** table rythmique du looper pour le batteur (+0 compteur, +1 nb de pas, +2 part*10, +3 joue, +10.. graves, +140.. aigus) · `116000..123999` copie Slicer (cmd 41) · `125000..125539` presse-papiers Slicer, `125990-992` fichiers · `129900+n` mode MIDI de l'entrée,
`129910+n` cible clavier, `129930`, `129940+n` canal, `129960+n` contrôleur actif, `129970+n` All Notes Off (compteur) · `130000` anneau du tap · `150000 + L*3000` piano roll · `180000` édition MIDI.

**Commandes (+48)** : 1 rec/dub · 2 clear · 3 stop/play · 4 reverse · 5 ping-pong · 6 slicer · 7 cloud · 8 link · 9 replace (→ auto-replace si
Auto) · 10 auto-replace · 11 clear full · 12 part · 13 multiply · 14 undo · 15 redo · 16 restart · 17 re-rec · 18 one-shot (une passe) ·
19 auto · 20 speed step · 21 pitch step · 22 full loop · 23 quantise · 24 reset · 30 exclu · 31/32 import · 33 beat repeat · 34-36 drop ·
37 mute · 38 warp · 39 dub A/D · 41 copie slicer · 42/43 copier/coller slicer · 44 clear all slicer · 45 quitter one-shot (boucle arrêtée) ·
47 quantize des notes · 48 édition MIDI. **Paramètres (+180)** : 3 speed, 4 pitch calé, 5 mix, 7 fade, 19 fdbk, 20 dégr., 21 stéréo, 22 out vol,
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

- **9 déc. (nouvelle base)** : branche **`dripsody-dev3`** créée depuis `claude/magical-carson-398z7u` ; journal du 6 au 9 déc.
  déplacé dans `docs/HISTORIQUE.md` (« Journal du 6 au 9 déc. ») ; résumé ci-dessus (État, En attente).
- **9 déc. (réinjection entre loopers)** : boucle 1 → 2 → 3 → 1 en Auto-Replace (mode D) : le son baissait à chaque génération et le
  pitch cessait d'évoluer. Cause : le Launchpad baissait de **-6 dB chaque envoi d'une boucle L → L** (`feedback_policy = "attenuate"`) →
  -18 dB par tour → sous Auto Thresh → l'Auto-Replace ne s'ouvrait plus. Corrigé (build **`9dec-fb0`**) : politique `"allow"` (0 dB),
  et `LPF.set_send_open` n'écrit plus le volume qu'à l'ouverture (ou s'il vaut encore l'ancien -6 dB) : un volume d'envoi réglé à la main
  n'est plus écrasé. Banc `tools/tfbring.lua` (l'ancienne version échoue). Non testé dans REAPER.
- **9 déc. (All Notes Off)** : 1er essai (CC 123 automatique quand une entrée se tait) : **refusé** par l'utilisateur (pas la demande,
  et chez lui un seul instrument recevait + une note continue, cause non trouvée) → annulé. Refait comme demandé : **synthé activé en page 2**
  (`VL.set_route("in_l", a, b, true)`) → gmem `129970+a` += 1 → le tap de IN a envoie CC 64 = 0 + CC 123 sur les 16 canaux à son
  instrument (compteur « all notes off » dans sa fenêtre). Build Launchpad **`9dec-ano`**. Bancs `tools/tano.lua`, `tools/tclavtap.py`. Non testé dans REAPER.

- **9 déc. (couleurs des groupes)** : GROUP 1 rouge → **blanc** (`0xFFFFFF`, confondu avec REC), GROUP 2 bleu → **turquoise**
  (`0x00FFC8`, confondu avec les entrées) ; 3 vert et 4 magenta inchangés. Launchpad `GROUP_COL` (build **`9dec-gcol`**) + 8Waves
  `GROUP_RGB`. Puis, au choix de l'utilisateur : **1 orange (`0xFF7A00`), 2 bordeaux (`0xA0002A`)** (build **`9dec-gcol2`**).
  Orange = aussi la couleur des routes en feedback (L → L en boucle) ; bordeaux sombre sur LED. Non testé sur le Launchpad.

- **9 déc. (réinjection, suite)** : à 0 dB la boucle 1 → 2 → 3 → 1 disparaissait encore. Banc **`tools/tring.py`** (3 loopers en anneau,
  Auto-Replace, mode D) : sans pitch le niveau tient ; avec pitch -0,3 à -1 dB par passage. Cause : lecture granulaire (pitch) =
  somme des grains / somme des enveloppes, juste seulement si les grains qui se chevauchent sont identiques. Corrigé dans V3.27 :
  **compensation de niveau lente** (`gr_agc` : puissance moyenne des grains × 0,98 / puissance sortie, lissées 40 ms, gain 0,7..2).
  Banc : son continu stable (±0,2 dB sur 8 passages), son haché +1,4 dB en 8 passages (le soft clip borne) ; `tgrain.py` : même
  modulation qu'avant. Non testé dans REAPER.

- **9 déc. (Twister : couleur du looper)** : fenêtre du Twister, pages **4 Slicer, 5 Cloud, 6 Effets, 9 Looper** : fond teinté de la
  couleur du looper sélectionné (slider « Panel Color », gmem `160+i`, Auto = une par looper, mêmes teintes que 8Waves) + pastille
  « LOOPER n » à sa couleur dans la tête. Twister **`3.16-lcol`**. Pas fait : onglet Twister du web, encodeurs du vrai Twister.
  Vérifié : compilation + `lualoc` / `luastr` ; pas de rendu au banc, non testé dans REAPER.

- **9 déc. (Twister : pastilles de groupe)** : la pastille « paramètre pairé » des knobs (fenêtre du Twister) prend la couleur du
  groupe du looper (`GROUP_RGB` : 1 orange, 2 bordeaux, 3 vert, 4 magenta, comme le Launchpad), cerclée de blanc. Twister **`3.17-gpast`**.
  Compilation OK ; non testé dans REAPER. **Si on change les couleurs des groupes** : Launchpad `GROUP_COL`, 8Waves et Twister `GROUP_RGB`.

- **9 déc. (Twister web)** : mêmes changements dans l'onglet Twister de `NowUndo.html` (**web-tw 4.1**) : pages 4 / 5 / 6 / 9 = fond
  teinté + pastille « LOOPER n » à la couleur du looper ; pastilles de groupe (`GROUP_HEX`) ; **page 9 Looper** ajoutée au web (barre
  de navigation, bridge `PAGE` jusqu'à 9). Protocole `tw_knobs` : en-tête `page,Ln,RRGGBB` (pages 4/5/6/9), drapeau `g1..g4` par knob.
  Twister **`3.18-web`** (`LOOPER_RGB(l)`). Banc navigateur `tools/ttwlcol.js` (node + Playwright) : OK. Non testé dans REAPER.

- **9 déc. (Custom : Dub A/D + Gate)** : push **« Dub A/D »** (cmd 39, arg 0 = bascule) ajouté à `CU_BTNS` (Twister + MIDI Learn,
  famille Lecture), le push affiche **A** ou **D** (gmem +159). Case **Gate** des lignes « Custom P7 Push » du MIDI Learn : avant, le
  clic était ignoré (seules les lignes MIDI l'acceptaient). Stockée dans `NowUndo_MIDILearn/custom<n>g` (numéros des push, aussi dans
  les modèles) ; le Twister (**`3.19-gate`**) refait la fonction au **relâchement** du push matériel (page 7) → bascule tenue
  (Beat Repeat, Dub A/D...). Pas de gate pour les knobs, ni au clic dans la fenêtre / web. Bancs `tools/tcugate.lua`, `tools/tlearn_gate.lua`. Non testé dans REAPER.

- **9 déc. (Modulation dans le Learn et le Custom)** : famille **« mod »** dans `CU_KNOBS` / `CU_BTNS` (13 knobs = ceux de la page 10 +
  « Paramètre modulé » ; push : page Twister (`twpage_10t`), suivante, Sync (bascule), arrêter la choisie, tout arrêter) + table
  **`CU_MODPOS`** (position dans la page 10), identiques dans les 2 fichiers. Twister : une case Custom « mod » = le knob de la page 10
  (`CU.mod_cell`, `CU.mod_btn`, une seule fois, pas par looper). MIDI Learn : **10e onglet « Modulation »** (touche `:`), cibles
  `mod:<id>` jouées par le Twister via `nowundo_tw/tw_kcmd` (`K,10,knob,v` / `M,<id>`) → **le Twister doit tourner**.
  Page 10, **knob 16 = paramètre modulé** : libellé = son nom, texte = sa valeur en direct ; anneau / rotation = sa Base
  (un anneau qui suivrait le LFO ferait sauter l'encodeur). Twister **`3.20-mod`**. Bancs `tools/tmodcu.lua`, `tools/tmodlearn.lua`. Non testé dans REAPER.

- **9 déc. (paramètre modulé : couleur + échelle)** : knob 16 de la page 10 = **couleur du paramètre** (famille du réglage si c'est
  le looper Dripsody, via `M.ID2P` → `CU_KNOBS` ; sinon orange) ; **plage de modulation** dessinée sur son anneau (fenêtre) à
  l'échelle du paramètre (base, profondeur, direction : `CU.mod_range`) + point blanc = valeur en direct ; **Profondeur** affichée
  en unités du paramètre (« ±1500 Hz », `CU.mod_amp`, sinon %). Push « retour page d'avant » ajouté (toute la page 10 est dans
  l'onglet Modulation du MIDI Learn). Twister **`3.21-mcol`**. Pas fait : plage sur le web et sur le vrai Twister (un seul anneau). Non testé dans REAPER.

- **9 déc. (MIDI Learn : onglet Modulation visible)** : l'utilisateur ne trouvait pas Base / Profondeur / Vitesse / Forme… (au banc ils
  sont bien dans l'onglet 10). Onglets resserrés si la fenêtre est étroite (le 10e restait peut-être hors écran) + version dans le titre
  (`Dripsody MIDI Learn (9dec-mod)`) pour vérifier que la nouvelle copie est lancée. Non testé dans REAPER.

- **9 déc. (In / Out perdus comme cible de mlfo → « Container : Bypass »)** : diag de l'utilisateur : In (id 90) bien retenu à 17:09,
  puis cible = « Container : Bypass » du looper 8. Cause : les **miroirs** du Launchpad (`Virtual_Launchpad_routing.lua`, nouveau,
  et `_secondary`) appellent `VL.tick` → ils faisaient tourner **leur propre** suivi de modulation (`poll_touched` / `restore_touched`
  remettaient LEUR « dernier touché » dans REAPER, `sh_tick` doublait les pas du S&H, `mod_tick` doublait les clears) et
  `VL.scan_fx_present` (exécuté aussi au chargement du miroir, `VL_TEST`) basculait le Bypass des containers selon le modèle.
  Corrigé : `VL.tick` ne fait la modulation que hors miroir ; `scan_fx_present` n'écrit plus en miroir / test (build **`9dec-mirmod`**) ;
  module **`9dec-byp`** : un paramètre **Bypass** n'est plus pris comme « dernier touché » (et REAPER est remis sur le réglage de
  l'utilisateur) ; choisissable par son nom (`NowUndo_ModTarget`). Banc `tools/tmod_byp.lua`. À 17:55, le vrai Twister envoyait
  BR Dry/Wet (id 60) : sans doute page 9 (rangée 3 : In, Out, **BR Mix**). Non testé dans REAPER.

- **9 déc. (knob double, push tenu)** : case Custom (page 7) du **vrai Twister** : tourner = paramètre principal, **push tenu + tourner =
  2e paramètre** (garde sa valeur au relâchement, anneau / couleur du 2e pendant l'appui), push tapé sans tourner = fonction du push
  (au relâchement) ; pas de Gate sur un knob double. Choisi dans le MIDI Learn, rangées **« Knob N push tenu »** (onglet Twister,
  `NowUndo_MIDILearn/custom<n>s` = `s<idx>=id;…`, aussi dans les modèles ; « (aucun) » = knob normal). Twister **`3.22-dual`**
  (`CU.sec_cell`, `CU.dual_cell`, `CU.hold_press`, `CU.held`). Pas sur la fenêtre / le web. Bancs `tools/tdual.lua`, `tools/tlearn_dual.lua`. Non testé dans REAPER.

- **9 déc. (noms de pages, textes en trop)** : pages désignées par leur **nom** au lieu du numéro. Twister (**`3.26-onglets`**) : tête =
  nom seul (VOLUME / FEEDBACK, PITCH / SPEED, IN / OUT, SLICER, CLOUD, EFFETS, CUSTOM, AFFICHAGE, LOOPER, MODULATION, EDITION FX), version
  dans le titre de la fenêtre, « SOLO », ligne MIDI OUT seulement en cas de problème, « verrou », Custom = sous-pages + loopers visés,
  Modulation « aucune modulation ». Web (onglet Twister + barre) : noms sans numéros. Launchpad (**`9dec-noms`**, fenêtre + web + miroirs) :
  pads TW VOLUME… TW AFFICHAGE, MAIN / ROUTING IN / ROUTING LOOPERS / RUSHES <sous-page>, LAUNCH / GO, PAS PREC. / SUIV., DROP,
  « CIBLE MODULATION : aucune », Idle / Saturation. Les rushes (`go t9`…) et le MIDI Learn gardent les numéros. Bancs `tvl_routing.lua`,
  `ttwlcol.js` mis à jour. Non testé dans REAPER.

- **9 déc. (instruments sur le Twister + favoris)** : rush **`inst`** (entrée sélectionnée) / **`inst in3`** et **clic droit sur une
  entrée de 8Waves** → fenêtre de l'instrument (1er VSTi / CLAPi… de la piste, jamais le tap, `LPF.fx_find_instr`) + Twister en
  EDITION FX (même éditeur que FX SLOT / SEND : `VL.fx_editor("inst", …)`, file `inst_<k>`, 0 = sélection ; 2e fois = fermer).
  L'appui long du pad d'entrée reste le mute. **Favoris** de la page EDITION FX (tous effets) : étoile de la fenêtre = mode APPRENDRE
  (chaque paramètre bougé dans la fenêtre du plugin prend le knob suivant, 16 max ; push = retirer ; clic droit = tout effacer) ;
  banque ★ en premier ; mémorisés **par plugin** (`NowUndo_FXFav/<fx_ident>`), favoris en or. Twister **`3.24-fav`**, Launchpad
  **`9dec-inst`**. Bancs `tfxedit.lua`, `tfxedit_tw.lua` étendus. Pas fait : banques / APPRENDRE depuis le Twister matériel. Non testé dans REAPER.
  Puis (l'utilisateur ne trouvait pas comment retirer) : **clic droit sur un knob** de la fenêtre = favori oui / non, à tout moment. Twister **`3.25-fav2`**.
  Puis (« cauchemar », « si tu effaces tout il te dégage la page ») : **onglets écrits** en haut à droite de la fenêtre : `FAVORIS n` |
  `TOUS` ; FAVORIS = boutons `APPRENDRE` (+ `EFFACER` pendant APPRENDRE) et aide sur la ligne 2 ; TOUS = `< n/N >`. L'onglet FAVORIS
  existe **toujours** (banque 0, même vide) ; ouverture sur FAVORIS s'il y en a, sinon TOUS. Nom de page sur la ligne 2 (« EDITION FX · … »).
  Twister **`3.26-onglets`**. Rendu de la fenêtre non vérifié (pas d'affichage au banc). **Leçon : fonctions visibles et nommées, pas de symbole ni de geste caché.**

- **9 déc. (Dashboard : objets globaux)** : dans les réglages d'un objet, nouvelles familles (sans Cible) : **Tes rushes** (boutons
  Normal / Bascule / Gate ; rush continu `a..b` = knob / slider, valeur `NowUndo_Scn/cx_<id>`), **Global** (CLEAR TOUS, CLEAR TOUS 3 PARTS,
  SYNC / UNSYNC (3 PARTS), DROP, TEMPO x2 / 2, ALL NOTES OFF = action 40345, RANGÉE DU HAUT EN ENTRÉES, ÉDITER L'INSTRUMENT), **Batteur**
  (marche / arrêt, fill), **Modulation** (arrêter la visée, tout arrêter, fenêtre), **Pages** (4 Launchpad + 10 Twister, allumée = page
  affichée), et **Commande libre** = un texte écrit comme un rush (`t:<texte encodé>` dans la disposition). Pont : `DB.GC`, `DB.gbtn`,
  catalogue (6e champ `g`, 7e = modes), valeurs `;G,id:v,...` ; lignes de rush exécutées par Scenario via **`NowUndo_Scn/mtx`**
  (`texte\tts\tgst\tmode`, `H._mtx_poll`, erreur dans `mtx_err` + bandeau de Scenario). Web **v4.6**. Bancs `tdash_bridge.lua`
  (écrit `/tmp/dbcat.txt`), `tdash_mtx.lua`, `tdash_glob.js`. Non testé dans REAPER (Scenario doit tourner pour les commandes / rushes).

- **9 déc. (Dashboard : « je ne trouve pas mes rushes »)** : « Tes rushes » en **premier** dans la liste Fonction ; ligne grisée qui dit
  pourquoi elle est vide (pont trop ancien → `db_ver` passe à **3** ; aucun rush ; knob = seulement les rushes continus) ; si `NowUndo_Macros/set`
  est vide, le pont lit `Data/NowUndo_Macros/_autosave.txt`. Web **v4.7**. Cause réelle non confirmée. Non testé dans REAPER.

- **9 déc. (éditeur de rush : « pitch -12..12 : valeur attendue »)** : la vérification en direct de l'éditeur du Scenario compilait le
  texte brut ; un rush continu (plage `a..b`) est maintenant vérifié à la position 0 (comme `mac_check`), message « OK : rush continu ».
  L'enregistrement marchait déjà. Non testé dans REAPER.

- **9 déc. (rush aux en dB)** : `aux1 -80..0` refusé (nombre négatif sans `db` = niveau linéaire) ; message clair : écrire
  `aux1 -80..0db` (l'unité de la 2e borne vaut pour les deux). Non testé dans REAPER.

- **9 déc. (Dashboard : commande libre sur knob + liste rafraîchie)** : **knob / slider « Commande libre »** = texte avec plage `a..b`
  (`pitch -12..12`, `aux1 -40..0db`) ; web `V,s,t:<texte>,x` → pont `DB.mtx(texte, x, "x")` (valeur gardée dans `DB.TXV`, republiée en `G`)
  → Scenario `H._mtx_poll` mode `x` (dernière valeur seulement, rush fantôme `m.cont`, mises à jour = seules les actions à plage).
  Liste Fonction des réglages **reconstruite** quand le catalogue change (rush créé pendant que les réglages sont ouverts). Web **v4.8**.
  Rafraîchissement d'un rush créé : Scenario `mac_save` → pont (≤ 2 s) → page (0,6 s). Bancs `tdash_mtx.lua`, `tdash_bridge.lua`, `tdash_glob.js`. Non testé dans REAPER.

- **9 déc. (rush continu avec unité : `aux1 -80db..0DB` introuvable)** : le pont web, le Twister et le MIDI Learn ne reconnaissaient
  une plage que si le chiffre touchait les `..` ; motif aligné sur le Scenario (`%d%a*%%?%s*%.%.%s*%-?%.?%d`). Twister **`3.27-rcont`**,
  MIDI Learn `9dec-rcont`. Banc `tdash_bridge.lua` (rush 9). Non testé dans REAPER.

- **9 déc. (knob de rush continu en %)** : le knob affiche la **vraie valeur de la 1re plage** (`-20 dB`, `+12`, `0.75`) : pont `DB.rfmt`
  → format `R:a_b_unité` dans le catalogue ; web `dbRfmt` (et `dbTxtFmt` pour la commande libre). La valeur envoyée reste 0..1. Web **v4.9**. Non testé dans REAPER.

- **9 déc. (échelle des envois : courbe de fader + dB)** : une seule courbe partout = **position = racine cubique du niveau**
  (mi-course d'une plage 0 dB..silence = -18 dB) : rushes continus en dB (`H._ctext` : `aux1 -80db..0db` à mi-course = -17 dB), knob du
  Dashboard (`dbRfmt`, affiche « -17 dB »), envois de **8Waves** (pastilles en **dB** au lieu de %, barre et glisser sur la même courbe :
  `VIS.fpos` / `VIS.famp` / `VIS.dbtxt`). Web **v4.10**. Bancs `tdash_mtx.lua`, `tdash_glob.js`, `t8waves_aux.lua`. Non testé dans REAPER.

- **9 déc. (rush `overdub`)** : REC>DUB pour **une seule prise** d'un looper : vide → REC (sa fermeture enchaîne l'overdub) ; pendant le
  1er REC → ferme la boucle et passe en overdub ; boucle qui joue → overdub ; en overdub → sortie. Scenario `H.overdub` (file `recdub_l<i>`,
  `op.qfmt`), Launchpad `VL.rec_dub_once` + `VL._rd.once` dans `VL.rec_dub_tick` (oublié si la prise est annulée / clear). Build **`9dec-odub`**.
  Bancs `tools/toverdub.lua`, `t9dec.lua`. Non testé dans REAPER.

- **9 déc. (pad AUTO + REPLACE gate)** : pad **AUTO** (page 1, D4, `VL.auto_pad`) : allumer = looper vide → Auto + REC qui **attend le
  signal** (état 7) ; boucle → Auto + **Auto-Replace tout de suite** ; éteindre = Auto-Replace coupé, REC encore en attente annulé (clear),
  Auto coupé (un REC déjà parti continue). Commandes enchaînées par `VL.queue_op`. MIDI Learn / Twister / rushes `auto` : inchangés.
  Pad **REPLACE** : mode **BASCULE / GATE** comme les sends (PAGE 1 maintenue + REPLACE = change le mode, `VirtualLaunchpad_FX_Mirror/repmode`),
  gate = Replace (Auto-Replace si Auto) tant qu'on appuie (`VL.rep_gate`), libellé « REPLACE GATE / BASCULE ». Build **`9dec-auto`**.
  Banc `tools/tauto.lua`. Non testé dans REAPER.

- **9 déc. (commande libre « aux 2 -80db..0db » sans effet)** : le Scenario ne connaissait que `aux2` (collé) → `H._norm` accepte
  `aux 2`. Et l'erreur restait invisible dans le Dashboard : Scenario `mtx_err` (+ heure) → pont `db_err` → **bandeau rouge** 10 s en haut
  du Dashboard (« Commande refusée « … » : … », ancienne erreur ignorée au chargement). Web **v4.11**. Non testé dans REAPER.

- **9 déc. (Dashboard : valeur du knob par looper)** : un knob « commande libre » ou rush continu gardait une seule valeur pour tous
  les loopers. Le pont garde maintenant **une valeur par looper sélectionné** (`DB.TXV[id][sel]`, `DB.RXV[rid][sel]`) et republie celle
  du looper sélectionné ; texte qui vise lui-même (`l3`, `g2`, `in1`, `all` en tête, `DB.tgt`) = une seule valeur. Looper jamais réglé =
  knob à sa position de départ. Mémoire perdue si le pont est relancé. Banc `tdash_bridge.lua`. Non testé dans REAPER.

- **9 déc. (MIDI Learn depuis le Dashboard)** : bouton **MIDI** (icône DIN) dans la barre du Dashboard → objets en **bleu** ; toucher un
  objet = il pulse et attend ; bouger un contrôle MIDI = assignation créée dans le MIDI Learn, **11e onglet « Dashboard »** (une ligne par
  objet : cible + fonction + mode, id `db:<cible~fonction~mode|k>`), écrite sur l'objet ; retoucher = annuler. Web `L,cible,fonction,k|b,mode,nom`
  → pont `NowUndo_MIDILearn/db_learn` → MIDI Learn (`DL.*`, liste `dash_targets`, aussi dans le modèle) ; état `db_maps` → pont `db_mmap`
  (`1|attente|clé=MIDI|…`). Jeu : MIDI Learn → `nowundo_tw/db_midi` (`N,cible,fonction,0..1` / `B,…,1|0,mode`) → pont `DB.poll_midi`
  → **le pont web doit tourner**. Clear dans le MIDI Learn = la ligne disparaît. Web **v4.12**, MIDI Learn `9dec-dblearn`.
  Bancs `tdblearn.lua`, `tdash_bridge.lua`, `tdash_learn.js`. Non testé dans REAPER.

- **9 déc. (« ? » sur un knob du Dashboard)** : « ? » = fonction de l'objet absente du catalogue (rush supprimé ou recréé = nouveau
  numéro). Le knob dit maintenant « rush introuvable : rechoisis-le (Réglages) » (ou « fonction inconnue ») et passe en grisé. Web **v4.13**. Non testé dans REAPER.

- **9 déc. (« ? » expliqué + aide du learn)** : le « ? » venait d'une page web antérieure à la v4.8 (pas de knob commande libre) ;
  en v4.12 le knob affiche bien -80 dB. Bandeau du mode MIDI plus précis : rien reçu = pont web ancien / arrêté ; `0|` = MIDI Learn
  arrêté ; demande sans réponse en 8 s = MIDI Learn trop ancien. Web **v4.14**. Non testé dans REAPER.

- **9 déc. (retour MIDI des objets du Dashboard)** : case **Return** cochée sur une ligne de l'onglet Dashboard du MIDI Learn = vrai
  retour vers le contrôleur (sortie MIDI du MIDI Learn) : bouton = note / CC à 127 allumé, 0 éteint (REC, PLAY, Reverse, pages…, état
  réel `DB.blit` / `DB.bon` / `DB.glit`) ; knob = valeur 0..127 (réglage du looper visé, commande libre / rush continu du looper
  sélectionné). Pont `DB.fb_tick` → `NowUndo_MIDILearn/db_fb` (`clé=0..127|…`, seulement les objets appris) → MIDI Learn `DL.poll`
  (envoi quand ça change ; pas d'écho de la valeur qu'on vient de tourner). Pas d'état connu (commande libre / rush en bouton) = rien.
  Learns classiques : Return reste l'écho de l'appui (proposé, pas fait). MIDI Learn **`9dec-retour`**, web **v4.15**. Bancs
  `tdblearn.lua`, `tdash_bridge.lua`. Non testé dans REAPER.

- **9 déc. (knob d'envoi aux qui ne suivait pas « all aux cut »)** : un knob « commande libre » ou rush continu de forme
  `[l3|in2] aux N a..b[db]` affiche maintenant le **vrai niveau** publié par le Launchpad (gmem `6100+` loopers / `6164+` entrées ;
  fermé = en bas), même jamais tourné ; aussi pour le retour MIDI. Pont `DB.realx`, liste des knobs `t:` de la disposition `DB.txk`.
  Autres formes (pitch, `g2`, `all`…) : valeur gardée comme avant. Banc `tdash_bridge.lua`. Non testé dans REAPER.

- **9 déc. (« ça remarche pas plus », knobs d'envoi aux)** : `DB.realx` ne lisait pas `aux 2 …` (avec espace) → corrigé. Cause réelle
  chez l'utilisateur non confirmée : diagnostic **`Dripsody_dash_diag.txt`** (dossier de REAPER, pont `9dec-auxdiag`) = chaque knob
  commande libre / rush continu, la forme lue, la case gmem et sa valeur, nb d'aux publié (6099). Banc `tdash_bridge.lua`. Non testé dans REAPER.

- **9 déc. (8Waves : quantisation, dub D, pitch / vitesse)** : sous le M / S / F, même hauteur : **« Q 1/8 »** = quantisation In / Out
  (gmem +25, rien si Free, vert des poignées, `VIS.QFRAC`) ; **dub D** (+159) = fond de la forme d'onde **hachuré en diagonale**, très
  léger ; **pitch / vitesse** = jauges roses (`VIS.pgauge`) au lieu de « SP x / PS » écrits en petit : pitch = barre verticale bord gauche
  (pleine = ±24, traits à ±12), vitesse = barre horizontale bord bas (bout = x4 / x0.25, traits à x2 / x0.5) ; l'étiquette se décale si
  la jauge de pitch est là. Rendu NON vérifié (pas d'affichage au banc). `t8waves_inputs` : échec déjà là avant (attente d'avant la courbe de fader).

- **9 déc. (« je ne vois pas frac »)** : le « Q 1/8 » était caché quand la ligne du looper est basse (pas la place sous le M / S / F) ;
  il s'écrit maintenant **à gauche du M / S / F** dans ce cas. Banc `tools/t8waves_quant.lua` (l'ancienne version échoue à 360 px). Non testé dans REAPER.

- **9 déc. (jauges pitch / vitesse illisibles + couleur perdue en bougeant In / Out)** : jauges retirées (le voile gris hors In / Out
  passait dessus). Remplacées par des **pastilles écrites à la taille du M / S / F**, en haut à droite : `x1.50` et `+7 st` en rose,
  `Q 1/8` en vert ; dessous si la ligne est haute, sinon à gauche du M / S / F ; dessinées après le voile. Banc `t8waves_quant.lua`. Non testé dans REAPER.

- **9 déc. (« je vois toujours pas frac »)** : le « Q 1/8 » de 8Waves ne lisait que gmem +25 (publié par le looper). 2e source :
  le réglage **« Loop Quantize »** lu directement dans le looper de REAPER (`VIS.qscan` toutes les 3 s, `VIS.qval`, par « Looper ID »).
  Diagnostic **`Dripsody_8waves_diag.txt`** (dossier de REAPER, `9dec-q2`) : par looper, valeur gmem / valeur du réglage (-1 = looper
  introuvable). Banc `t8waves_quant.lua` étendu. Non testé dans REAPER.

- **9 déc. (pitch remis à gauche)** : l'utilisateur n'avait pas demandé de déplacer vitesse / pitch à droite → pastilles roses
  `x1.50` / `+7 st` **à gauche, juste après l'étiquette du looper** (là où étaient « SP / PS »), taille du M / S / F ; seul « Q » reste
  à droite. Banc `t8waves_quant.lua`. Non testé dans REAPER.

- **9 déc. (dub D : métal brossé)** : hachures refusées → fond **métal brossé gris** (`VIS.metal` : une ligne par pixel, 2 reflets,
  grain fixe tiré du numéro de ligne `VIS.hash`, traits de brossage clairs). Aperçu PIL envoyé. Non testé dans REAPER.

- **9 déc. (pitch / vitesse en Link)** : pastilles `x1.50` / `+7 st` de 8Waves en **magenta qui ondule** quand le looper est en
  Link P/S (gmem +9), même couleur et même rythme que le Twister ; rose fixe sinon. Non testé dans REAPER.

## Outils de test (`tools/`)

- Vérifs rapides : `eelcomment.py`, `eelorder.py` (JSFX), `lualoc.py`, `luabal.py`, **`luastr.py`** (Lua : chaîne coupée par un vrai retour à la ligne).
- **Piège Bash ici** : dans un heredoc, `\n` d'un script Python peut devenir un vrai retour à la ligne → toujours passer `luastr.py` après une modif Lua (bug du 6 déc., `ck2`).
- JSFX au banc : `eel2py.py` + `bench.py` traduisent le JSFX en Python ; scripts `t*.py` (copier le JSFX en `v327.jsfx` dans `tools/`,
  puis `cd tools && python3 tXXX.py . v327.jsfx …`). `tprof.py` / `tpeak.py` = coût par échantillon / par bloc.
- Lua : `pip install lupa` → `python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='<script>'; l.execute(open('tools/tXXX.lua').read())"`
  (faux `reaper` ; Launchpad avec `VL_TEST = true`, 8Waves avec `W8_TEST`).
- Web : Playwright (`node tools/*.js`, `reaper_main.js` simule le `main.js` de REAPER).
