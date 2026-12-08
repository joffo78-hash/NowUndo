# Dripsody (ex-NowUndo) — mémoire de projet pour Claude

> **Résumé à jour au 6 déc. 2026.** L'historique complet (toutes les sessions du 16 nov. au 6 déc.,
> décisions, causes de bugs, détails de chaque fonction) est dans **`docs/HISTORIQUE.md`** : le lire **seulement** pour la partie
> touchée (chercher le mot-clé : `grep -n "Slicer" docs/HISTORIQUE.md`), pas en entier (185 Ko).
> À chaque fin de tâche : ajouter **quelques lignes** dans « Journal récent » ci-dessous ; quand il dépasse ~40 lignes, déplacer les
> plus anciennes dans `docs/HISTORIQUE.md`.

Looper 8 instances synchronisées pour **REAPER** : un JSFX (moteur audio) + scripts Lua (Launchpad, Twister, MIDI Learn, 8Waves,
Scenario / Rushes, SL25, ponts web) + une télécommande web (`NowUndo.html`).
**Utilisateur** : francophone (tutoiement), musicien, teste tout lui-même dans REAPER (Windows, buffer 128 ; portable Realtek + ASIO4ALL
= « pires conditions » ; vieille machine i7-3770K pour le CPU).

## Branches

- **`dripsody-dev2`** = branche de travail courante (6 déc., créée depuis `ccr-f1fd7d65-mh4fv4` qui contient TOUT : batteur, synchro
  REAPER, modulation...). Le dépôt se clone à part (le dossier REAPER de l'utilisateur n'est pas un dépôt git).
- `ccr-f1fd7d65-mh4fv4` (5-6 déc.) et `dripsody-dev` (2-5 déc.) : figées, ne plus y écrire.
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
- **Livraison** : commit + push sur `dripsody-dev2`, PUIS copier soi-même les fichiers modifiés dans son REAPER portable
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

