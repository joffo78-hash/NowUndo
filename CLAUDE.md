# Dripsody (ex-NowUndo) — mémoire de projet pour Claude

> **Résumé à jour au 5 déc. 2026.** L'historique complet (toutes les sessions du 16 nov. au 4 déc.,
> décisions, causes de bugs, détails de chaque fonction) est dans **`docs/HISTORIQUE.md`** : le lire **seulement** pour la partie
> touchée (chercher le mot-clé : `grep -n "Slicer" docs/HISTORIQUE.md`), pas en entier (185 Ko).
> À chaque fin de tâche : ajouter **quelques lignes** dans « Journal récent » ci-dessous ; quand il dépasse ~40 lignes, déplacer les
> plus anciennes dans `docs/HISTORIQUE.md`.

Looper 8 instances synchronisées pour **REAPER** : un JSFX (moteur audio) + scripts Lua (Launchpad, Twister, MIDI Learn, 8Waves,
Scenario / Rushes, SL25, ponts web) + une télécommande web (`NowUndo.html`).
**Utilisateur** : francophone (tutoiement), musicien, teste tout lui-même dans REAPER (Windows, buffer 128 ; portable Realtek + ASIO4ALL
= « pires conditions » ; vieille machine i7-3770K pour le CPU).

## Branches

- **`ccr-f1fd7d65-mh4fv4`** = branche de travail courante (5 déc., créée depuis `dripsody-dev`, même contenu au départ).
  Le dépôt se clone à part (le dossier REAPER de l'utilisateur n'est pas un dépôt git).
