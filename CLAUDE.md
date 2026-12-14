# Dripsody (ex-NowUndo) — mémoire de projet pour Claude

> **Résumé à jour au 13 déc. 2026.** L'historique complet (toutes les sessions du 16 nov. au 9 déc. ; 9-11 déc. : section « Journal du 9 au 11 déc. »,
> décisions, causes de bugs, détails de chaque fonction) est dans **`docs/HISTORIQUE.md`** : le lire **seulement** pour la partie
> touchée (chercher le mot-clé : `grep -n "Slicer" docs/HISTORIQUE.md`), pas en entier (185 Ko).
> À chaque fin de tâche : ajouter **quelques lignes** dans « Journal récent » ci-dessous ; quand il dépasse ~40 lignes, déplacer les
> plus anciennes dans `docs/HISTORIQUE.md`.

Looper 8 instances synchronisées pour **REAPER** : un JSFX (moteur audio) + scripts Lua (Launchpad, Twister, MIDI Learn, 8Waves,
Scenario / Rushes, SL25, ponts web) + une télécommande web (`NowUndo.html`).
**Utilisateur** : francophone (tutoiement), musicien, teste tout lui-même dans REAPER (Windows, buffer 128 ; portable Realtek + ASIO4ALL
= « pires conditions » ; vieille machine i7-3770K pour le CPU).

## Branches

- **`dripsody-dev4`** = **branche de travail courante** (12 déc. ; 200 commits d'avance sur `dripsody-dev3` : contient TOUT le travail du 10 au 12 déc.).
  Le dépôt se clone à part (le dossier REAPER de l'utilisateur n'est pas un dépôt git) : `git clone --branch dripsody-dev4 https://github.com/joffo78-hash/NowUndo.git`.
- **À ne pas oublier** : d'autres sessions ont poussé des branches `claude/*` PLUS RÉCENTES que `dripsody-dev3` (`claude/ecstatic-faraday-x2jfw3`,
  `claude/clever-albattani-2c7twm` : « trouver les pistes par leur nom au lieu du numéro », 12-13 déc.) : vérifier si elles sont fusionnées dans `dripsody-dev4`
  (`git rev-list --count origin/dripsody-dev4..origin/<branche>`) avant de dire que tout est à jour.
- Figées (ne plus y écrire) : `dripsody-dev3` (9 déc.), `claude/elegant-ritchie-w1eber` (= dev3), `claude/magical-carson-398z7u` (7-9 déc.), `dripsody-dev2` (6-8 déc.),
  `ccr-f1fd7d65-mh4fv4` (5-6 déc.), `dripsody-dev` (2-5 déc., créée depuis `nowundo-sends` qui contient TOUT : `main`, `nowundo-v3.26`, `nowundo-v3.27`,
  `nowundo-dashboard`). `claude/magical-pasteur-gox6po` = 1re version de l'éditeur d'effet, remplacée.
- `main` = paquet ReaPack publié (1er nov., très ancien). **Ne jamais fusionner sur `main` sans l'accord de l'utilisateur** (la fusion
  publie le paquet ReaPack « Dripsody »).
- Adresse du dépôt : `https://github.com/joffo78-hash/NowUndo.git` (si le push affiche « moved », sans gravité).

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