## État au 6 déc. 2026 (fait, NON testé dans REAPER sauf mention)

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
- Idées en suspens (détail dans l'historique) : « tout est rush », « Quantize global », warp étape 2, miroir 8Waves sur le web,
  Net Session (Ableton Link via reablink), step séquenceur du Slicer, objets animés du Dashboard, onglet web Modulation,
  bouton Launchpad pour la page 10, autres gains CPU (tanh, passe-bas, `exp()`).

## Journal récent (ajouter ici, quelques lignes par tâche)

- **6 déc. (nouvelle base)** : branche **`dripsody-dev2`** créée depuis `ccr-f1fd7d65-mh4fv4` (tout le travail des 5-6 déc.) ;
  journal des 5-6 déc. déplacé dans `docs/HISTORIQUE.md` (« Journal du 5 au 6 déc. ») ; résumé ci-dessus (État, En attente).
- **7 déc. : rush `drum`** (Scenario, `H.drum` / `H._drum`, exécuté dans `fire_glob`, sans le Launchpad) : `drum` = Marche ↔ Arrêt,
  `drum on` / `off`, `drum fill` ; tous les `NU_Drummer` du projet (trouvés par `fx_ident`, réglages par leur nom « Marche » /
  « Fill (maintenant) »). Batteur : Marche allumée en cours de mesure → départ au **prochain temps 1** (`st_arm` / `st_wait`) ;
  Arrêt immédiat. `*` ne s'applique pas à `drum` (le temps 1 suffit). Non testé dans REAPER. Idée écartée pour l'instant : import REX2
  (slices → Slicer), voir la conversation du 7 déc. si elle revient.
- **7 déc. (2)** : éditeur de rushes, catégorie **Batteur** (`drum`, `drum on`, `drum off`, `drum fill`). Batteur trouvé **aussi dans
  les containers** (imbriqués) : `H._fxall` (Scenario) et `fxall` dans `VL.drum_tick` (Launchpad, build **`7dec-dr1`**).
- **7 déc. (3) : Multiply + MIDI** : les notes de la boucle de base sont recopiées à chaque extension (`mx_mb` = copie prise avec
  `base_backup`, drapeau `mx_mbp`, collée dans `multiply_extend`) ; notes jouées pendant le Multiply non dupliquées (comme l'audio).
  Banc `tools/tmultmidi.py` (6 OK ; l'ancienne version échoue).
- **7 déc. (4) : rushes dès le démarrage** : Scenario lancé par `__startup.lua` **sans fenêtre** (ExtState `NowUndo_Scn/boot_bg` = heure
  du lancement, valable 10 s → `H._bg = true`) ; relancer le script ouvre la fenêtre. Ajouté au `__startup.lua` local de l'utilisateur
  (`_RSee5640da…`, sauvegarde dans le scratchpad) et au bloc écrit par `NowUndo_Setup.lua` (Rushes cochés par défaut).
- **7 déc. : SYNC (Launchpad)** : synchro libre + **tous les loopers vides** (aucune boucle, aucun REC / attente) → **Host** directement
  (`LPF.all_loopers_empty`, dans `LPF.sync_engage`, donc aussi le rush `sync`). Synchro engagée (Host ou maître) = SYNC allumé, l'appui libère.
  **Batteur sous Host** : synchro Host engagée = comme un maître (`clk_kind` 1 : écoute des loopers, continue seul au Stop de REAPER,
  phase calculée depuis `beat_position`) ; démarre avec la lecture de REAPER. Les loopers publient aussi leur table rythmique sous Host.
  Banc `tdrum.py` 13). Non testé dans REAPER. **QuNeo Sampler** (`Effects/QuNeo_Sampler.jsfx`, local seulement, hors dépôt) : glisser un pad
  = échange, Alt+clic = vider / remettre, dossier glissé = retrouver les sons introuvables. Piège EEL2 vu : `SWB` = `swb` (casse) !
- **8 déc. : batteur** : 13 styles écrits à la main en plus (20 + Style appris, **mis en dernier** : slider 35 caché `pfmt`, anciens projets convertis 7 → 20, 8..20 → 7..19). **Percussions** (voix 12..18 : shaker, tambourin, congas, cloche, claves, bongo ; curseur Percussions 0 / 50 = motif / 100 = bavardes, canal à part, notes réglables). **Fenêtre complète** : tous les curseurs de REAPER cachés (`-`), onglets Batteur / Notes MIDI, clic droit = défaut ; style appris par un menu (slider 45 `lsty`, fichier ouvert par son nom `NowUndo_Drummer/<nom>.txt` ; le curseur-fichier 19 ne sert plus : vu dans REAPER, l'écrire depuis le code ne change pas le fichier ouvert). Widgets façon looper (valeur passée / rendue, `sliderchange` dans l'appelant) : les chaînes `i == 2 ? slider2` ne marchaient pas dans REAPER. Mémoire : grilles 740000 / 748000, PRM 756000, GRD 760000. Bancs `tdrum.py` 14) et `tdrumui.py`. Testé dans REAPER : menus, barres, Marche, choix du style appris (Funk 107 fills → Rock 130). Pas écouté.

- **8 déc. : ÉDITEUR D'EFFET** (Launchpad + Twister) : **appui long (1 s) sur FX SLOT D5-D8 ou SEND C5-C8** (page Main, mode **Toggle**)
  = fenêtre flottante de l'effet (slot : 1er effet DANS le container ; send : 1er effet de la piste aux) + **Twister page 11
  « Edition FX »** (16 paramètres de l'effet, banques de 16 par `< >` du bandeau, push = valeur à l'ouverture, valeur affichée par REAPER).
  Activation toujours **à l'appui** (jamais au relâchement, rien d'annulé par l'appui long). Fermer la fenêtre / 2e appui long =
  Twister rendu à sa page **d'avant l'appui** (sauf si on a changé de page à la main). Pas d'éditeur en **Gate** ni en combo
  (PAGE 1 maintenue). Pendant l'édition, `VL.fx_nav` ne change plus la page. ExtState `nowundo_vl/fx_edit` = `GUID piste|GUID effet|libellé`.
  Launchpad build **`8dec-fxed`**, Twister **3.6-fxed**. Code : `VL.fx_editor*`, `VL.FXED`, `LPF.fx_inner` / `fx_find_guid` (Launchpad) ; `CU.FE`, `CU.p11_cells` (Twister). Bancs `tfxedit.lua` (22) et
  `tfxedit_tw.lua` (11). Non testé dans REAPER. Rushes (ex-page FX) : pas d'appui long éditeur (à voir).

- **8 déc. (2) : « INHIBE GROUPE » partagé** : le Launchpad publie `nowundo_vl/group_inhibit` (1 tant qu'un pad GROUP est maintenu, ou
  HOLD / Ctrl + groupe choisi ; 0 à la sortie du script) → le MIDI Learn et le Twister web le suivaient déjà mais personne ne l'écrivait.
  Le Launchpad respecte aussi le bouton « Inhibe groupe (maintenir) » du MIDI Learn (`group_inhibit_ml`, dans `VL.group_inhibit`).
  **Twister** : `group_peers` vide si l'un des deux est à 1 → knobs, pushs et pages 4/5/9 (`page_targets`) sur le looper sélectionné seul.
  Launchpad **`8dec-inhib`**, Twister **3.7-inhib**. Banc `tinhib.lua` (12). Non testé dans REAPER.

- **9 déc. : appui long REC (Launchpad)** : la bascule **REC>DUB** marche aussi sur un looper **vide** (avant : la prise provisoire
  était annulée sans basculer le mode). Maintenant : looper vide = prise annulée + clear **et** bascule ; looper plein = bascule.
  `VL.rec_pad_long`, build **`9dec-recdub`**. Non testé dans REAPER.
  **(2)** même geste depuis le **MIDI Learn** : REC appris tenu 1 s (`RECL`, `recl_tick`) → file `NowUndo_VLcmd/q` ligne
  `rec_long_<masque des loopers>` → `VL.rec_pad_long(list)`. CC : seulement si le bouton envoie un relâchement (0) ; pas en Gate.
  Le mode REC>DUB lui-même s'appliquait déjà au REC du MIDI Learn (`VL.rec_dub_tick` lit l'état des loopers). Build **`9dec-recdub2`**.