- **`dripsody-dev`** = branche de travail depuis le 2 déc. (créée depuis `nowundo-sends`, qui contient TOUT : `main`, `nowundo-v3.26`,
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
`129910+n` cible clavier, `129930`, `129940+n` canal · `130000` anneau du tap · `150000 + L*3000` piano roll · `180000` édition MIDI.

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
  Launchpad ≈ 143 (`VL.*`, `LPF.*`), Twister ≈ 172 ; une `local function` n'est visible qu'après sa déclaration.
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
- **Livraison** : commit + push sur `ccr-f1fd7d65-mh4fv4`, PUIS copier soi-même les fichiers modifiés dans son REAPER portable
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
- Cette machine : Python 3.15 seulement (**pas de Lua** — `lupa` ne s'installe pas — **ni de node**) : Lua vérifié par `luabal.py` /
  `lualoc.py` et relecture, web testé dans le navigateur intégré (`python -m http.server` + faux `wwr_onreply`).

## État au 5 déc. 2026 (fait, NON testé dans REAPER sauf mention)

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
- Idées en suspens (détail dans l'historique) : « tout est rush », « Quantize global », warp étape 2, miroir 8Waves sur le web,
  Net Session (Ableton Link via reablink), step séquenceur du Slicer, objets animés du Dashboard, onglet web Modulation,
  bouton Launchpad pour la page 10, autres gains CPU (tanh, passe-bas, `exp()`).

## Journal récent (ajouter ici, quelques lignes par tâche)

- **6 déc. (batteur étape 2 : écoute des loopers)** : looper V3.27 : **table rythmique** `gmem 200000 + i*300` = ce que la boucle fait ENTENDRE (après Mix / Mute / Out Vol, sans l'entrée), niveau efficace par double-croche du cycle du maître de sa part (nb de pas = temps de l'Auto-Tempo ×4, ≤ 128), 2 bandes (graves < 150 Hz, aigus > 2,5 kHz par 2 passe-haut), notes MIDI rejouées ajoutées (< 48 = graves), case commencée 25 ms avant sa limite, lissée 30/70 sur les cycles ; `+3` = joue (pas muet). `NU_Drummer` : cases **L1..L8** cliquables dans sa fenêtre (slider caché 32 `lmask`), slider 33 **Réaction** (0..100), slider 34 **Grosse caisse** Unisson (kick ajouté sur les attaques graves) / Complément (kick retiré sur elles, sauf le 1) ; **Bavard auto** (aigus de la mesure vs moyenne du cycle, ±0,4) ; **fill** quand les boucles se taisent sur la mesure (< 25 % de leur moyenne) et petit fill en fin de cycle du maître ; affichage graves / aigus du cycle. Seulement sur la boucle maître, loopers sur la même grille. Bancs `tools/trythm.py` (looper) et `tdrum.py` section 12 OK. Non testé dans REAPER.
- **6 déc. (batteur : changement de style = plusieurs secondes figées)** : `lib_load` lisait tout le fichier (jusqu'à 44 000 nombres, `file_var`) d'un coup dans le fil audio, et **P: est un pCloud Drive** (lecture lente). `NU_Drummer.jsfx` : en-tête lu tout de suite, le reste par `lib_step` (0,4 ms au plus par bloc, `time_precise`) dans la **2e banque** mémoire (A = 8000 / 12000 / 20000 / 30000, B = 400000 / 404000 / 412000 / 422000 ; `LS` / `LBT` / `LFT` / `LEV` = bases de la banque qui joue) ; le style en cours continue, bascule d'un coup à la fin (la mesure en cours repart sur le nouveau style), progression « Chargement du style : n % » dans le bandeau. Banc `tdrum.py` section 11 (fichiers simulés, `memn` 800000) OK. Non testé dans REAPER.
- **6 déc. (RÉSOLU : pics RT de 1,4 s = samples de la batterie lus sur le cloud)** : test de l'utilisateur : avec de petits samples, plus de pic. Cause : depuis `dr1` la piste du batteur est en temps réel (plus de FX anticipatif) → l'instrument lit ses samples (OneDrive) DANS le fil audio. Règle : instrument du batteur avec samples **en local / en RAM**. Si un jour il faut garder l'anticipatif : faire compenser l'avance par le batteur (le looper publierait sa position REAPER). Chrono coupé par défaut (build `6dec-pf2`, `NowUndo_Clock/prof = "1"` pour le rallumer).
- **6 déc. (Ryzen : curseurs 8Waves figés + gros clic en sortie de REC)** : `Dripsody_clock_diag.txt` du Ryzen : 45 trous de 1 à 3 s (~toutes les 4 s) dans la cadence 0,5 s du Launchpad ; Performance Meter : **RT longest-block 1373 ms** (fil AUDIO bloqué 1,4 s → clic + gel). Cause pas encore trouvée. Launchpad build `6dec-pf1` : **chrono** (`VL.pf_wrap` sur VL / LPF / module MOD, lignes « LENT » > 40 ms et « TROU » > 0,3 s avec le temps passé dans le Launchpad ; désactivable `NowUndo_Clock/prof = "0"`) ; ligne d'écart du verrou seulement si elle change (> 2 ms) ou toutes les 10 s. Pistes : un JSFX qui fait un gros calcul dans un bloc, ou un appel de script qui bloque l'audio. Non testé dans REAPER.
- **6 déc. (batteur calé, confirmé par l'utilisateur)** : la croche de retard était bien le **FX anticipatif** de REAPER sur la piste du batteur (son wav : batterie au bon tempo, période = longueur de la boucle, décalage constant). `NU_Drummer.jsfx` : voyant rouge « DÉCALÉ » si la phase du maître arrive par à-coups (> 16 blocs irréguliers sur 64, `ant_warn`) + marche à suivre. Règle : **toute piste qui lit la phase des loopers (gmem) doit être en temps réel** (armée ou « Prevent anticipative FX »). Banc OK.
- **6 déc. (batteur : Clear + croche de retard)** : (1) `NU_Drummer.jsfx` : **Clear du looper maître** (compteur `gmem 112000+i*60+12`) → la batterie s'arrête (`clr_hold`, même REAPER en lecture) ; repart quand une boucle maître rejoue (état 2..6) ou au prochain Play de REAPER ; un simple Stop : elle continue. Banc `tdrum.py` OK. (2) `Dripsody_clock_diag.txt` : REAPER et la boucle calés à 6 ms → la croche de retard vient du batteur : **FX anticipatif** de REAPER (~200 ms d'avance sur une piste non armée, le batteur lit la phase des loopers en temps réel). Launchpad build `6dec-dr1` : `VL.drum_tick` (toutes les 3 s) met `I_PERFFLAGS` bit 2 sur la piste du « Dripsody Drummer » et ses destinations de sends, une fois par piste et par lancement. Non testé dans REAPER.
- **6 déc. (batteur décalé d'une croche, pas au même tempo, s'arrête avec le maître)** : `NU_Drummer.jsfx` : (1) en Auto, **la boucle maître passe toujours avant REAPER** (REAPER seulement sans maître) ; (2) temps par boucle = ceux de l'Auto-Tempo (`gmem 918`, ×2 / ÷2 si REAPER doublé / divisé) au lieu de l'arrondi au tempo de REAPER (un tempo faux donnait 7 temps au lieu de 8) ; (3) le maître disparaît (verrou rendu, looper seul arrêté) et REAPER arrêté → **continue seul** sur l'horloge suivie jusqu'à Marche coupée ; (4) **tempo joué affiché en gros** + tempo de REAPER à côté. Launchpad build `6dec-ck2` : `VL.lock_tick` cale REAPER sur la **mesure** (avant : dans le temps seulement, une croche = demi-temps ambigu) ; `Dripsody_clock_diag.txt` (racine REAPER) : chaque mesure d'écart + « ATTENTION tempo » si boucle ≠ temps × tempo de REAPER. Banc `tools/tdrum.py` OK. Non testé dans REAPER. Correctif `ck2` : « unfinished string » ligne 5862 (deux sauts de ligne `\n` devenus de vrais retours à la ligne dans `cdiag`) → nouvel outil `tools/luastr.py`.
- **6 déc. (REAPER suit la boucle)** : règle de l'utilisateur : **la boucle maître commande, REAPER suit** (tempo = Auto-Tempo, position = Play calé). Ajout Launchpad `VL.lock_tick` (build `6dec-lk1`) : REAPER en lecture (pas en enregistrement), AUTO-SYNC ON (gmem 95), toutes les 0,5 s : écart entre la position de REAPER dans son temps (`TimeMap2_timeToBeats`, `GetPlayPosition2`) et la phase de la boucle modulo un temps ; > 15 ms → petit saut (`SetEditCurPos2` seekplay). AUTO-SYNC OFF : rien (tempo pas celui de la boucle). Non testé (pas de Lua ici, ni REAPER).
- **6 déc. (batteur : maître arrêté + décalé de REAPER)** : (1) le batteur s'arrêtait avec le looper maître (« aucun sens ») → il **continue seul** (même tempo / phase : pas de recalage si le maître est en Stop / attente ou si sa phase n'avance plus, `m_free`), se recale quand le maître repart ; arrêt = slider Marche. (2) « REAPER et le drummer totalement décalés » : en **Auto, REAPER en lecture passe avant la boucle maître** (batterie calée sur la grille de REAPER ; le Play calé du Launchpad cale REAPER sur la boucle) ; REAPER arrêté → boucle maître. Changement d'horloge en cours de jeu : file vidée (`q_alloff`) + phrases recalées. Banc `tools/tdrum.py` OK. Non testé dans REAPER.
- **6 déc. (REAPER démarre « n'importe où »)** : cause = `VL.align_reaper` appelé à CHAQUE Play (Launchpad `VL.render`) : curseur recalé sur la phase de la boucle, au milieu d'une mesure. Remplacé par le **Play calé** (`VL.pq_arm` / `VL.pq_tick`, build `6dec-pq1`) : Play avec une boucle maître → Stop, curseur au **début de sa mesure** (0 si à 0), Play au prochain temps 1 de la boucle (phase de la boucle modulo la mesure de REAPER repasse par 0 ; attente < 1 mesure, secours 2 mesures + 1 s) ; déjà sur un temps 1 (< 30 ms) : pas d'arrêt. Aussi pour le Play de l'Auto-Tempo (REAPER arrêté). Garde `VL._own_play` (0,5 s) contre le re-déclenchement par nos propres Play ; l'attente ne s'annule pas dans les 0,25 s après l'arrêt. `align_reaper` ne sert plus qu'à `xtpo` / `/tpo`. Désactivable : ExtState `NowUndo_Clock/align = "0"`. Pendant l'attente, REAPER est arrêté : un Stop n'annule pas le départ. Non testé (pas de Lua ici, ni REAPER).
- **6 déc. (style appris : seulement les fills)** : retour utilisateur. Cause probable : `file_var` de REAPER lit UN nombre par ligne en mode texte, mes fichiers en avaient plusieurs → comptes faux → fichier rejeté → personnalité 8 sans groove (seuls les fills générés). `drum_learn.py` écrit maintenant **un nombre par ligne** (styles regénérés). JSFX : `lib_err` (1 pas ouvert, 2 mal lu + 5 premiers nombres `lib_v0..4`) affiché dans le bandeau ; style illisible → **Funk intégré** (`psel` = choix affiché, `pp` = 2). Banc section 10 OK. Non testé dans REAPER.
- **6 déc. (batteur : styles appris)** : `tools/drum_learn.py` lit le **Groove MIDI Dataset** (Magenta, CC BY 4.0, version MIDI seule, dézippée par l'utilisateur dans `P:
owundosoft\pas touche\groove-v1.0.0-midionly`, `info.csv` = style / beat ou fill / tempo) → 18 fichiers de style `NowUndo/Drummer/<Style>.txt` (texte, que des nombres : segments de 4 mesures triés par densité, mesures, fills, événements position/voix/vélocité ; notes Roland TD-11 → voix ; caisse claire < 40 = fantôme ; styles sans fills : fills d'un style proche) + `NowUndo/Drummer_CREDITS.txt`. `NU_Drummer.jsfx` : personnalité 8 « Style appris (fichier) » + **slider 19 = fichier** de `Data/NowUndo_Drummer` (lu par `file_var` dans `lib_load`, mémoire `LS 8000 / LBT 12000 / LFT 20000 / LEV 30000`), voix 11 rim (note 37, slider 31). Jeu : segment choisi par Bavard (rang de densité ±8 %), tempo le plus proche, graine / variation ; mesure = rang dans la phrase ; fill appris = fin de la mesure de fill posée sur notre fin de mesure ; Humain 0 = grille (double ou triolet), 50 = joué tel quel, 100 = écarts ×2 ; Fort = vélocités ×0,65..1,35 ; Swing sans effet en style appris ; avance de planification 80 ms. Banc `tools/tdrum.py` section 10 OK (bibliothèque posée en mémoire : `file_var` n'existe pas au banc). **Non testé dans REAPER** (surtout : le slider fichier `/NowUndo_Drummer` et la lecture `file_var`).
- **6 déc. (batteur : tempo + REAPER à 0)** : (1) `NU_Drummer` ne suivait pas `xtpo` / `/tpo` : les temps par boucle venaient de l'Auto-Tempo (`gmem 918`) avant le tempo → maintenant `round(longueur × tempo REAPER)` (ou le slider). (2) Launchpad `VL.autotempo_tick` (build `6dec-rp0`) : une boucle devient maître de MAIN, REAPER arrêté, AUTO-SYNC ON → PLAY tout de suite, curseur = phase de la boucle (0 de REAPER = début de la boucle) ; avant : PLAY après le tempo deviné, calé dans la mesure (`align_reaper`, REAPER partait au milieu). (3) Batteur : au passage de REAPER en lecture, les phrases repartent de la mesure de REAPER (`vb_force`), même en suivant la boucle maître. Banc `tools/tdrum.py` OK. Non testé dans REAPER (le Lua : pas de Lua sur cette machine).
- **5 déc. (batteur : fills jamais entendus)** : retour utilisateur « ça marche mais jamais de fills ». Causes : (1) réglages par défaut trop rares (Fills 30 + phrase 8 = ~4 fills d'1 temps en 64 mesures) ; (2) bug : le n° de mesure venait de la position de lecture, une boucle de REAPER le ramenait à 0 → jamais de fin de phrase. `NU_Drummer.jsfx` : mesures comptées par le batteur (`vbar`, gardé lors d'un saut en cours de jeu : `plan_bar = -500`), fin de phrase = probabilité 0,3 + Fills, longueur 1..4 temps, fill d'1-2 temps toutes les 4 mesures (Fills × 0,8), relances d'½ temps ; **slider 18 « Fill »** = fill à la fin de la mesure en cours (ou de la suivante s'il reste < 1 temps). Banc `tools/tdrum.py` OK (défaut : 9 mesures de fill sur 64). Non testé dans REAPER.
- **5 déc. (batteur, étape 1)** : nouveau `NowUndo/NU_Drummer.jsfx` (copie locale `Effects/NowUndo/NU_Drummer.jsfx`) : batterie MIDI GM (canal 10) calée sur la boucle maître (`gmem part*10 +2/+3/+4`, suivi lissé comme `mclk`, se tait si le looper maître est en Stop / attente) ou, sans maître, sur la lecture de REAPER. 7 personnalités (Rock, Pop, Funk, Hip-hop, Électro, Jazz, Shuffle) = grilles 16 pas « cœur » + « bavard » (chiffres 0..9), Discret↔Bavard, Fills (fin de phrase 4/8/16 mesures + petits fills), Doux↔Fort, Swing (50 = style), Humain, Variation, Cymbale (Auto/Charley/Ride), Décalage ms, bouton Nouveau groove (graine dans un slider caché), notes GM modifiables (sliders cachés 20..30). Tirages par hachage = groove stable. Banc `tools/tdrum.py` OK (calage ±1 sample, Stop du maître, saut de REAPER). **Non testé dans REAPER.** Étape 2 (écoute des loopers par sends) et 3 (Launchpad / Twister / rushes) à faire.
- **5 déc. (session continuée, branche `ccr-f1fd7d65-mh4fv4`)** : essai CPU de l'utilisateur `NowUndo_V3.28_CPU_Experiment_01.jsfx` évalué au banc : caches de dégradation Dub calculés 1 fois par `@block` (au lieu de 2 `exp()` par cellule, jusqu'à 24/échantillon), sortie identique à V3.27 (écart 0,0), gain faible (Dub avec dégradation > 0 et feedback ≠ 1 seulement), cache périmé ≤ 1 bloc. Avis : à adopter, **pas encore intégré** à V3.27 (l'essai est basé sur V3.27 sans mon recalage Pitch/Scaler : fusionner à la main). Non testé dans REAPER (comparer le bandeau CPU : Dub, dégradation ~60 %, feedback ~70 %).
- **5 déc. (en attente de l'utilisateur)** : (1) vitesse S&H en Hz « toujours pas ça » : lire `Dripsody_mod_diag.txt` (`P:\nowundosoft\pas touche\`) + description de ce qu'il entend ; (2) son de l'IN1 qui arrive dans l'entrée 2 / looper 2 : capture de la fenêtre Routing (suspects : MIDI partagé entre pistes, sends aux 20/21 → looper 2) ; (3) mside sur un VST dans un container non vérifié ; (4) page RC-505 (4a) disparue ; (5) capture du bandeau SURVEILLANCE avec un VST. Non vérifiés dans REAPER : In/Out modulables, `go tmod` toggle, bandeau cible, `mwin` (41143), panneau `mp`, recalage Scaler, règles de mute MIDI/AUDIO (`4dec-in1..3`). Idées : onglet web Modulation, bouton Launchpad page 10, autres gains CPU (tanh, filtre passe-bas, autres `exp()`).
- **5 déc. (S&H vitesse + moff)** : `M.sh_tick` : un pas est dû quand le temps écoulé depuis le dernier pas ≥ la période ACTUELLE (avant : prochain = maintenant + période, lu seulement à la fin du pas → dérive ~−12 % à 8 Hz avec un cycle Launchpad de ~35 ms, et un changement de vitesse n'agissait qu'après la fin du pas en cours, jusqu'à 20 s à 0,05 Hz) ; plancher 0,05 → 0,01 Hz (= plage du knob). `M.stop_last` (moff / relâchement GATE) : dernier réglage touché s'il a une modulation Dripsody, **sinon la modulation sélectionnée** (`nowundo_vl/mod_sel` : Twister « Choix » / dernière posée par un rush). Banc `tools/tmod_sh.lua`. Non vérifié dans REAPER (cadence réelle : relire `Dripsody_mod_diag.txt`, ligne « intervalle moyen »).
- **5 déc. (pads mlfo / mside + In/Out)** : les pads TOGGLE d'un rush `mlfo` / `mside` sont des **miroirs** : allumés quand le réglage VISÉ (touché / bougé) a une modulation Dripsody (`M.target_state` → ExtState `nowundo_vl/mod_state` = lfo / sh / side / vide, publié par `VL.mod_tick` ; `mac_active` + `H._mirror` du Scenario) ; pad allumé + appui = `mod_off` (arrête la modulation de ce réglage), éteint + appui = pose. **In/Out modulables** : le JSFX n'a **pas de slider 61** ; si REAPER numérote sans trou, `M.ID2P` (90 / 91, et tout slider ≥ 62) était décalé d'un cran → `note_moved` mesure maintenant le décalage par le nom du paramètre « In (% de la boucle) » (`jsfx_shift`). Bancs `tools/tmod_pad.lua`, `tools/tmod_io.lua`. Non vérifié dans REAPER. Si In/Out ne bougent toujours pas : le JSFX réécrit `slider76/77` à chaque bloc (suivi de l'état réel, l.3481) : piste suivante.
- **5 déc. (plus de paramètres modulables)** : `M.ID2P` : id 59 (fraction Beat Repeat). JSFX V3.27 : **slider 78 « Beat Repeat (On / Off) »** (modulable : applique `do_beat_repeat`, suit l'état réel comme In/Out) ; les interrupteurs changés par COMMANDE publient leur id (`pub_moved`) : 92 rev, 93 ping-pong, 94 slicer/mode, 95 cloud, 96 link, 97 warp, 98 BR on/off (→ ID2P) : on peut les viser avec `mlfo` après un appui sur le pad. Banc `tools/tbrmod.py`. **À rouvrir : le projet** (nouveau slider). Non vérifié dans REAPER.
- **5 déc. (S&H / LFO jusqu'à 20 Hz)** : `M.HZ_MAX = 20` (avant 8) pour le rush `mlfo` (`M.parse_speed`) et le knob Vitesse de la page Twister 10 (le panneau `mp` allait déjà à 20). Mesure REAPER du diag : à 4 Hz la cadence est juste (0,252 s voulu / 0,251 mesuré). Limite : le S&H avance au rythme du Launchpad (~33 ms) → à 20 Hz, moyenne juste mais pas irréguliers (28..75 ms, simulation). Module `5dec-29`. Dossier local : JSFX looper = `Effects/NowUndo/aNowUndo_V3.6`, Twister = `twisterinoutreset (1).lua` (copies uniques). Non vérifié dans REAPER.
- **5 déc. (S&H rapide = JSFX)** : au-dessus de 4 Hz (période < `M.SH_FAST` 0,25 s ; retour Lua au-dessus de `M.SH_SLOW` 0,30 s), le S&H est joué par `NowUndo/NU_SH.jsfx` posé en fin de chaîne de la piste du réglage (au rythme de l'audio) ; le réglage lui est LIÉ (`param.P.plink.*`, `mod.baseline` = min, échelle 1, offset 0). `M.sh_tick` bascule tout seul et recopie base / profondeur / vitesse / direction / pause dans les sliders 2..8 (`sh_fast_push`, seulement si changé) ; JSFX retiré par `M.stop` / `to_lfo` / `lfo_last` / `prune` (`M.sh_fast_off`), champ `hx` du registre = GUID du JSFX. Réglage dans un container : reste en Lua. Launchpad : `LPF.is_sh_helper` (jamais un slot FX), build `5dec-sh1`. Module `5dec-30`. Diag : lignes « JSFX NU_SH » / « retour au Lua » dans `Dripsody_mod_diag.txt`. **Non vérifié dans REAPER** (pas de Lua au banc sur cette machine) : le lien suit bien slider1 du JSFX, `TrackFX_AddByName("JS:NowUndo/NU_SH.jsfx")`, base 0 + échelle 1 = réglage égal à la sortie.
- **5 déc. (In / Out modulés immobiles dans REAPER)** : l'utilisateur voit les LFO sur Out et Loop Quantize (panneau `mp`) mais rien ne bouge. Au banc l'ancien code suivait le LFO : cause NON prouvée. Hypothèse : le JSFX recopiait l'état réel dans `slider76/77` à chaque bloc (REAPER le prend pour un réglage à la main). JSFX : un changement venu de REAPER = slider ≠ valeur vue au bloc d'avant (`io_pub_*`, seuil 0,0001 au lieu de 0,05) ; le slider n'est réécrit QUE si l'état réel change par une autre voie (`io_real_*` : Twister, REC, part...) ; même règle pour `br_sl` (slider 78, `br_real`). Diag : JSFX `gmem 112000+i*60+16` (nb de réglages In/Out venus de REAPER), `+17/+18` (Out / In vus) ; `M.io_diag_tick` (module `5dec-31`) écrit toutes les 10 s des lignes « IO » dans `Dripsody_mod_diag.txt` (valeur donnée par REAPER, mod.active / base / force / vitesse, compteurs des 8 loopers). **Loop Quantize** = grille (In/Out, fraction du BR) : le moduler ne s'entend que si Beat Repeat est ON ; question posée à l'utilisateur sur ce qu'il attend. Bancs `tio.py` OK, LFO continu simulé OK. Non vérifié dans REAPER.
- **5 déc. (Dashboard : boutons Preset Slicer)** : 4 fonctions de bouton `sl_pre1..4` « PRESET SLICER 1..4 » dans `DB.B` du pont `NowUndo_Twister_Web.lua` (ajoutées EN FIN de liste : les bits d'état des autres boutons ne bougent pas) ; appui = `DB.param(i, 49, k)` (comme l'onglet Slicer), cible = sélection / looper n / tous ; allumé = preset courant (`gmem bloc+169`, `DB.bon` « preN ») ; en GATE rien au relâchement. `NowUndo.html` inchangé (liste lue dans le catalogue). Non testé (pas de Lua sur cette machine, ni REAPER).
- **5 déc. (BR visé = Loop Quantize)** : `Dripsody_mod_diag.txt` montrait, après chaque Beat Repeat ON (id 98), des écritures de la fraction (id 59 = slider 24 « Loop Quantize », même valeur : écho d'un contrôleur, sans doute le Twister) → `mlfo` visait Loop Quantize au lieu du BR. JSFX : une écriture `wr_id == 59` qui ne change pas `loop_quant` n'est plus annoncée (`wr_nopub`). Banc `tools/techo_brf.py`. Source exacte de l'écho non trouvée. Non vérifié dans REAPER.
- **5 déc. (GATE au tactile, Dashboard)** : au doigt, un appui long déclenchait un geste du navigateur (`pointercancel`, traité comme un relâchement) → un bouton GATE retombait tout de suite. `NowUndo.html` : en mode JEU, les boutons suivent `touchstart` / `touchend` (preventDefault, plusieurs doigts comptés dans `o.tch`), les événements pointer « touch » des boutons sont ignorés, pas de menu sur appui long (`contextmenu`, `-webkit-touch-callout`). Simulé dans le navigateur (appui + annulation + lever : tenu jusqu'au lever ; souris inchangée). Non testé sur un vrai écran tactile.
- **5 déc. (GATE appui court + diag IO)** : GATE du Dashboard collé sur appui COURT : appui et relâchement arrivaient dans le même cycle du pont (état relu périmé, 2 commandes `+48` écrites dans le même cycle → la 2e écrase la 1re). Pont : `DB.bact` (action d'un bouton), relâchement GATE différé (`DB.GR`, ≥ 80 ms après l'appui `DB.GT`), appliqué par `DB.gflush` avec l'état à jour. Diag IO : plus de filtre sur le nom de l'effet (le looper de l'utilisateur s'affiche « js fx addons/mises à jour du 19 octobre/aNowUndo_V3.6 », dossier introuvable sur P: : REAPER le retrouve sans doute par son nom de fichier). Module `5dec-32`. Out modulé : toujours immobile chez l'utilisateur, en attente des lignes IO. Non testé (pas de Lua ici).
- **5 déc. (rushes xtpo / /tpo)** : tempo de REAPER ×2 / ÷2 si l'Auto-Tempo s'est trompé d'un facteur 2. Scenario : `H.xtpo` / `H.dtpo` (le mot `/tpo` est lu `dtpo`, car `/` sépare deux actions), file Launchpad `tpo_x2` / `tpo_d2`. Launchpad (`VL.tpo_cmd` / `VL.tpo_tick` / `VL.tpo_apply`, build `5dec-tpo1`) : REAPER en lecture + boucle maître → attend que la phase de l'horloge (`gmem so+3`) repasse par 0, puis `SetCurrentBPM(cur × f)` et `VL.align_reaper(0.003)` (recale seulement si l'écart dépasse 3 ms : ÷2 = une ancienne mesure une fois sur deux) ; sans boucle maître ou à l'arrêt : tout de suite. L'Auto-Tempo ne réapplique pas (il ne réagit qu'à un changement de boucle / de temps forcés). Ne pas ajouter `*` au rush (il attendrait 2 boucles). Non testé (pas de Lua ici, ni REAPER).
- **5 déc. (In / Out modulés, poussés par le script + bug drop_send)** : retour utilisateur : GATE OK, `xtpo` / `/tpo` OK, Out toujours immobile. Diag : REAPER donne bien la valeur modulée (`TrackFX_GetParam` 36..85) mais le JSFX voit `slider77` = 66,5 FIXE (n = 0) : REAPER ne transmet pas la modulation à ces sliders (cause inconnue). Contournement : `M.io_push_tick` (appelé par `sh_tick`) lit la valeur modulée de « In / Out (% de la boucle) » de chaque looper modulé (liste relue toutes les 2 s, looper = param 44 « Looper ID ») et la pose dans `gmem 112000+i*60+19` (Out % + 1) / `+20` (In % + 1), 0 = aucune ; le JSFX l'applique comme un réglage REAPER (slider non réécrit, base gardée). Rythme ~30 Hz (Launchpad). Banc `tools/tio_push.py` OK. **Bug** : `nowundo_mod.lua:472` `drop_send` nil (LFO posé sur un réglage qui avait un side-chain : fonction locale définie après) → déclarée avant. Module `5dec-33`. À rouvrir : le projet (JSFX). NU_SH : le diag ne montre aucun S&H au-dessus de 4 Hz (le 20 Hz testé était un LFO REAPER, forme sinus) : NU_SH ne sert qu'à la forme S&H. Non vérifié dans REAPER. **Beat Repeat modulé par LFO** (même problème, signalé ensuite) : poussé aussi, `gmem 112000+i*60+21` = valeur 0..1 + 1 (seuil 0,5 dans le JSFX, appliqué quand l'état poussé change ; le pad garde la main jusqu'au prochain passage du LFO). Banc `tools/tbr_push.py` OK. Module `5dec-34`. **BR confondu avec Loop Quantize** (encore) : les pads BR de l'utilisateur sont des rushes `br, brf 1/16` (1/32, 1/12, 1/8) → la fraction (id 59) arrivait juste après le BR (98) et devenait la cible de `mlfo`. `M.note_moved` : un id 59 moins de 1,5 s après un 98 sur le même looper ne change plus la cible (`M.kept`, journal « -> ignore »). Module `5dec-35`, Launchpad `5dec-br1`. Non vérifié dans REAPER.
- **5 déc. (ordre des pages de rushes)** : fenêtre Rushes (Scenario), boutons `<< DEPL.` / `DEPL. >>` (`H._pg_move(d)`) : la page courante échange sa place avec sa voisine (nom, 64 pads, modes de pad) ; les `go 4x` / `go lp 4x` des rushes sont recalés pour ouvrir la même page (pas les références `p4page_k` du MIDI Learn / Twister). Rangée de 7 boutons (+ PAGE, RENOMMER, << DEPL., DEPL. >>, SUPPRIMER, VIDER, RETIRER SEL.). Scenario toujours à 192 locales. Non testé (pas de Lua ici, ni REAPER).
- **5 déc. (Scenario ↔ Launchpad)** : choisir une page de rushes dans Scenario (`<` / `>`, menu, + PAGE, déplacer, supprimer) l'affiche sur le Launchpad (`H._pg_go(k)` → `p4page_k`, passe en page 4 si besoin) ; un rush joué sur un pad du LP est sélectionné dans Scenario (liste déroulée jusqu'à lui, sa page affichée en bas ; dans la boucle `mcr`, si case connue, pas au relâchement GATE ni pendant une capture). La sélection multiple en cours est remplacée. Non testé (pas de Lua ici, ni REAPER).

## Outils de test (`tools/`)

- Vérifs rapides : `eelcomment.py`, `eelorder.py` (JSFX), `lualoc.py`, `luabal.py`, **`luastr.py`** (Lua : chaîne coupée par un vrai retour à la ligne).
- **Piège Bash ici** : dans un heredoc, `\n` d'un script Python peut devenir un vrai retour à la ligne → toujours passer `luastr.py` après une modif Lua (bug du 6 déc., `ck2`).
- JSFX au banc : `eel2py.py` + `bench.py` traduisent le JSFX en Python ; scripts `t*.py` (copier le JSFX en `v327.jsfx` dans `tools/`,
  puis `cd tools && python3 tXXX.py . v327.jsfx …`). `tprof.py` / `tpeak.py` = coût par échantillon / par bloc.
- Lua : `pip install lupa` → `python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='<script>'; l.execute(open('tools/tXXX.lua').read())"`
  (faux `reaper` ; Launchpad avec `VL_TEST = true`, 8Waves avec `W8_TEST`).
- Web : Playwright (`node tools/*.js`, `reaper_main.js` simule le `main.js` de REAPER).