**Ajouts du 10 au 12 déc.** (gmem, détail dans `docs/HISTORIQUE.md` et le Journal récent) : **`127000 + looper`** Action Quantize (`act_q`) ·
**`127100 + i`** masque des actions en attente (bits : 1 reverse / pp, 2 pitch, 4 vitesse, 8 In / Out, 16 REC, 32 PLAY / STOP, 64 replace, 128 auto-rep,
256 multiply, 512 one-shot, 1024 auto, 2048 mute, 4096 dub A/D, 8192 link, 16384 warp, 32768 slicer, 65536 cloud, 131072 BR, 262144 full loop,
1048576 modulation) · **`127400 + looper*40`** anneau du journal Action Quantize (`Dripsody_aq_diag.txt`) · **`128000 + looper*3 + part`** compteur d'arrêt
EXCLU (s'arrêter à la fin de son cycle) · `126000 + (i*3+part)*4` fenêtre In / Largeur retenue (Launch) · `6090/6091` mode REC>DUB.
Commandes en plus : **25** arrêt armé (arg 1 = à la fin de SON cycle) · **26 / 29** départ armé lecture / overdub (arg N = quand le looper N s'est arrêté) ·
**54 / 55** pitch / vitesse suivant-précédent · **56 / 57** lecture / overdub depuis le début, immédiat · **58** REC d'un looper vide après l'arrêt d'un autre
(EXCLU). Paramètres : **73 Action Quantize** (slider 79 `act_q`, 0 = Instant). ExtState en plus : `nowundo_vl/launch`, `launch_go`, `excl_state`,
`sync_state`, `sel_kind`, `sel_in`, `group_inhibit_ml`, `tap_info` ; `NowUndo_Macros/p1o` (pads perso page 1), `opt`, `on`, `lit` ; réglages doublés par
`nowundo_persist.lua` dans `Data/NowUndo_Persist/`.

## Règles absolues (répétées par l'utilisateur)

- **In / Out / Width** : mode **Width** = In et Out aimantés (commande d'édition 5) ; mode **Out** = In et Out **autonomes** (1 = In, 2 = Out,
  3 = Width). Sans notion de mode (MIDI Learn, rushes, 8Waves poignées, web) = autonomes. Erreur du 24 nov. (tout en 5) à ne pas refaire.
- **L'utilisateur est toujours prioritaire** : ne jamais écraser un réglage fait à la main. **Sends aux 100 % manuels** (rien d'automatique).
- **One-Shot ne relance jamais la boucle**, seul Play le fait.
- **Porte d'Auto-Replace basique** (seuil Auto Thresh), pas de comparaison avec la boucle ni de plancher de bruit.
- **Aucun message qui interrompt le jeu** (live) : diagnostics dans des fichiers `Dripsody_*_diag.txt` (dossier de REAPER) ou le bandeau.
- Groupes : un looper groupé fait suivre son groupe (mêmes règles partout : Launchpad, web, MIDI Learn, Twister, rushes).

## Comportements attendus (principes dits par l'utilisateur : la RÉFÉRENCE, à relire avant de toucher au code concerné)

Méthode : partir du comportement normal ci-dessous, pas du code. Une règle dite pour un réglage / une action vaut pour toute la famille, sauf exception dite (ex. Link P/S jamais quantisé). Dire en 2-3 lignes le principe compris avant de coder ; ne poser une question que si deux lectures donnent des comportements vraiment différents.

**EXCLU / SUPER EXCLU** (12 déc.) : usage = on reste sur « la main » et on joue en **SUPER EXCLU** pour faire couplets / refrains ; **chaque looper est son propre maître** (en EXCLU : chaque groupe ; les loopers seuls se calent sur la synchro actuelle). **Un seul looper (SUPER) / groupe (EXCLU) joue à la fois ; l'horloge du looper ou du groupe EN ROUTE fait toujours foi** (jamais celle du looper visé, qui est à l'arrêt).
- **Tant que la longueur du looper qu'on quitte n'est pas définie (sa 1re boucle se construit) → basculement INSTANTANÉ** : il sort du REC et s'arrête, le nouveau démarre tout de suite ; **revenir sur un looper qui a déjà une boucle = instantané aussi**, et il **repart depuis son DÉBUT** (lecture ou overdub selon PLAY / REC).
- **Dès que la boucle est définie (horloge établie) sur le looper en route → il va jusqu'au bout de SON cycle**, il s'arrête, et le looper visé (vide en REC, ou avec boucle) démarre à ce moment-là. Exemple : 1 enregistré, passage en REC sur 2 → 1 finit sa boucle puis 2 démarre ; retour sur 1 pendant le 1er REC de 2 → instantané ; retour sur 2 quand 1 a une boucle → 1 finit son cycle puis 2 repart.
- 2e appui pendant l'attente = annule. **Song Parts : en stand-by, ne pas toucher.**