- **9 déc. (3) : RESTART enchaînés** : le double appui sur RESTART (0,4 s) relançait les 8 loopers → supprimé (Launchpad et MIDI
  Learn). **Appui long (1 s) sur RESTART** = toutes les boucles (`VL.restart_all`) ; MIDI Learn : cible « Restart (tous les loopers) »
  (`act:restart_all`). Build **`9dec-rst`**. Non testé dans REAPER.

- **9 déc. (4) : plus aucun patch en pages 2 / 3** : cause probable = **geste de peinture fantôme** (`paint` jamais remis à nil :
  relâchement du 1er pad perdu, ou erreur dans `pnt.set` / `snap` APRÈS la création de `paint` mais AVANT `down[key]`). Correctif dans
  `VL.on_pad_pressed` : geste dont le 1er pad n'est plus dans `down` = libéré (log « geste de patch bloque ») ; `down[key]` posé avant,
  `set` / `snap` sous pcall (log « patch … : erreur »). Build **`9dec-patch`**. Non testé dans REAPER ; cause exacte non confirmée.

- **9 déc. (5) : pad GROUP tenu + Twister** : le pad GROUP est « différé » (tap au relâchement) et n'était marqué « maintien » que si un
  autre pad du Launchpad était touché → tourner un knob du Twister pendant le maintien puis relâcher = tap → sélection de groupe
  basculée, looper sélectionné changé. Maintenant : GROUP tenu ≥ 1 s = pas de tap (`VL.on_pad_released`). **REVERSE long** =
  `VL.rev_pad_long` : reverse de l'appui annulé + Auto Reverse (ping-pong) seul. Build **`9dec-grp`**. Banc **`tools/t9dec.lua`**
  (10 OK, couvre aussi REC long / `rec_long_<masque>` / RESTART). **Lua au banc** : `pip install lupa` marche maintenant →
  `cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/tXXX.lua virtuallaunchpad_main.lua` (`tinmode` : 8 échecs déjà avant).

