# Dripsody (ex-NowUndo) — mémoire de projet pour Claude

> **Base propre du 2 déc. 2026.** Ce fichier est le résumé à jour. L'historique complet (toutes les sessions du 16 nov. au 2 déc.,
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
  Clavier → bus MIDI n), `NU_SH.jsfx` (S&H rapide, posé / retiré tout seul par `nowundo_mod.lua`), `master_synchro` (**MSV3**, seul maître de la synchro + Auto-Tempo), `Effects/NU_*.jsfx` (effets du pack, MIT).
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
+8 slice density · +9 MIDI live · +10 nb de notes · +11 signature des notes ; `112000 + i*60 + 1/2` CPU (ms / étape).
Paramètres en plus : `110000 + (i*3+part)*60`.

Global : `0..24` Master Sync par part (`so = part*10` : `[so]` 1 maître looper / 2 Host, `[so+2]` période, `[so+3]` phase en samples) ·
`100+i` vivant · `130+i` battement · `921` battement MSV3 · `917-919` Auto-Tempo · `950/951` heure de l'appui + adresse cible (REC calé) ·
`955-959` latence / calibration · `300.. / 380-397` drop · `1000000` import (LD_BASE) · tableau de bord du Launchpad : `6000+i` groupe,
`6010+i`/`6020+i` sources, `6030+i` FX looper, `6040+n` FX entrée, `6050+n` in mute, `6060/6061` sélection (clavier), `6062` entrée
sélectionnée, `6063` mode IN, `6070+L` mode Width du Twister, `6098/6099` aux, `6100..` sends loopers, `6164..` sends entrées, `6228..` aux→looper ·
`116000..123999` copie Slicer (cmd 41) · `125000..125539` presse-papiers Slicer, `125990-992` fichiers · `129900+n` mode MIDI de l'entrée,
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
- **Livraison** : commit + push sur `dripsody-dev`, envoyer les fichiers modifiés (il les copie à la main), dire clairement ce qui n'a
  **pas** été testé dans REAPER (presque tout est testé au banc seulement).

## État au 2 déc. 2026 (fait, NON testé dans REAPER sauf mention)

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

## En attente / à vérifier avec l'utilisateur

- Édition MIDI : IGNTEMPO accepté, action 40466 (zoom), `JS_MIDIEditor_ListAll` ; **question posée** : deux taps sur une entrée / clavier
  aussi en entrée MIDI de la piste (cause des notes en double) ?