**ACTION QUANTIZE** : toute action de jeu sur un looper qui joue (états 2..6) est **retardée à la prochaine fraction / au prochain cycle** choisi, **en gardant la dernière valeur**, y compris la **modulation REAPER de tous les réglages continus** (LFO = valeur échantillonnée sur la grille). **Instantanés** : Instant (0), looper vide / arrêté / en REC, clear / undo / redo / restart / part / reset, **interrupteurs de mode (Link P/S)**, Scaler. Un 2e appui identique sur une bascule en attente l'annule. La file ne doit **jamais** rester bloquée (sinon tout part en instantané) : entrée coincée > 8 s = abandonnée. Voyants : seul le bouton de l'action en attente clignote.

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
- **Livraison** : commit + push sur `dripsody-dev4`, PUIS copier soi-même les fichiers modifiés dans son REAPER portable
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

## État au 13 déc. 2026 (fait, NON testé dans REAPER sauf mention)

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

- **Ajouté du 10 au 12 déc.** (détail : `docs/HISTORIQUE.md` « Journal du 9 au 11 déc. » + Journal récent ci-dessous) :
  - **Launchpad / pads perso** : page 1 personnalisable (échange à la souris, clic droit, sauvegardes nommées `Data/NowUndo_Layouts/`, annuler),
    pads `inN` / `lN` = vrais pads du haut, mode **Launch** retenu aussi sur le Twister (réglages, In / Out, effets), pads allumés d'après l'état réel.
  - **Rushes** : `sel` / `sel next`, `exclu` / `sexclu`, `launch`, `startsync`, `autosync`, `rtempo`, `tap`, `atempo`, `go t11`, `fxwet`, `pan`, `gain`,
    `parN`, `pitch next` / `speed next`, `sync` bascule, `cmix`, items vides de REAPER = rushes, listes `in1,2,3` / `aux1/4`.
  - **Dashboard** : miroir gfx `NowUndo_DashboardMirror.lua`, allumage automatique, mode AUTO, valeur au Clear, boutons L1..L8 / I1..I8, globaux
    (SYNC, EXCLU, LAUNCH, START SYNC...), reset par accord, double appui CLEAR.
  - **Blindage** : `nowundo_persist.lua` (double des ExtState / projet dans `Data/NowUndo_Persist/`, instantané du projet à l'enregistrement,
    `NowUndo_RestoreSettings.lua`), copies `.bak1..5` du modèle du Launchpad, sauvegardes du Scenario.
  - **Looper V3.27** : 1er REC compensé en pitch, **Action Quantize** complet (toutes les actions + modulation REAPER, voyants qui clignotent, journal
    de diagnostic), EXCLU / SUPER EXCLU refait (cycle du looper en route, horloge à 0 au retour, plus d'amorce). Nouvel effet `NU_Spectral`.
  - **Twister** : page 12 « ENTRÉE ». **Confirmé OK par l'utilisateur dans REAPER** : SUPER EXCLU (enchaînement, bascule, clock à 0).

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
- **10-12 déc., questions ouvertes (rien de confirmé dans REAPER sauf mention)** : (1) **Action Quantize** : blocage « après quelques actions » non
  reproduit, correctifs 83-88 ; si ça revient lire `Dripsody_aq_diag.txt` ; (2) page 1 : disparitions / permutations de pads (cause non trouvée, lire
  `Dripsody_swap_diag.txt`, `Data/NowUndo_Layouts/auto_*.txt`) ; (3) bascule SYNC du Dashboard (`Dripsody_sync_diag.txt`) ; (4) `pan` (`Dripsody_pan_diag.txt`) ;
  (5) `rec, rec off *2` sort à 3 cycles ? (hypothèse 9 déc. (13), non confirmée) ; (6) EXCLU : un recalage du looper qui repart ? (`Dripsody_excl_diag.txt`) ;
  (7) Twister page 12, mode Launch sur le Twister, `go t11`, items vides en rushes, `NU_Spectral` : à essayer ; (8) **Song Parts : en stand-by, ne pas toucher**.

## Journal récent (ajouter ici, quelques lignes par tâche)

- **9 au 11 déc.** : journal détaillé (≈ 120 entrées : pads perso, rushes, Dashboard, miroir, blindage, Launch, Action Quantize...) déplacé dans
  `docs/HISTORIQUE.md` (« Journal du 9 au 11 déc. ») ; résumé dans « État » ci-dessus.
- **13 déc.** : ménage de ce fichier (journal archivé, entrées 90-96 remises dans le journal, protocoles complétés, « En attente » mis à jour). Aucun code touché.

- **12 déc. (87)** : **Action Quantize : la MODULATION de REAPER (LFO, side-chain, enveloppe, souris sur le slider) est maintenant quantisée** pour **Pitch (slider 2) et Speed (slider 1)** (retour utilisateur : « un LFO sur mon paramètre n'est pas quantisé »). Au début de `@block`, une valeur posée par REAPER (écart avec `pitch_seen` / `speed_seen`) est mise en file (`qa_push(2, ...)`, dernière valeur gagne) et le slider est remis à la valeur tenue ; elle part à la fraction / au cycle comme un knob (un LFO = valeur échantillonnée sur la grille). Instant / looper vide ou en REC : inchangé. **Limites** : seulement Pitch et Speed (In / Out, Cloud, mix, etc. restent directs) ; un geste à la main sur ces sliders dans REAPER est aussi quantisé ; si REAPER réécrit la base du LFO quand le JSFX remet le slider, à vérifier. Banc `tactq.py` n° 15. JSFX : rouvrir le projet. Au banc seulement.
- **12 déc. (88)** : **Action Quantize : la modulation de REAPER est quantisée pour TOUS les réglages continus** (retour utilisateur : « la modulation doit être quantisée à tous les paramètres ») : mix, grain, fade, feedback, dégradation, stéréo, out vol, Cloud (densité, chaos, étalement, mix, pos, LFO, taille, diffuse), spreads, Density, BR / Slicer dry-wet, warp force, slice density, en plus de Pitch / Speed (87). Au début de `@block`, toute valeur de slider posée par REAPER (écart avec la valeur tenue `qa_sv[n]`) est mise en file (`qa_push(3, ...)`, dernière valeur gagne, un LFO = échantillonné sur la grille), le slider est remis à la valeur tenue, et `qa_pop` applique `qa_slset` à l'échéance (pas de boîte gmem). Masque des voyants : bit 1048576 (aucun voyant du Launchpad : pas de faux clignotement REC/DUB). **Pas inclus** : interrupteurs (reverse, link, cloud on/off, freeze, warp on/off, BR on/off) et In / Out (chemin du module de modulation) ; réglages à effet de bord dans `@slider` (Pos %, Slice Decay, détection). Un geste souris sur ces sliders dans REAPER est aussi quantisé. À vérifier dans REAPER : que REAPER garde la base du LFO quand le JSFX remet le slider. Banc `tactq.py` n° 16.
- **12 déc. (89)** : **EXCLU / SUPER EXCLU : retour sur un looper ARRÊTÉ qui « repartait n'importe où »** (retour utilisateur : 1 en REC, je passe sur 2 et j'enregistre, 1 sort du REC et s'arrête ; je reviens sur 1 et lance PLAY / REC : 2 sort du REC et s'arrête, 1 doit repartir **depuis le début**). Cause : quand rien ne joue (cas immédiat) le play / rec normal reprenait EN PHASE avec l'horloge (au banc : pos 12288 au lieu de ~0). Nouvelles commandes JSFX **56** (lecture) et **57** (overdub) depuis le début (`x_arm` 2 / 3 + `x_force` : même chemin que les départs armés 26 / 29, sans attendre le synchro point) ; Launchpad (`VL.excl_before_rec`, `start_from_top`, build `12dec-excltop`) les envoie dans les deux cas « immédiats » (aucun autre en lecture / synchro absente) pour un looper arrêté avec boucle. Banc `tactq.py` n° 17, `texcl_prevstop.lua` (56 / 57). JSFX : rouvrir le projet ; Launchpad : relancer. Au banc seulement (retour en phase avec le maître du groupe qui joue : voie armée inchangée).

- **12 déc. (90)** : **EXCLU / SUPER EXCLU : la bascule se fait sur le cycle du looper EN ROUTE** (retour utilisateur : en passant de l'un à l'autre avec du contenu, le cycle pris n'était pas le bon ; principe dit : « chacun est son propre maître, c'est toujours l'horloge du looper ou du groupe en route qui fait foi » ; en EXCLU c'est pareil par groupe). Cause : chaque looper choisissait son moment commun sur le MAÎTRE de synchro (`x_select_mode`) ; le looper qu'on quittait, non maître, s'arrêtait donc à la fin du cycle du maître. JSFX : **cmd 25 + arg 1** = s'arrêter à la fin de SON cycle (`x_own`, compteur d'arrêt publié en gmem **`128000 + looper*3 + part`**) ; **cmd 26 / 29 + arg N** = partir (depuis le début, lecture / overdub) quand le looper N s'est arrêté (`x_follow`, `x_src`) ; sans arg = ancien comportement (maître). Launchpad (`LPF.excl_arm_switch`, build `12dec-exclown`) : loopers AVEC boucle = voie « propre cycle » (looper en route = `running[1]`) ; looper VIDE (REC armé) inchangé (synchro maître). Banc `tactq.py` n° 18, `texcl_prevstop.lua`. JSFX : rouvrir le projet ; Launchpad : relancer. Au banc seulement.
- **12 déc. (91)** : EXCLU / SUPER EXCLU, **looper VIDE aussi** : REC armé sur un looper vide pendant qu'un autre joue = **cmd 58** (arg = looper en route) : le nouveau part quand l'autre s'arrête à la fin de SON cycle (avant : moment du maître). Launchpad build `12dec-exclown2`. Banc `tactq.py` n° 19. **Les Song Parts d'un looper sont EN STAND-BY : on n'y touche pas** (l'utilisateur ne s'en sert pas en multi-loopers).
- **12 déc. (92)** : EXCLU / SUPER EXCLU : **le looper qui repart doit rester en continu, sans se recaler** (retour utilisateur : « l'horloge interne n'est pas réinitialisée, à un moment il se recale »). Le départ (armé 26 / 29, immédiat 56 / 57) remet déjà `part_sp`, `clk_cyc`, `master_pos` à 0 et saute au début. **Cause probable (non confirmée dans REAPER)** : après un départ IMMÉDIAT (retour sur un looper arrêté pendant le 1er REC de l'autre), la synchro n'était jamais reverrouillée sur lui (seul le départ armé le faisait, phase `switch`) : il restait esclave de l'ancien maître et se re-calait sur son horloge. Maintenant `start_from_top` pose un travail `lockstart` (pas annulable par un appui, abandon après 5 s) qui **verrouille la synchro sur le looper dès qu'il joue** (chacun son propre maître). Launchpad build `12dec-exclown3`. Si ça se recale encore : lire `Dripsody_excl_diag.txt` et dire à quel moment (combien de cycles après). Banc `texcl_prevstop.lua`. Au banc seulement.
- **12 déc. (93)** : **EXCLU : la clock ne repartait PAS à 0 au retour sur un looper (cause trouvée, reproduite au banc)**. Le départ (armé 26 / 29 / 58, immédiat 56 / 57) remettait `master_pos = 0`, mais l'horloge VIVANTE est **`master_pos1` / `2` / `3` (par part)**, recopiée dans `master_pos` à CHAQUE échantillon : la remise à zéro était écrasée tout de suite (donc ni l'affichage « Clock % », ni la phase publiée comme maître, ni la synchro ne repartaient de 0 : le looper se recalait sur l'ancienne phase). Maintenant `master_posN` et `clk_cycN` de la part active sont aussi remis à 0 dans le bloc `xarm` (même bug depuis le (68) du 10 déc.). **Piège à retenir : toute remise à zéro d'horloge = `master_pos` ET `master_posN` / `clk_cycN`.** Banc `tactq.py` n° 20 (l'ancien JSFX échoue, le nouveau passe). JSFX : rouvrir le projet. **Confirmé par l'utilisateur dans REAPER : « ça marche parfaitement » (SUPER EXCLU : enchaînement, bascule sur le cycle du looper en route, clock à 0 au retour).**
- **12 déc. (94)** : EXCLU : **plus d'amorce du looper qui s'arrête** (retour utilisateur : on entend le début de la boucle avant la coupure). Cause : l'arrêt sur son propre cycle n'était déclenché qu'APRÈS le bouclage (détection au bloc suivant) : jusqu'à un bloc du début de boucle était joué. Maintenant le bloc qui contient la fin du cycle est coupé avant le bouclage (marge = un bloc à la vitesse de lecture ; le looper suivant part au même instant, donc sans trou). Banc `tactq.py` n° 21 (l'ancien JSFX reboucle avant de s'arrêter, le nouveau non). JSFX : rouvrir le projet. Au banc seulement.
- **12 déc. (95)** : journal Action Quantize (`Dripsody_aq_diag.txt`) : **écriture en ajout seulement** (avant : relecture + réécriture complète du fichier à chaque événement, sur disque lent, au rythme d'un LFO = risque de blocage du script). Raccourci à 200 lignes tous les 50 ajouts. Coût CPU du JSFX mesuré identique à celui du matin (`tcpu.py`). Relancer le Launchpad. (Le découplage LFO/Action Quantize du JSFX reste en cours, non livré.)
- **12 déc. (96)** : **Twister page 12 « ENTRÉE »** (s'ouvre quand on choisit une entrée, sauf pages verrouillées, comme la page 9 pour un looper ; rush `go t12`). Ligne 1 : Gain (push = 0 dB, −60..+12 dB) | Pan (push = centre, aimant au centre) | vide | Dry/Wet global des 4 effets (impose la même valeur aux 4, push = 0). Ligne 2 : les 4 effets, knob = dry/wet individuel (paramètre `:wet` du container, écrit directement), push = effet on/off (commande `fxin_k_slot_tog` du Launchpad). Ligne 3 : Mute (`inmute_k_tog`) | MIDI/Audio (`inmode_k_tog`) | vide | Instrument (`inst_k` = l'ouvre). Ligne 4 : 4 réglages « touchés » dans l'instrument : les 4 derniers réglages touchés (GetLastTouchedFX) sur la piste de l'entrée, hors effets des 4 slots ; le plus ancien sort ; mémorisés par entrée avec le projet (ProjExtState `NowUndo_TwIn`). Code : `CU.p12_*` (twisterinoutreset.lua), `VL.tw_follow_sel(12)` dans `VL.select_input`. Banc `tools/ttw_in.lua` (23 contrôles). Relancer le Twister ET le Launchpad. Au banc seulement.
- **12 déc. (97)** : **FOCUS du Twister** (verrou total : page ET cible). Rush `go focus` (bascule), `go focus on`, `go focus off` (+ `go t12` accepté). Au « on », le Twister se fige sur le looper (ou l'entrée) choisi à cet instant (ExtState `nowundo_vl/tw_focus` = `l4` / `i2`) : choisir un autre looper / une autre entrée ne change ni sa page ni sa cible (`sel_looper()` et `CU.in_sel()` du Twister lisent le focus ; `VL.tw_locked()` est vrai en focus, donc plus aucun changement de page automatique ; les rappels manuels de page restent possibles et gardent la cible figée). Fin du focus : le Twister suit à nouveau la sélection. L'en-tête affiche `FOCUS L4` / `FOCUS IN2`. Banc `tools/ttw_in.lua` (partie focus). Relancer Twister + Launchpad + scénario/rushes (NowUndo_Scenario.lua). Au banc seulement.
- **12 déc. (98)** : **Action Quantize : la modulation (LFO) ne déplace plus la base du LFO**. Les 26 réglages continus quantisables sont découplés : `sliderN:nom_m=` (le slider reste la valeur que REAPER module) et la variable moteur (`pitch`, `speed`, `mix`…) est une copie indépendante ; le JSFX ne réécrit JAMAIS le slider sauf si le moteur a changé lui-même (script / rush), donc REAPER ne prend plus l'écriture comme nouvelle base. Détection d'un changement de slider = `qa_sl[N]` ; `qa_ext` = mise en file (kind 3) ou application immédiate ; `qa_slset` applique au boundary sans toucher au slider. Bancs : `tactq.py` n° 15-16 réécrits (TOUT OK complet), `tpstep`, `tpitchscale`, `tscale` (patch `qa_m` ajouté à `bench.py` / `tpstep.py` / `tscale.py`) ; `tstretch2`, `tcloud3`, `tgrain`, `tvoice`, `tstretch_q` identiques à l'ancien JSFX. **JSFX : copier dans Effects/NowUndo/aNowUndo_V3.6 et ROUVRIR le projet** ; à vérifier dans REAPER : la base du LFO ne bouge plus à chaque exécution (risque : sliders désormais distincts des variables moteur ; la sauvegarde des presets lit les sliders).
- **12 déc. (99)** : **retour automatique du Twister vers la page de la sélection** : si une ENTRÉE est choisie, le retour va à la page 12 (Entrée), sinon à la page 9 (Looper). Concerne : plus aucun effet actif (`VL.fx_nav`), retour de la page Modulation (`twpage_10t/back`, bouton « Retour », repli du Twister), fermeture de l'éditeur d'effet (page mémorisée 9 ou 12 remplacée par celle de la sélection du moment). Code : `VL.tw_home()` / `VL.tw_back_page()`. Relancer Twister + Launchpad. Au banc seulement.
- **12 déc. (100)** : bouton **FOCUS** dans la fenêtre du Twister, sous VERROU (même effet que le rush `go focus`; orange = actif, affiche `FOCUS L4` / `FOCUS IN2`). Passe par le Launchpad (`twfocus_tog`) s'il tourne, sinon écrit `tw_focus` directement. La zone d'en-tête est 12 px plus haute (grille décalée, fenêtre un peu plus haute : `h / 332`). Relancer le Twister. Au banc seulement.


## Outils de test (`tools/`)

- Vérifs rapides : `eelcomment.py`, `eelorder.py` (JSFX), `lualoc.py`, `luabal.py`, **`luastr.py`** (Lua : chaîne coupée par un vrai retour à la ligne).
- **Piège Bash ici** : dans un heredoc, `\n` d'un script Python peut devenir un vrai retour à la ligne → toujours passer `luastr.py` après une modif Lua (bug du 6 déc., `ck2`).
- JSFX au banc : `eel2py.py` + `bench.py` traduisent le JSFX en Python ; scripts `t*.py` (copier le JSFX en `v327.jsfx` dans `tools/`,
  puis `cd tools && python3 tXXX.py . v327.jsfx …`). `tprof.py` / `tpeak.py` = coût par échantillon / par bloc.
- Lua : `pip install lupa` → `python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='<script>'; l.execute(open('tools/tXXX.lua').read())"`
  (faux `reaper` ; Launchpad avec `VL_TEST = true`, 8Waves avec `W8_TEST`).
- Web : Playwright (`node tools/*.js`, `reaper_main.js` simule le `main.js` de REAPER).