- **9 déc. (6) : inhibe groupe + Twister (pitch)** : au banc (Twister chargé EN ENTIER, `tools/ttw_inhib.lua`), l'inhibe marchait déjà
  (pages 2 / 9) SAUF inhibe posée pendant un geste (instantané des pairs gardé 0,6 s : `gesture()` / `CU.set_group`) → corrigé
  (`tw_inhib()` dans la clé / `g.inh`). En-tête du Twister : **« SOLO (groupe inhibe) »** tant que l'inhibe est reçue + **version**
  (`3.8-solo`) pour vérifier la copie qui tourne. Cause côté utilisateur non confirmée (vieux Twister installé ?). Non testé dans REAPER.

- **9 déc. (7) : SOLO verrouillé retiré** (clic droit / GROUP tenu 1 s : refusé par l'utilisateur, « au relâchement le groupe reprend
  la main ») → seul le **maintien** du pad GROUP inhibe. Inhibe toujours « ne marche pas » sur le vrai matériel (pitch du Twister) alors
  que les bancs passent → **diagnostic `Dripsody_inhib_diag.txt`** (dossier de REAPER, 400 lignes / lancement) : Launchpad
  (`VL.inh_diag` : pad GROUP matériel appuyé / relâché, chaque publication de `group_inhibit`) + Twister (`INHD.log` : début de
  chaque geste sur un looper groupé, inhibe lue, nb de pairs). Launchpad **`9dec-inhd`**, Twister **`3.9-diag`**. Non testé dans REAPER.