- Reverse envoyé juste après une sortie de REC (`rec, rec off *2, rev`) : la boucle repart bien en reverse ?
- Enregistrer aussi **CC / pitch bend / aftertouch** (demandé, pas fait).
- ReaPack : 1re vraie installation (chemins `../../`, Setup, `__startup.lua`) ; modèle de projet ; notice.
- Idées en suspens (détail dans l'historique) : « tout est rush », « Quantize global », warp étape 2, miroir 8Waves sur le web,
  Net Session (Ableton Link via reablink), step séquenceur du Slicer, objets animés du Dashboard, 

## Journal récent (ajouter ici, quelques lignes par tâche)

- **2 déc.** : `*` sur un looper vide = cycle du maître (`sync_ready` du Scenario ; 1er REC compté depuis l'appui, sortie 30 ms avant) ;
  une action sans `*` qui attend derrière un `*` n'est plus abandonnée après 3 s (`op.th`). Test `tools/tmaster_star.lua` (5).
- **3 déc.** : **MODULATION** (LFO / side-chain sur le dernier paramètre touché, modulation native de REAPER) : module `nowundo_mod.lua` (registre `Dripsody_Mod`, ne touche jamais une modulation faite à la main), exécuté par le Launchpad (`VL.mod_cmd` / `VL.mod_tick`) ; rushes `mlfo [vitesse] [forme]`, `mside l3|in2`, `moff`, `mclear` (file `mod_*`) ; le JSFX compte ses clear (gmem `112000 + i*60 + 12`) : clear d'un looper = arrête SES modulations, clear all = tout. Tests `tools/tmod.lua`, `tmod_rush.lua`, `tmod_vl.lua`. **Non vérifié dans REAPER** : unité de `lfo.speed` en tempo sync (`M.beat_speed`), numéro de voie `acs.chan`. **Page Twister 10 « Modulation »** (contextuelle : `go tmod`, le Launchpad retient la page d'avant `nowundo_vl/mod_prev`, push Retour) : cellules `CU.P10` (test `tools/tmod_tw.lua`). À faire : onglet web Modulation (visuel), bouton Launchpad pour ouvrir la page.
- **3 déc. (soir)** : `mlfo` vise aussi le réglage **bougé via Dripsody** (Twister, MIDI Learn, Launchpad, rushes) : le JSFX publie `gmem[112000+i*60+13]` (id du réglage) et `+14` (compteur) ; `VL.mod_tick` → `M.note_moved` (table `M.ID2P` id → n° de slider) ; `M.last_touched` prend le plus récent entre « touché dans REAPER » et « bougé dans Dripsody ». Module `3dec-8`, build `3dec-mod7`. Non vérifié dans REAPER : la modulation REAPER du slider2 pilote bien le pitch du JSFX. Note : REAPER portable de l'utilisateur → `Dripsody_mod_diag.txt` est dans `P:\nowundosoft\pas touche\`.
- **3 déc. (nuit)** : **vérifié dans REAPER** : un LFO REAPER sur le slider Pitch (param 1) d'un looper fait bouger le pitch (`NowUndo_ModTest.lua` = test direct du pitch d'un looper, sans détection). Reste à vérifier : `mlfo` en rush après un réglage bougé au Twister / MIDI (bandeau `réglage bougé L1 … retenu`, module `3dec-9`, build `3dec-mod10`).
- **3 déc. (page 10)** : knob « Base » (baseline) en 1re case de la page Twister 10, « Choix » (quelle modulation regler, push = l arreter) deplace en rangee 2 col 4.
- **3 déc. (nuit 2)** : `mlfo` verifie OK dans REAPER sur le pitch. Bug Decay corrige : la base a la pose du LFO etait lue dans `mod.baseline` (REAPER renvoie 0.5 par defaut) au lieu de la valeur actuelle du parametre → Decay sautait a 50 %. Maintenant base = `TrackFX_GetParamNormalized`. Quand on bouge un reglage dans Dripsody PENDANT son LFO, le JSFX publie la valeur du slider (`gmem 112000+i*60+15`, `wr_pubv`) et `M.note_moved(..., val)` met a jour la base (`mod.baseline`, normalisation lineaire via `TrackFX_GetParamEx`, approximative pour les sliders `:log`). Module `3dec-10`, build `3dec-mod11`. Non verifie dans REAPER.
- **3 déc. (sample & hold)** : forme `random` de REAPER (pas par cycle de LFO) ; alias rush `sh`, `snh`, `hold` (ex. `mlfo 1/4 sh`). Module `3dec-21`. A verifier à l oreille : la forme Random de REAPER est bien un échantillonné-bloqué.
- **3 déc. (In / Out modulables)** : sliders JSFX 76 (In %) et 77 (Out %), appliqués comme cmd d édition 1 / 2 (Out gardé, mode autonome) quand REAPER les écrit ; ils suivent l état réel sinon ; publiés en `112000+i*60+13/14/15` (ids 90 / 91, `M.ID2P`) quand Twister/MIDI bougent In / Out. Banc `tools/tio.py`. Module `3dec-20`. A rouvrir : le projet. Risque : sync_hard_resync à chaque bloc pendant un LFO (clics possibles).
- **3 déc. (bandeau cible)** : bandeau PERMANENT sous la barre du haut du Launchpad (`VL.target_info`, REF_OY 76 / OY 72*s) : `CIBLE MODULATION > piste | effet : paramètre [LFO actif]` (rouge = aucune, bleu = cible, vert = modulé) + ligne `surveillance : n FX ouverts, n params, dernier mouvement`. Build `3dec-mod15`. Non vu dans REAPER (mise en page à valider).
- **3 déc. (détection par mouvement)** : comme le script LFO_GUI de l utilisateur (qui marche sur ses VST) : `M.watch_tick` surveille les paramètres des effets des pistes SÉLECTIONNÉES (max 4 pistes, 600 params/effet, hors moteurs Dripsody) ; celui qui BOUGE devient la cible (ignore les déjà modulés). Module `3dec-17`. Même numérotation acs.chan=2 (3/4) et vitesse sync en temps que LFO_GUI.
- **3 déc. (cible par nom)** : REAPER ne note pas « dernier touché » quand on bouge un VST dans son interface -> `NowUndo_ModTarget.lua` (piste sélectionnée -> effet -> filtre -> paramètre) écrit ExtState `nowundo_vl/mod_target` (`pisteGUID|effetGUID|param|heure`), lu par `M.poll_touched` (module `3dec-16`) ; prioritaire si plus récent. Conversion base : JSFX seulement.
- **3 déc. (go tmod)** : `go tmod` en TOGGLE (2e appui) ou GATE (relachement) = retour a la page Twister d avant (`twpage_10t` / `twpage_back`, test `tmod_rush` + `tmod_vl`). `note_moved` retient la cible AVANT tout le reste (module `3dec-14`, build `3dec-mod13`).
- **3 déc. (cible)** : la barre d etat du Launchpad affiche en permanence `CIBLE MODULATION : piste | effet : parametre [LFO actif]` (`M.target_label`, module `3dec-13`, build `3dec-mod12`).
- **3 déc. (base JSFX)** : **mesuré dans REAPER** : pour un effet JSFX, `mod.baseline` est en **unités du paramètre** (Output Volume 0..2 : base 2 = 200 %), pas 0..1 (avant : base ×0,5 → volume plafonnait à 100 %, Decay ~0). `nowundo_mod.lua` : `M.get/M.set(e, "mod.baseline")` convertissent (normalisé ↔ unités via `TrackFX_GetParamEx`, effets `JS:`), `e.base` reste normalisé. Module `3dec-11`. `NowUndo_ModTest.lua` = test d'un paramètre au choix (looper, n° de slider) qui mesure la base.
- **3 déc. (vrai sample & hold)** : la forme Random de REAPER fait des rampes → `mlfo [vitesse] sh` (alias `snh`, `hold`) = entrée `kind "sh"` du registre, pilotée par `M.sh_tick` (appelé à chaque cycle du Launchpad) : valeur au hasard autour de la base, TENUE jusqu'au pas suivant (Hz ou temps). Réglages (profondeur, vitesse, base) via les mêmes clés que le LFO (`M.get/M.set` virtuels). Module `3dec-22`, build `3dec-mod16`. Non vérifié dans REAPER (précision du pas ~ cadence du script).
- **3 déc. (mwin)** : rush `mwin` = ouvre la fenêtre NATIVE de REAPER « Modulation / liaison » (action 41143, `M.show_window`, commande `mod_win`) sur la cible ; REAPER ne l'ouvre que pour le dernier réglage touché : on tente de le lui faire retenir (réécriture de la même valeur), sinon message. Usage : `go tmod, mwin`. Module `3dec-23`, build `3dec-mod17`. **Non vérifié dans REAPER** : numéro d'action 41143, la réécriture rend-elle le réglage « dernier touché » ?
- **3 déc. (filtres rushes)** : menu FILTRE de la liste des rushes : « Nom / texte contient... » (`H._flt.nm`) + **tags** par rush (champ `tags`, 11e champ de la ligne `M`, minuscules séparées par espaces ; clic droit > « Tags... » = `H._tags_edit`, appliqué à la sélection ; sous-menu Tag : Tous / Sans tag / un tag). Copier / coller / dupliquer gardent les tags. Non vérifié dans REAPER (testé : chargement seulement).
- **3 déc. (mside voies)** : l'envoi side-chain choisit la 1re paire de voies LIBRE de la piste du réglage (3/4 sinon la suivante ; `e.chan`, évite les voies déjà prises par un envoi entrant), SANS MIDI (`I_MIDIFLAGS` 31), message si REAPER ne crée pas l'envoi, le journal indique « > voies n/m ». Module `3dec-24`, build `3dec-mod18`. Non vérifié dans REAPER (VST dans un container : le signal arrive-t-il au VST ?).
- **4 déc. (mute des entrées)** : la protection « entrée avec instrument jamais coupée » (`VL.update_input_mutes`) ne vaut plus qu'en mode **MIDI** de l'entrée ; en mode AUDIO retour à l'ancienne règle (entrée sans looper = coupée, même avec un VST dans le container). Recalcul au changement de mode (`VL.set_in_mode`). Build `4dec-in1`. Non testé dans REAPER. À préciser avec l'utilisateur : « couper les entrées audio quand MIDI activé » (couper seulement l'audio matériel de la piste, garder le synthé ?).
- **4 déc. (entrée audio coupée en MIDI)** : entrée en mode MIDI → `I_RECINPUT` de la piste = -1 si c'était une entrée AUDIO (valeur gardée dans `P_EXT:dripsody_audioin`, remise en mode AUDIO ; entrées MIDI jamais touchées), dans `VL.in_apply_chan`. Build `4dec-in2`. Non testé dans REAPER.
- **4 déc. (instrument qui baisse)** : passer une entrée de MIDI à AUDIO recalculait la coupure et coupait l'instrument que les boucles MIDI rejouaient. `VL.midi_loops_playing()` (un looper a des notes, gmem `112000+(i*3+part)*20+10`) protège l'instrument même en mode AUDIO. Build `4dec-in3`. Non testé dans REAPER.
- **4 déc. (panneau mp)** : `dripsody_modulations.lua` (ReaImGui, fourni par l'utilisateur, même dossier que Scenario) = panneau des modulations REAPER (switch, vitesse / amplitude, seuil / release, suppression) ; rush `mp` (`H.mp` / `H._mp`, commande interne `mod_panel`, ouvre le panneau sans passer par le Launchpad). Ne liste PAS les S&H (kind `sh`, pilotés par Dripsody) : à ajouter.
- **4 déc. (S&H au Twister)** : page 10 : les knobs Profondeur / Vitesse / Sync / Direction / Base règlent aussi un S&H ; knob **Forme** : crans 0..5 = formes REAPER, **cran 6 = S&H** (`M.to_sh` / `M.to_lfo` : même entrée, bascule LFO REAPER <-> S&H en gardant profondeur / vitesse / sync). Module `4dec-25`. Test `tools/tmod_tw.lua`. Non vérifié dans REAPER.
- **4 déc. (S&H = une forme de plus)** : panneau `dripsody_modulations.lua` : colonne **Forme** (sine…random, **Sample & Hold** en 7e) pour chaque modulation, liste aussi les S&H du registre (`kind "sh"`), switch = pause (`paused`, le réglage revient à sa base), vitesse / amplitude / suppression. Passer à S&H seulement sur une modulation posée par Dripsody (`M.find_entry`), jamais sur une modulation faite à la main. Module `4dec-26`. Non vérifié dans REAPER (le panneau n'est vérifié qu'à la syntaxe).
- **4 déc. (pitch modulé = gamme du Scaler)** : JSFX V3.27 `@block` : si REAPER (modulation / automation / S&H) pose slider2 hors gamme (`pitch` ≠ `pitch_seen`, valeur de fin du bloc précédent), le Pitch est recalé par `sc_snap` ; les écritures internes (rush pitch absolu, boutons) ne sont pas recalées. Banc `tools/tpitchscale.py`. À rouvrir : le projet. Non vérifié dans REAPER. Vitesse du S&H (plainte « pas en accord ») : cause non identifiée, en attente de précisions (tempo sync : v = temps par cycle, libre : Hz).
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
- **2 déc.** : tap NU_MidiTap : l'utilisateur peut insérer ce qu'il veut entre le tap et le synthé ; le Launchpad ne déplace plus le tap s'il est AVANT l'instrument (même dans un autre container / au 1er niveau). Non testé dans REAPER.
- **2 déc.** : nettoyage : supprimés JSFX V3.6.10 et V3.19..3.26, `8Looper_Panel`, `virtual_launchpad_web`, `DashBoard`, anciens scripts de `NowUndo/Scripts/` (racine), `NowUndo_Web_Package`, `openners`, `__pycache__`. Gardé : `Scripts/__startup.lua`, `NowUndo/README.md` (très ancien, à réécrire).
- **2 déc.** : base propre : branche `dripsody-dev`, ce fichier résumé, ancien `CLAUDE.md` → `docs/HISTORIQUE.md`.

## Outils de test (`tools/`)

- Vérifs rapides : `eelcomment.py`, `eelorder.py` (JSFX), `lualoc.py`, `luabal.py` (Lua).
- JSFX au banc : `eel2py.py` + `bench.py` traduisent le JSFX en Python ; scripts `t*.py` (copier le JSFX en `v327.jsfx` dans `tools/`,
  puis `cd tools && python3 tXXX.py . v327.jsfx …`). `tprof.py` / `tpeak.py` = coût par échantillon / par bloc.
- Lua : `pip install lupa` → `python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='<script>'; l.execute(open('tools/tXXX.lua').read())"`
  (faux `reaper` ; Launchpad avec `VL_TEST = true`, 8Waves avec `W8_TEST`).
- Web : Playwright (`node tools/*.js`, `reaper_main.js` simule le `main.js` de REAPER).