- **9 déc. (8) : sélecteurs de looper (rangée du haut)** : l'appui long n'ouvre plus la fenêtre du looper (demande de l'utilisateur) ;
  appui = sélection, relâchement court = ferme la fenêtre si elle était ouverte, fenêtre ouverte = suit le looper sélectionné (inchangés).
  `VL.looper_button_long` n'est plus appelé. Launchpad **`9dec-nowin`**. Non testé dans REAPER.

- **9 déc. (9) : REVERSE long → Auto Reverse, vraie cause** : un looper n'a qu'**une boîte de commande** (gmem +48) ; `VL.rev_pad_long`
  écrivait « reverse » (annulation) puis « auto_rev » dans le même cycle → le JSFX ne voyait que le ping-pong, le reverse de l'appui
  restait. Hors mode Launch, les deux passent maintenant par la file espacée (`VL.queue_op` / `VL.fire_pump`, 80 ms par looper).
  **Piège général** : jamais 2 commandes au même looper dans le même cycle (passer par `VL.queue_op`). Banc `t9dec.lua` (boîte gmem
  simulée : « 4 4 5 » ; l'ancienne version donne « 4 5 »). Launchpad **`9dec-rev2`**. Non testé dans REAPER.

- **9 déc. (10) : pad NORMAL / REVERSE / AUTO REV refait** (« une fois en Auto Reverse, plus moyen d'en sortir ») : appui court =
  reverse on / off ; **appui court en Auto Reverse = retour Normal** (ping-pong off + reverse off, l'appui long de ce même appui
  ne fait rien) ; appui long = Auto Reverse (reverse de l'appui annulé). LED : orange = Auto Reverse, allumé = Reverse, éteint = Normal
  (`VL.rev_pad_press` / `VL.rev_pad_long` / `VL.rev_led`, commandes enchaînées par `VL.queue_op`). Banc `t9dec.lua` avec faux JSFX
  (boîte +48, état +17 / +18). Launchpad **`9dec-rev3`**. Non testé dans REAPER.

- **9 déc. (11) : 8Waves** : étiquette **« AUTO REV »** (orange, comme le pad du Launchpad) quand le looper est en Auto Reverse
  (gmem +18) ; remplace « REVERSE » dans ce cas. Non testé dans REAPER.

- **9 déc. (12) : Twister, Link P/S en MAGENTA** : encodeurs Speed / Pitch d'un looper en Link P/S (gmem +9) = couleur `CU.LINK_TWC = 100`
  (page 2 : par looper ; page 9 : looper sélectionné, cases 1,0 / 1,1) ; couleurs renvoyées dès que le link change (`CU.link_sig`).
  Twister **`3.10-link`**. Banc `tools/ttw_link.lua` (5 OK, fausse sortie MIDI). Non testé sur le vrai Twister (teinte 100 vs rose 108 de la page 2 : à juger).
  **(2)** « ça marche pas, ni sur le vrai ni dans la fenêtre » → teinte **115** (100 trop proche du rose 108), magenta aussi dans la
  fenêtre et le web (`CU.LINK_COL`), en-tête **« LINK L1 L3 »** = loopers que le Twister voit en link (diagnostic). Twister **`3.11-link`**.
  Banc `ttw_link.lua` (7 OK, fenêtre dessinée au banc : `getchar` = 0 + champs `gfx` numériques). Non testé sur le vrai Twister.
  **(3)** cause côté utilisateur : **une vieille copie du Twister tournait** (en-tête sans la bonne version) → il a lancé la bonne : magenta
  vu mais « pas assez radical » → encodeurs liés qui **pulsent** (canal 3 du Twister, `CU.LINK_ANIM = 13` ; 0 envoyé avant la luminosité
  pour arrêter une pulsation) + magenta qui pulse dans la fenêtre. Twister **`3.12-pulse`**. Banc `ttw_link.lua` (9 OK). **À retenir** : un
  « ça ne marche pas » sur le Twister = d'abord vérifier la version de l'en-tête (l'inhibe groupe du 9 déc. a pu en souffrir aussi).

- **9 déc. (13) : miroir ROUTING** `Virtual_Launchpad_routing.lua` (copie du miroir 3 pages) : **toujours** pages 2 (Routing in) et 3
  (Routing L→L), **l'une au-dessus de l'autre**, ne suit jamais la page du Launchpad (la page n'est pas dans l'état partagé : rien ne la
  change). Interactif (patch, glisser), position / dock à part (ExtState `NowUndo_VL_Routing`), peut tourner avec le miroir 3 pages.
  Banc `tools/tvl_routing.lua` (8 OK : bon pad touché dans chaque grille, page du Launchpad inchangée). Non testé dans REAPER.

- **9 déc. (14) : rush `xgrid`** (Scenario) = grille de **sortie du REC synchro** (MSV3, slider 6 « Exit Grid », 5 valeurs) :
  `xgrid bar | beat | 1/8 | tri | 1/16`, `xgrid` seul = suivante ; GATE / toggle off = grille d'avant (`H._xg_prev`). Exécuté dans
  `fire_glob` (`H._xgrid` : MSV3 trouvé par `fx_ident` / nom, aussi en container, réglage par son nom) ; pas besoin du Launchpad.
  Éditeur : catégorie « Sortie REC sync ». Scenario reste à 192 locales (tout dans `H`). Banc `tools/txgrid_rush.lua` (9 OK). Non testé dans REAPER.
  **(2)** « ça ne change rien au statut de SYNC » : le **MSV3 lisait `slider6` / `slider7`** alors que ces réglages ont un nom
  (`sync_grid` / `sync_start`) → changer le paramètre depuis REAPER (rush) restait sans effet ; le code lit maintenant les noms
  (**projet à rouvrir**). Pads `xgrid <valeur>` en **toggle** = **exclusifs** : allumé seulement si le MSV3 est sur cette grille
  (gmem 99, `mac_active` + `H._mirror`) ; 2e appui = grille d'avant. MSV3 cherché aussi sur la piste master ; diagnostic
  `Dripsody_xgrid_diag.txt`. Banc `txgrid_rush.lua` (15 OK). Non testé dans REAPER.
  **(3)** diag de l'utilisateur : « MSV3 introuvable » (liste coupée à 80 effets, piste 10 pas vue) → MSV3 reconnu aussi par son
  **réglage « Exit Grid »** (tout effet JS, quel que soit le nom du fichier local), liste du diag jusqu'à 400 effets.
  **(4)** pads `xgrid <valeur>` en mode **normal** aussi : allumés seulement sur la grille active (Scenario publie `id@case`,
  Launchpad `state()` les traite comme un toggle). Launchpad **`9dec-xg`**. Banc `txgrid_rush.lua` (17 OK). Non testé dans REAPER.

- **9 déc. (15) : clavier à entrée fixe** (« doit jouer son entrée même si elle n'est pas sélectionnée, jamais les autres ») : cause probable
  = REAPER perd le **bus MIDI** dans les envois de la piste Clavier (jamais vérifié) → le tap voyait bus 0 = « entrée sélectionnée ».
  Maintenant `NU_Clavier` ne passe plus par les envois : il publie son MIDI dans l'**anneau gmem 147000** (compteur + 512 × 5 :
  heure, offset, status, d1 + d2*256, n° du clavier ; `147999` = 2 = nouveau Clavier actif) ; chaque `NU_MidiTap` le lit (fonction
  `live`) et ignore alors le MIDI reçu sur un bus 1..15. **gmem `129950+k`** = 1 (Launchpad, `VL.IN.ownoff`) : l'entrée MIDI propre de la
  piste IN k est un clavier coché ou « tous les MIDI » → ce MIDI (bus 0) est ignoré (sinon doublon / entrée sélectionnée).
  Launchpad **`9dec-clav`**. Banc **`tools/tclavtap.py`** (9 OK : 3 taps + 2 claviers traduits en Python). Non testé dans REAPER
  (**projet à rouvrir** : 2 JSFX changés).
  **(2) nouvelle stratégie demandée** (« trop compliqué ») : menu **CLAV** → pour chaque clavier, on **coche les entrées qu'il pilote**
  (IN1..IN8, plusieurs possibles) ; une seule joue : la **dernière sélectionnée parmi les siennes** sur la rangée IN du Launchpad
  (`VL.clav_follow` dans `VL.select_input`) ; les autres claviers ne bougent pas ; rien coché = suit l'entrée sélectionnée (comme avant).
  `nowundo_vl/clavs` = `nom\t2,3,5` (ancien format `nom\tk` / `0` relu), entrée active `nowundo_vl/clav_act` = `nom\tk` ;
  gmem `129910+n` = entrée active (le tap n'a pas changé). Launchpad **`9dec-clv2`**. Banc **`tools/tclav2.lua`** (15 OK, menu compris). Non testé dans REAPER.
  **(3)** erreur ligne 1208 (`has` nil) en cochant une entrée sur un clavier neuf → corrigé, Launchpad **`9dec-clv3`**, banc 16 OK.
  **(4) ce que voulait vraiment l'utilisateur** : la **page 2 (routing IN → loopers)** : dans la colonne d'un looper, les entrées
  pilotées par un même clavier sont **exclusives** (affecter INa → Lb coupe INx → Lb des autres entrées de ce clavier) et le clavier
  **joue l'entrée qu'on vient d'affecter** (pas besoin de la sélectionner). Dans `VL.set_route` (donc aussi glisser / rushes).
  Les entrées d'un clavier se déclarent toujours dans le menu CLAV. Launchpad **`9dec-clv4`**, banc `tclav2.lua` 22 OK. Non testé dans REAPER.
  **(5)** « ça ne déconnecte toujours pas » : l'utilisateur choisit le contrôleur **dans REAPER** (entrée MIDI de la piste IN,
  `I_RECINPUT`), pas dans CLAV → groupes aussi par **port MIDI de la piste** (`VL.dev_of_inputs`, « tous les MIDI » exclu) :
  exclusivité page 2 + entrée active par contrôleur (`nowundo_vl/dev_act`, `VL.dev_follow` à l'affectation et à la sélection) ;
  **gmem `129960+k`** = 0 règle d'avant (sélection) / 1 joue / 2 se tait, lu par `aim(0)` du tap (une entrée seule sur son
  contrôleur joue toujours). Diagnostic **`Dripsody_clav_diag.txt`** (chaque affectation : contrôleur vu pour chaque entrée).
  Launchpad **`9dec-clv5`**, bancs `tclav2.lua` 27 OK, `tclavtap.py` 12 OK. Non testé dans REAPER (projet à rouvrir : tap changé).
  **(6)** testé par l'utilisateur : « ça marche » mais l'exclusivité doit valoir pour **tous les loopers** → affecter INa → Lb coupe
  toutes les affectations (L1..L8) des autres entrées du même contrôleur. La sélection seule (rangée IN) ne coupe rien.
  Launchpad **`9dec-clv6`**, banc `tclav2.lua` 28 OK.

- **9 déc. (16) : page 3 orientée comme la page 2** : **ligne = looper source, colonne = looper destination** (avant : l'inverse).
  `route_pad(3, row, col, "l_l", row, col)`, LED `l_l[row][col]`, étiquettes `PAD_LABEL[3]` = « Lrow/ Lcol ». Les connexions
  enregistrées (`l_l[src][dst]`, presets) ne changent pas ; les miroirs suivent (ils chargent le script). Launchpad **`9dec-p3`**.
  Banc `tvl_routing.lua` (8 OK, ligne 3 / colonne 5 = L3 → L5). Non testé dans REAPER.
  Web et miroir Routing suivent sans changement (rendu + appuis = ceux du Launchpad) : banc **`tools/tweb_p3.lua`** (4 OK : appui web, LED, étiquette).

- **9 déc. (17) : Cloud Size max 2000 ms** (avant 1000) : JSFX (slider 62 `<1,2000>`, écriture `wr_id 62`, bouton de la fenêtre),
  Twister (page Cloud `cells["0,2"]` + table des knobs, version **`3.13-size`**), MIDI Learn, pont web, SL25 (lo / hi = 1 / 2000, log).
  Les réglages déjà faits gardent leur valeur ms ; position du knob log un peu décalée (même ms = course un peu plus courte).
  Non testé dans REAPER (**projet à rouvrir** : JSFX changé).
  **(2)** « Twister toujours limité à 200 » : c'était le **Grain (ms)** du pitch / time-stretch (slider 4, `wr_id 6`, 20..200) →
  **20..2000 ms, échelle log** (slider `:log=80`, bouton `ui_log_knob` de la fenêtre, tables Twister / MIDI Learn / web / SL25 en `"log"`).
  Twister **`3.14-grain`**. Non testé dans REAPER (projet à rouvrir).
  **(3)** à la demande : **Cloud Size remis à 1..1000 ms** (comme avant) ; seul le Grain du pitch reste à 2000. Twister **`3.15-grain`**.

- **9 déc. (18) : choix des claviers sauvés dans le PROJET** (« pas sauvés avec REAPER ») : `clavs`, `clav_act`, `dev_act`, `clav_loop`
  passent par `VL.ckv_get` / `VL.ckv_set` = **ProjExtState `Dripsody_Clav`** (écrit avec le .RPP ; `-` = vide voulu) + mémoire de REAPER
  (`nowundo_vl`, relue seulement si le projet n'a rien : anciens projets). Launchpad **`9dec-ckv`**. Bancs `tclav2.lua` 32 OK, `tinstr.lua` 28 OK
  (les bancs qui écrivent `EXT["nowundo_vl/clavs"]` effacent aussi `PEXT`). Non testé dans REAPER.

- **7 déc. : 8Waves, Auto-Replace en couleur** : forme d'onde **verte** quand rien n'entre (porte fermée), **orange** quand ça
  enregistre (porte ouverte). Le looper publie la porte en **gmem `114000 + i*3 + part`** (0 = pas en Auto-Replace, 1 fermée, 2 ouverte).
  Non testé dans REAPER (projet à rouvrir : JSFX changé ; relancer 8Waves).

- **7 déc. (2) : menu CLAV toujours pas gardé** (version `9dec-ckv`, projet enregistré) : cause = valeurs sur **plusieurs lignes**
  (un clavier par ligne) ; REAPER coupe une valeur au 1er retour à la ligne (`reaper-extstate.ini` et `.RPP`) → seul le 1er clavier
  revenait. `VL.ckv_set` / `VL.ckv_get` encodent maintenant `%0A` / `%09` / `%25` (`VL.ckv_enc` / `ckv_dec`, anciennes valeurs relues).
  **Piège** : jamais de `\n` dans un ExtState / ProjExtState persistant. Launchpad **`7dec-ckv2`**. Banc **`tools/tckv.lua`** (8 OK,
  REAPER simulé qui coupe ; l'ancienne version : 5 échecs), `tclav2.lua` 32 OK, `tinstr.lua` OK. Non testé dans REAPER.

- **7 déc. (3) : rush `drop`** (catégorie **Enregistrement** de l'éditeur) = pad DROP du Launchpad (groupe sélectionné, sinon drop
  solo du looper sélectionné ; la cible `l3` est ignorée) : `drop` = bascule ON / OFF (`drop_group`), `drop on` / `drop off`
  (`drop_on` / `drop_off` : le Launchpad ne bascule que si l'état n'y est pas déjà), GATE : relâchement = OFF. `H.drop` (Scenario,
  toujours 192 locales). Launchpad **`7dec-drop`**. Bancs `tools/tdrop_rush.lua` (6 OK), `tools/tdrop_lp.lua` (6 OK). Non testé dans REAPER.

- **8 déc. : overdub / replace en mode D = tête « neutre »** (demande : « remplir le buffer à vitesse 1, pitch 0, In 0 / Out 1, à
  l'endroit, quel que soit l'état de la lecture ») : en D (hors Slicer), overdub / replace / auto-replace passent **toujours** par
  l'écriture brute (avant : seulement si vitesse / pitch / reverse changés) ; la tête d'écriture court sur **tout le buffer**
  (plus la fenêtre In / Out), calée sur la lecture au début, **plus recalée** à chaque bouclage de la lecture ; collée à chaque tour
  du buffer (`dub_raw_tick`). Mode A inchangé. Banc **`tools/trawfull.py`** (6 OK : vitesse 0,5 / 1 / 2, reverse, dub / replace,
  fenêtre 25..50 % ; l'ancienne version échoue), `traw.py` inchangé. Non testé dans REAPER (projet à rouvrir).
  **(2)** « ça doit entrer dès que c'est enregistré, pas à la fin de la boucle » (et être joué avec les transformations en cours) :
  chaque case finie par la tête d'écriture est **collée tout de suite** dans la boucle (`dub_merge_cell` dans `dub_raw_tick`) →
  entendue dès que la lecture (transformée) y passe. Banc `trawfull.py` : impulsion dans la boucle 5 ms après (6 OK ; avant : 0.02).

## Outils de test (`tools/`)

- Vérifs rapides : `eelcomment.py`, `eelorder.py` (JSFX), `lualoc.py`, `luabal.py`, **`luastr.py`** (Lua : chaîne coupée par un vrai retour à la ligne).
- **Piège Bash ici** : dans un heredoc, `\n` d'un script Python peut devenir un vrai retour à la ligne → toujours passer `luastr.py` après une modif Lua (bug du 6 déc., `ck2`).
- JSFX au banc : `eel2py.py` + `bench.py` traduisent le JSFX en Python ; scripts `t*.py` (copier le JSFX en `v327.jsfx` dans `tools/`,
  puis `cd tools && python3 tXXX.py . v327.jsfx …`). `tprof.py` / `tpeak.py` = coût par échantillon / par bloc.
- Lua : `pip install lupa` → `python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='<script>'; l.execute(open('tools/tXXX.lua').read())"`
  (faux `reaper` ; Launchpad avec `VL_TEST = true`, 8Waves avec `W8_TEST`).
- Web : Playwright (`node tools/*.js`, `reaper_main.js` simule le `main.js` de REAPER).
