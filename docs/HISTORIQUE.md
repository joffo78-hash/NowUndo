> **Archive** : ancien `CLAUDE.md` (16 nov. → 2 déc. 2026), gardé tel quel. Le résumé à jour est dans `CLAUDE.md` à la racine.
> Certaines infos ici ont été remplacées plus tard dans le même fichier (lire la section la plus récente sur un sujet).

# Dripsody (ex-NowUndo) — mémoire de projet pour Claude

**Renommage du 24 nov. 2026 : le logiciel s'appelle maintenant « Dripsody ».** Seuls les textes **affichés** changent (titres de fenêtres, boîtes
de message, en-tête du looper, `desc:` des JSFX, titre de la page web, @description / @about ReaPack, nom du dépôt ReaPack). Les identifiants
internes gardent « NowUndo » / « nowundo » (ExtState, gmem `nowundo_sync`, dossiers `Data/NowUndo_*`, **noms de fichiers**, préfixe `NU_`) : ne
les renommer que sur demande (les noms de fichiers apparaissent dans la liste des actions de REAPER). Détection du looper par nom d'effet :
`fx_patterns` contient maintenant `dripsody` en plus de `nowundo`.

Looper 8 instances synchronisées pour **REAPER** : un JSFX (le moteur audio) + des scripts Lua (Launchpad,
Twister, MIDI Learn, 8 Looper Panel, Scenario, ponts web) + une télécommande web (`NowUndo.html`).
L'utilisateur est francophone (tutoiement), musicien, teste tout lui-même dans REAPER (Windows, buffer 128).

## Où est quoi

- Dépôt : `joffo78-hash/NowUndo`, branche de travail **`nowundo-v3.27`** (créée le 21 nov. 2026 depuis `nowundo-v3.26`, qui contient
  tout le travail jusqu'au 21 nov. ; `nowundo-v3.26` venait de `ccr-12a0f3a9-86p9ey`, travail jusqu'au 16 nov.).
- `NowUndo/NowUndo_V3.27.jsfx` : **version courante du JSFX** = V3.26 + dub brut A / D (fait par l'utilisateur) + bouton Mute
  (3.19 → 3.26 gardées pour l'historique). `NowUndo/NowUndo_V3.26.jsfx` : Faite à partir du
  fichier que l'utilisateur avait chargé dans REAPER (une V3.25 sans `slc_move`, remis ensuite : V3.26 = V3.25 + détection).
- `NowUndo/NU_DropCapture.jsfx` : capture du drop (posée temporairement par le Launchpad en bout de chaîne de la piste du looper cible).
- `NowUndo/Scripts/V3.21/` : tous les scripts courants (le nom du dossier est historique) :
  | Fichier | Rôle |
  |---|---|
  | `virtuallaunchpad_main.lua` | Launchpad (Mini MK3 + fenêtre virtuelle + serveur de la page web). Cœur de la logique : pages, groupes, routing, FX, macros/rushes, Ctrl/HOLD. **Page 4 = sous-pages de rushes a..z seulement** (V3.27, couches `rp1`..`rp26`). |
  | `Virtual_Launchpad_secondary.lua` | Miroir (3 pages non affichées), charge `virtuallaunchpad_main.lua` en `mirror_mode`. |
  | `twisterinoutreset.lua` | Midi Fighter Twister v3.5 (8 pages, page 7 Custom, page 8 Display, sélection d'effet FX Router). |
  | `nowundo_midi_learn.lua` | MIDI Learn v2.8 + raccourcis clavier (js_ReaScriptAPI), cumul clavier/MIDI, double appui. Écoute aussi le **MIDI des rushes** (table `RL`, V3.27). |
  | `NowUndo_8Looper_Panel.lua` | **OBSOLÈTE (24 nov.)** : ancien panneau 8 loopers. L'import de fichiers audio a été porté dans **8Waves** (voir `IMP` dans `NowUndo_8Waves.lua`). Gardé dans le dépôt, ne plus le modifier. |
  | `NowUndo_8Waves.lua` | Variante du 8 Panel : les 8 formes d'onde empilées, pleine largeur, affichage seul (couleurs d'état, Cloud + zone des grains, Slicer + slices, sync point, In/Out, tête, fond de la forme d'onde teinté de la couleur du looper (arrêt, et un peu plus sombre en lecture : plus de noir), cadre + fond teinté de la sélection / du groupe autour de la zone In/Out seulement, parties hors In/Out grisées ; étiquette : L n (partie seulement si ≠ MAIN) + sources entre parenthèses + état + REVERSE / SLICE / CLOUD + SP (speed ≠ 1) / PS (pitch ≠ 0) (« FX n » retiré le 27 nov. : colonne FX d'insert) ; M / S / F tout à droite ; VU vertical d'entrée à gauche (`+172`) et de sortie à droite (`+173`) ; état MUTE (`+199`) ; saturation de **tout le cadre** = Out Vol (`+22`) : 0 dB couleur pleine → -40 dB noir et blanc, courbe ^1.5, gris un peu assombri, textes / tête gardent une luminosité ≥ 0,8 ; Mute = noir et blanc ; VU d'entrée et cadre de groupe restent en couleur). Pas de paramètres, sources ni boutons ; **interactif depuis le 21 nov.** (voir « 8Waves interactif ») ; **import de fichiers audio depuis le 24 nov.** (voir ci-dessous). Fenêtre `NowUndo_8Waves`. |
  | `NowUndo_Scenario.lua` | Séquenceur de scénarios + **Rushes** (ex « macros ») : éditeur, assistant, palette ; V3.27 : cibles dans les rushes, sous-pages de la page 4 (+ PAGE / NOM / SUPPR), MIDI par rush, modèle de démarrage. |
  | `NowUndo_Twister_Web.lua` | Pont gmem ↔ ExtState pour l'onglet Twister In/Out et l'onglet **Loopers** du web. |
  | `NowUndo_Latency.lua` | Réglage global de la compensation de latence (V3.23). |
  | `NowUndo_VirtualPedalBoard.lua` | Pédalier virtuel (G-Board / FCB1010 / M-Vave). Deux réglages **séparés** : **LEARN PÉDALE** (clic sur un switch → appui sur la vraie pédale = son MIDI) et **ACTION** (clic sur un switch ou appui sur sa pédale → clic sur un pad du Launchpad / knob du Twister via `NowUndo_Pedal/capture`, ou clic droit > liste) ; Échap = annuler. Témoin MIDI en bas (dernier message reçu + ce qu'il déclenche), le switch s'allume à chaque appui. Modes Gate / Toggle / Absolu, cible = sélection ou looper n. Actions Launchpad (Exclu, Sync, Drop, sélection) via `NowUndo_Pedal/lp_cmd`. V3.25 : + Mute, + Drop. |
  | (Auto-Tempo) | Script `nowundoautotempoembeded.lua` **supprimé** (retiré de `__startup.lua`) : AUTO-TEMPO fusionné dans le **MSV3** (`NowUndo/master_synchro` : AUTO-SYNC gmem 95, réglage des temps Auto / 1-2-4 mesures / menu, slider10 `at_force`, publie **917** tempo voulu, **918** temps, **919** compteur des temps forcés) + le **Launchpad** (`VL.autotempo_tick` dans `VL.render` : maître MAIN → `SetCurrentBPM`, `VL.align_reaper`, PLAY si arrêté ; Unlock → STOP). L'ancien script réécrivait aussi la synchro Host (en concurrence avec le MSV3, piste possible du « saut à chaque mesure » du 20 nov.). Le MSV3 est le **seul maître de la synchro** (Host, grille de sortie 99, Start Sync 94, Re-phase 93/92). Tests `tools/tmsv3.py`, `tools/tlp_autotempo.lua`. |
  | `NowUndo.html` | Télécommande web v4.0 (onglets Launchpad / Twister / Loopers), à copier dans `reaper_www_root`. |
  | `virtual_launchpad_web.lua` | **Obsolète, ne pas lancer** (doublon qui volait les commandes web). |
- `NowUndo/Scripts/V3.21/FX_Router_v2.lua` (ReaImGui, v2.11 : `ImGui_End` seulement si `Begin` renvoie visible ; clic droit = Docker / Détacher, docker mémorisé `FXRouter/dock`) : choix de l'effet de chaque container (lib JSFX `Effects/MonRig`, 4 containers par piste, source suivie depuis `nowundo_vl/fx_source`). **Il ne bypasse jamais les containers** : l'activation des slots est faite par le Launchpad (`VL.apply_fx`).
- `tools/` : outils de test (voir plus bas).

## Protocoles (à respecter)

**gmem `nowundo_sync`** : bloc par looper/part = `1000 + i*600 + part*200` (i = 0..7, part = 0..2).
`+2` état (0 stop, 1 rec, 2 play, 3 dub, 4 replace, 5 auto-rep, 6 multiply, 7 attente, 8 sync) · `+42` part active ·
`+44/+45/+46` loop start / width / length · `+47` pos % · `+48` **commande** · `+49` argument ·
`+50..149` forme d'onde · `+155` BPM estimé · `+160..162` édition In/Out/Width · `+172/+173` VU in/out ·
`+156/+157/+158` warp (état / grille / force) · `+159` mode d'overdub (V3.27 : 0 = A compensé, 1 = D brut, lecture seule) · `+178/+179` zone des grains du Cloud en % (V3.26) · `+180` id de paramètre à écrire, `+181` valeur (V3.25 : 2 boîtes de plus `+195/+196` et `+197/+198`) · `+19` feedback · `+20` dégradation · `+21` stéréo · `+22` out vol ·
`+182..184` sync point / ref / len du maître. **Le bloc de 200 et les 60 paramètres (`110000 + (i*3+part)*60`) sont pleins** : publication supplémentaire V3.27 en `112000 + (i*3+part)*20` (+0 = lissage du LFO Random du Cloud). Global : `0..24` Master Sync par part (`[o]==1` maître looper, `==2` Host,
`[o+2]` longueur, `[o+3]` position), `100+i` vivant, `130+i` heartbeat, `950/951` heure de l'appui + adresse cible (V3.22), `95` AUTO-SYNC, `917/918/919` Auto-Tempo, `921` battement du MSV3 (tempo voulu / temps / compteur, publiés par le MSV3),
`955/956/957` latence auto (samples) / décalage ms / 2 = coupée (V3.23), `LD_BASE=1000000` import de fichiers
(sert aussi d'enregistrement au drop), **drop de groupe (V3.25)** : `300 + k*10` accusé du looper k (+0 jeton, +1 horloge
du passage, +5 durée entendue), `380` signal final (jeton+0.5 bascule / +0.75 abandon), `381` cible, `393` départ capture,
`394` fin capture, `395` gain (1/volume piste cible), `396` latence PDC. **Tableau de bord (Launchpad)** : `6000+i` groupe, `6010+i` / `6020+i` masques des sources, `6030+i` masque des slots FX actifs du looper i (V3.26), `6040+n` masque des slots FX actifs de l'entrée n (V3.27). `6050+n` = 1 si l'entrée n est sortie du parent (« in mute », V3.27). `6060` masque de la sélection, `6061` heure (clavier MIDI, V3.27). **Nouveau REC (V3.25)** : `398` heure, `399` id.

**Commandes JSFX (+48)** : 1 rec/dub, 2 clear, 3 stop/play, 4 reverse, 5 ping-pong, 6 slicer, 7 cloud, 8 link,
9 replace, 10 auto-replace, 11 clear full, 12 part, 13 multiply, 14 undo, 15 redo, 16 restart, 17 re-rec, 18 one-shot,
19 auto, 20 speed step, 21 pitch step, 22 full loop, 23 quantise, 24 reset, 30 exclu, 31/32 import (copie / requête longueur), 33 beat repeat,
34/35/36 drop (horloge du passage sur la cible / source en attente d'effacement / copie de l'enregistrement ; arg = jeton),
37 mute (arg 0 bascule / 1 on / 2 off ; état publié en `+199`), 38 warp, **39 dub A / D** (V3.27 : arg 0 bascule / 1 = D / 2 = A),
**41 copie du preset Slicer** (29 nov. : arg = looper source ; échange en gmem `116000 + (src-1)·1000`, `+998` réponse, `+999` demande ; plus utilisée par les scripts),
**42 COPIER / 43 COLLER le preset Slicer** (30 nov. : presse-papiers gmem `125000..125539`, `125997` preset, `125998` looper source, `125999` jeton ; ATTENTION la zone 116000..123999 = zones de la cmd 41 par looper).
**Paramètres (+180)** : 3 speed, 4 pitch, 5 mix, 7 fade, 19 fdbk, 20 dégradation, 21 stéréo, 22 out vol, 26-28/35/36/38-41 cloud,
29/30 rec density, 59 loop quant, 60 BR mix, 61 slicer mix, 62-64 cloud v2, 65/66 warp grille / force, **67 dub A (0) / D (1)** (V3.27), **68 lissage du LFO Random** (V3.27, slider69 ; **69 pitch absolu**, **70 gamme du Scaler** ; 39 forme du LFO = 0..3, 3 = Random).

**ExtState** : `nowundo_vl` (état partagé du Launchpad : `state` + `rev`, `web_cmd`/`web_ack`, `web_frame/labels/meta`,
`fx_source`, `fx_slot`, `sel_looper`, `fighter_page`, `active_page`) · `NowUndo_VLcmd/q` (file de commandes externes vers le
Launchpad : lignes `nom\ttemps`, ex. `fxg_<looper>_<slot>_tog`, `fx_…`, `fxin_…`, `preset_…`, `sync_on`, `rec_dub_toggle`, `drop_group`, V3.27 : `grp_<l>_<g>`, `grpoff_<l>_<g>`, `lppage_<n>`, `p4page_<k>`, `twpage_<n>`) ·
`nowundo_tw` (Twister + web : `tw_*`, `lv_fast`, `lv_wave`, `web_cmd`) · `NowUndo_MIDILearn` (maps, `custom`, `maps_kbd`,
`kbd_intercept`) · `NowUndo_Scn` (`mcr` déclenchements de rushes `id\tcibles\ttemps\ton|off`, `alive`, `typing`) ·
`NowUndo_Macros` (rushes partagés : `set` = lignes `M` rushes, `L case id` (case = (page-1)*64 + 1..64), `P n nom` sous-pages (V3.27) ; `rev`, `on`, `pend`) · `NowUndo_Latency` (`on`, `offset_ms`) · `NowUndo_Clock/align`.

**Web Launchpad** : commandes numérotées `@sid;#n:cmd;…` + accusé `web_ack` (repli automatique sur l'ancien format si
pas d'accusé). Commandes : `P/R/D,row,col`, `H,0|1`, `L,layer`, `PAGE,n`, `SEL,i`, `ACT,i,action`. La page web a **sa
propre page Launchpad** (`VL.web_with_page`).

## Règles de code (pièges déjà rencontrés)

- **RÈGLE ABSOLUE In / Out / Width (l'utilisateur l'a répétée ~20 fois, ne JAMAIS la changer)** :
  **mode Width actif = In et Out AIMANTÉS** : Width règle l'écart, In DÉCALE la fenêtre et l'écart ne bouge pas
  (commande d'édition **5**, In borné à longueur − width). **Mode Out (Width pas actif) = In et Out COMPLÈTEMENT
  AUTONOMES** : In bouge seul, Out reste (commande **1**) ; Out bouge seul (commande **2**). Le mode : JSFX `loop_edit_mode`
  (+ Beat Repeat = aimanté) ; Twister `tw_mode_io[looper]` (page 1, et **pages 7 / 9 suivent le même mode** : le push Out
  de la page 9 bascule `tw_mode_io` du looper sélectionné). Sans notion de mode (MIDI Learn, Launchpad `loop_in_step`,
  8Waves poignée In, web, rushes `in`) = autonomes (commande 1) ; glisser le milieu de la fenêtre (8Waves) = commande 5.
  **30 nov. : le mode du Twister est partagé en gmem `6070 + L`** (1 = Width ; `CU.io_mode_sync` le publie et reprend un changement externe) :
  le **Dashboard** le suit (In = commande 5, knob Out = largeur / commande 3, libellé « Width », drapeau 128 de `db_vals` ; BR actif = aimanté aussi)
  et a un bouton **OUT / WIDTH** (`io_mode`) qui bascule ce mode. MIDI Learn / rushes / 8Waves : toujours autonomes.
  **Erreur du 24 nov. à ne pas refaire** : tout passer en commande 5 « partout » (même en mode Out) → annulé le jour même.

- **Lua : 200 variables locales max au niveau principal.** `virtuallaunchpad_main.lua` ≈ 143 (fonctions rangées dans
  `VL.*`, `LPF.*`), `NowUndo_Scenario.lua` ≈ 193 (**presque plein** : ranger le neuf dans la table `ED` ou `H._xxx`),
  `twisterinoutreset.lua` ≈ 172. Vérifier avec `python3 tools/lualoc.py <fichier>` après chaque modif.
- Lua : une `local function` n'est visible qu'après sa déclaration ; pour un appel « en avant », passer par un champ de table.
- **EEL2 : pas d'écriture scientifique** (`1e12` = erreur de syntaxe dans REAPER, arrivé le 30 nov. ; le banc Python l'accepte) : écrire `1000000000000`.
- **EEL2 (JSFX) : `min()` / `max()` prennent exactement 2 arguments** (erreur de compilation sinon ; le traducteur Python
  ne le détecte pas). Mettre des parenthèses autour des branches d'un `? :` qui contiennent des affectations.
- `CU_KNOBS` / `CU_BTNS` / `CU_FAM_NAME` doivent rester **identiques** dans `nowundo_midi_learn.lua` et `twisterinoutreset.lua`.
- Dans le Scenario, la table `H` contient les mots de la syntaxe : `split_key` n'accepte que les entrées de type fonction.
- Ne jamais renommer les identifiants internes (ExtState, dossiers, formats) : seulement les textes affichés.
- Un seul script Launchpad doit tourner (deux = page web qui « vacille », effets qui se battent) : **verrou d'instance** (`nowundo_vl/lp_hb`) ; le FX Router aussi (`FXRouter/hb`). Le miroir (`Virtual_Launchpad_secondary`) n'écrit jamais sur les pistes (`apply_fx` / `apply_routing` sortent en `mirror_mode` ou `VL_TEST`). `virtual_launchpad_web.lua` s'arrête tout seul (obsolète).
- Livraison : commit + push sur la branche, puis envoyer les fichiers modifiés à l'utilisateur (il les copie à la main
  dans REAPER ; `NowUndo.html` va dans `reaper_www_root`). Dire clairement ce qui n'a pas pu être testé dans REAPER.

## Préférences de l'utilisateur

- **Jamais de réglage « +1 par clic »** quand il y a beaucoup de valeurs (ex. piste 1 → 30) : un **menu** (gfx.showmenu)
  ou un champ. Pas de boutons géants : hiérarchie claire (actions principales près de ce qu'elles touchent, le reste en
  groupes titrés, tous les boutons de taille normale).

- Répondre en français, simplement, sans jargon inutile ; il teste et revient avec des captures.
- Machines de test : PC fixe (Antelope Discrete 4, buffer 128) **et** portable avec la carte **Realtek + ASIO4ALL** (exprès,
  « pires conditions ») : latence annoncée par ASIO4ALL peu fiable → régler LAT / `NowUndo_Latency` à la main.
- **Proposer des alternatives quand son idée n'est pas optimale** (demandé explicitement), avec une recommandation.
- Il veut garder la cohérence entre Launchpad, web, MIDI Learn, Twister (même logique partout : groupes, double appui…).
- Il n'aime pas les ergonomies « à l'envers » (ex. choisir OFF avant l'action) ni l'absence de Retour arrière.

## RÉSUMÉ DE LA SESSION DU 21 NOV. (point de départ de la prochaine discussion)

Tout est poussé sur `nowundo-v3.27`, **rien n'a été testé dans REAPER** (bancs Python / mocks Lua seulement) : demander
d'abord ses retours à l'utilisateur. Détails dans les sections datées du 21 nov. plus bas.
1. **Synchro / tempo** : le **MSV3** (`NowUndo/master_synchro`) est le **seul** maître de la synchro (Host, grille de
   sortie, Start Sync, Re-phase). **Auto-Tempo fusionné** : le MSV3 choisit les temps (AUTO / 4 / 8 / 16 / menu) et publie
   le tempo (gmem 917-919), le **Launchpad** l'applique (`VL.autotempo_tick` : tempo, curseur calé, PLAY ; Unlock → STOP).
   Script `nowundoautotempoembeded.lua` **supprimé** et retiré de `__startup.lua` (il réécrivait aussi la synchro Host en
   concurrence avec le MSV3 : piste possible du « saut à chaque mesure » du 20 nov., à confirmer). Sliders natifs du MSV3
   **cachés** ; mesures Host et tolérance Re-phase en **menus** dans son interface (fenêtre 330 × 390). `opensync.lua` =
   simple raccourci qui ouvre la fenêtre du MSV3 (1er effet piste 10), facultatif.
   **En attente de réponse** : MSV3 dockable → (1) docker la chaîne d'effets de la piste 10 (natif, recommandé d'abord) ou
   (2) script « NowUndo Sync » dockable qui reprend son interface (remplacerait `opensync.lua`).
2. **FX Router v2.11** : clic droit = Docker / Détacher, docker retenu ; `ImGui_End` seulement si visible (corrige
   « End() too many times »).
3. **Rushes** : liste en pages, rushes d'usine en ROM et ordonnés, **FILTRE** par page du Launchpad / par cible (ciblés,
   all, non ciblés), clic sur « LP c1.3 » = affiche la sous-page sur le Launchpad, `*` / `*1/4` / `*2` quantisés sur le
   cycle du looper, palette « Cible », toggle `a` = interrupteur A / D, clic droit sur un pad vide de la page 4 = nouveau
   rush. **Scenario + Rushes fusionnés** (scénario à gauche = liste de rushes avec GO / BACK, rushes à droite).
4. **Drop** : DROP ON / OFF qui garde **tout** depuis ON, drop **solo**, drop fidèle en Slicer.
5. **8Waves** : gris sur tout le cadre selon Out Vol, fond teinté, **interactif** (sélection, tap de statut, Ctrl + clic
   groupe, flèches, In / Out et grains à la souris).
6. **JSFX V3.27** : ping-pong qui restait en reverse corrigé ; LFO **Random** + **Smooth** du Cloud ; page Cloud du Twister
   refaite (disposition de l'utilisateur).
7. Encore à vérifier depuis avant : migration de la page 4 (a RC-505, b, c, d Effets), `l3 to g2`, `in1 mute`, learn MIDI
   d'un rush, modèle de démarrage des rushes, carré A / D.
Idées proposées pas faites : recherche texte + tags perso dans les rushes ; retirer aussi `virtual_launchpad_web.lua` de
`__startup.lua` (obsolète) ; chantiers « tout est rush » et « Quantize global » (plus bas).

## 24 nov. : partage du projet (ReaPack) — inventaire des effets MonRig

- But de l'utilisateur : rendre NowUndo **facile à partager** → rester dans REAPER, paquet ReaPack à jour (l'`index.xml`
  actuel pointe encore sur les fichiers du 1er nov.), installateur / modèle de projet, `__startup.lua` par nom de fichier
  (les ids `_RS…` changent d'une installation à l'autre), notice. Projet de l'utilisateur reçu : pistes 1 « inputs »,
  2-9 entrées (4 containers), 10 « loopers » (MSV3, chargé depuis `js fx addons/mises à jour du 19 octobre/`), 11-18
  loopers (fichier `aNowUndo_V3.6` du même dossier), 19 `NowundoMidi.jsfx` **en bypass** (looper MIDI étape 1, ID Auto
  → prendrait l'ID 1 avec 8 loopers : à ne pas activer tel quel, pas dans le paquet), 20-24 « effets », 25-30 instruments perso.
- `tools/NowUndo_FX_Inventaire.lua` : inventaire de `Effects/MonRig` (72 effets ; poids = 307 PNG, 76 Mo, interfaces Tukan).
  Utilisés : joffo_stutter, Filters_LPHP, --bbddelay.jsfx, Lexikan (Tukan), 16rec.jsfx, Bricastic.jsfx (chmaha, GPLv3).
  Licences : Cockos (LGPL, déjà livrés avec REAPER), Stillwell (BSD), Liteon Tape (GPL), chmaha (GPLv3), chokehold (MIT),
  Justin Johnson / Theo Niessink (libs LGPL / GPL) = partageables avec leur en-tête ; Tukan = à installer par leur propre
  dépôt ReaPack (pas redistribués) ; Neurotype = pas de licence écrite → pas dans le paquet. Doublons à la racine et dans `Tukan/`.
  **À l'utilisateur** (confirmé 24 nov.) : `Manipulator_Formant`, `grm_sweep_comb` (+ `joffo_stutter`, `16rec` d'après leur
  en-tête). **Pas à lui / origine inconnue** : `--bbddelay.jsfx` (utilisé partout), `freezer`, « GRM comb v2 »
  (`Lexikan2gui/SC Filter (Tukan)`). `Filters_LPHP` = à lui aussi, mais « simplifié du SC Filter de Tukan » (**recopie du code de Tukan** → à réécrire par nous).
  **Convention des effets du pack (demandée)** : le Twister (page FX) et le FX Router montrent les **4 premiers paramètres**
  de chaque effet → slider1 = **Dry/Wet** quand il a un sens, puis les paramètres principaux (4 au total en tête).
  Effets réordonnés = **nouveaux fichiers** (« NU … ») pour ne pas casser les projets / réglages mémorisés par index.
  **Faits le 24 nov.** (`NowUndo/Effects/`, non testés dans REAPER, bancs Python) : `NU_GRM_Comb.jsfx` (= grm_sweep_comb de
  l'utilisateur, sliders renumérotés : Mix, Sweep, Freq A, Résonance en tête ; sortie identique à l'ancien, écart 0) et
  `NU_Filter.jsfx` (remplace Filters_LPHP, code original RBJ : HP, LP, Résonance, Drive, pente 12/24 dB ; ouvert = son inchangé).
  Vérifiés OK pour les autres : bbddelay, joffo_stutter, Manipulator_Formant. **L'utilisateur accepte de partager BBD delay** (à lui,
  confirmé 24 nov.) : `NU_BBD_Delay`, `NU_Stutter`, `NU_Manipulator_Formant` ajoutés dans `NowUndo/Effects/` (copies du fichier de
  l'utilisateur + en-tête `author/version/changelog` pour ReaPack, DSP inchangé, même ordre de réglages). **Licence : MIT** (choisie par l'utilisateur le 24 nov., fichier `LICENSE` à la racine, copyright « 2026 joffo78 » ; vaut pour tout le dépôt, les effets de tiers ne sont pas inclus et gardent leur licence). Restent : `16rec` (pas reçu), delay NU éventuel
  (origine de bbddelay inconnue → l'utilisateur dit qu'il est à lui, à confirmer).

## 24 nov. : import de fichiers audio dans 8Waves (le 8 Looper Panel est abandonné)

- Demande : « adapter toutes les fonctions d'import de fichier audio du 8 Panel au 8 Waveform, le premier étant obsolète ».
- `NowUndo_8Waves.lua` : table `IMP` (moteur repris à l'identique du 8 Panel : protocole gmem `LD_BASE = 1000000`, commandes
  `+48` = 32 requête de longueur puis 31 copie, lecture par petits blocs, modes 1 Adapter / 2 Indépendant / 3 Étirer en
  Hermite, tronqué à la capacité, 1er fichier sans maître = tempo du projet via `SetCurrentBPM`). **Glisser-déposer** sur la
  ligne d'un looper actif (une ligne = un looper ; un seul fichier à la fois, les autres sont ignorés avec un message) ; **clic droit sur une
  ligne** = menu : « Charger un fichier audio dans le looper N… » (sélecteur REAPER `GetUserFileNameForRead`) + les 3 modes
  (coché = actif, mémorisé dans `NowUndo_8Waves/load_mode`, repris de `NowUndo_8Looper_Panel/load_mode` au 1er lancement).
  Bandeau d'état en haut au centre (progression, résultat). Menu sans séparateur ni ligne grisée (la numérotation de
  `gfx.showmenu` reste 1..4). Test `tools/t8waves_import.lua` (faux reaper + faux JSFX) ; `tools/t8waves_ui.lua` inchangé OK.
  **Non testé dans REAPER** (décodage réel d'un fichier, glisser-déposer de l'explorateur).

## 24 nov. : paquet ReaPack « NowUndo » (préparé sur la branche, pas encore publié)

- **Un seul paquet** : `NowUndo/Scripts/V3.21/NowUndo_Setup.lua` (en-tête `@provides`) fournit tous les scripts (`[main]`), la page web
  (`[webinterface] NowUndo.html`) et les effets (`[effect] ../../NowUndo_V3.27.jsfx`, `NU_DropCapture.jsfx`, `master_synchro`,
  `Effects/NU_*.jsfx`). Les autres fichiers sont **ignorés** par `.reapack-index.conf` (pas de commentaires ni d'apostrophes dans ce fichier : le
  format est celui d'une ligne de commande ; chemins avec espaces entre guillemets) : anciens scripts / versions JSFX, `tools/`, 8 Looper Panel (obsolète), `nowundo_vl_model.txt`
  (écrit par l'utilisateur, un paquet l'écraserait à chaque mise à jour).
- **Setup** (action « NowUndo : installation et démarrage automatique ») : vérifie SWS (`BR_`), js_ReaScriptAPI (`JS_`), ReaImGui ; menu à cocher
  des scripts à lancer au démarrage (ExtState `NowUndo_Setup/auto_<fichier>`) ; écrit **un bloc balisé** dans `Scripts/__startup.lua`
  (`-- >>> NOWUNDO … <<<`, le reste du fichier est conservé) qui lance les scripts par **chemin** (`AddRemoveReaScript`), plus d'ids `_RS…`.
- Chemins après installation par ReaPack (nom du dépôt ReaPack = **Dripsody**, workflow `--name "Dripsody"`) : scripts
  `Scripts/Dripsody/NowUndo/Scripts/V3.21/`, effets `Effects/Dripsody/NowUndo/` (looper, MSV3, DropCapture) et `Effects/Dripsody/NowUndo/Effects/NU_*.jsfx`.
  FX Router et Twister scannent **aussi** `Dripsody/NowUndo/Effects` (en plus de `MonRig`) ; le Launchpad cherche `NU_DropCapture` aussi sous
  `Dripsody/NowUndo/`.
- Vérifié : `reapack-index --check` = 1 paquet, 0 erreur ; `--rebuild --no-commit` produit bien tous les `@provides`. **À confirmer à la 1re vraie
  installation** : ReaPack accepte les chemins `../../` des effets (l'index les contient, pas vérifié côté REAPER) ; le menu du Setup ; le bloc
  `__startup.lua`. Publication = fusion sur `main` (l'action GitHub régénère `index.xml`) : **ne pas fusionner sans l'accord de l'utilisateur**.
- Reste à faire : modèle de projet (pistes 1-24, containers) à partir du .RPP de l'utilisateur ; notice d'installation ; bouton visible du mode
  d'import dans 8Waves (demandé implicitement le 24 nov. : l'utilisateur ne retrouvait pas les options dans le clic droit).

## 24 nov. : enregistrement de performance (spécification validée, rien d'écrit dans le MSV3 / le Launchpad encore)

- But : enregistrer **un concert entier** dans REAPER (un seul enregistrement continu). Un JSFX ne peut ni armer une piste, ni toucher au transport,
  ni créer de marqueur : le **MSV3 publie les évènements** (bouton « REC PERFORMANCE » dans son interface + action Launchpad / MIDI Learn) et un
  **script** agit. Décisions de l'utilisateur : pistes 2-9 (entrées) et 11-18 (loopers) en monitoring + record disable par défaut ; **entrée** armée
  en « Record : output » (`I_RECMODE` 3 = stéréo avec compensation de latence) dès qu'elle est affectée à au moins un looper (même évènement que le
  « mute » de l'entrée, `VL.set_input_parent`) ; **looper** armé dès qu'un enregistrement est abouti, désarmé au Clear (un item par période armée) ;
  timeline qui tourne en continu, **marqueur de tempo à chaque synchro** (avec signature = nombre de temps de la boucle pour que le 1er temps tombe sur
  le départ de la boucle : à confirmer) ; option : **découper les items à chaque cycle** de l'horloge interne (après l'arrêt, avec les heures exactes
  publiées par le JSFX, pas en direct) ; **régions de morceaux** : un morceau commence au **1er REC alors que tous les loopers sont vides** (3 parts
  comprises, quel que soit le geste de total clear), la région va jusqu'au 1er REC du morceau suivant (la dernière jusqu'à l'arrêt), créée au début et
  agrandie en continu ; pas de durée minimale (une région de trop est acceptée) ; tempo de départ = celui du projet, pas de marge avant le 1er REC.
- Pièges notés : Auto-Tempo (`VL.autotempo_tick`) fait `SetCurrentBPM` et **STOP au Unlock** → incompatible avec un enregistrement continu (mode performance :
  marqueurs à la place, pas de STOP) ; base de temps des items = **temps** (sinon les marqueurs étirent l'audio) ; disque ≈ 16 Go / h (16 pistes stéréo 24 bits).
- **Résultats de l'essai (24 nov., projet de l'utilisateur)** : armer / désarmer / réarmer EN COURS d'enregistrement marche (item = +4-5 ms après l'ordre, un item
  par période armée) ; `I_RECMODE` 3 accepté ; région agrandie en direct OK ; marqueur de tempo ajouté à la position de lecture = pas de saut. **MAIS** :
  (1) un marqueur avec signature posé en milieu de mesure est coupé en 2 : tempo à l'instant demandé + signature repoussée à la **barre de mesure suivante**
  → on ne peut pas aligner le 1er temps sur le départ d'une boucle en direct ; (2) **`SetCurrentBPM` (ou tout changement d'un tempo déjà posé) pendant la lecture
  déplace la tête de lecture** (REAPER garde la position musicale : saut de +1,65 s observé) → INTERDIT en mode performance. L'alignement des mesures
  sur les boucles se fera APRÈS l'arrêt (reconstruction de la carte de tempo, items en base de temps : pas de déplacement d'audio) = étape 2.
- **Étape 1 livrée : `NowUndo_Performance.lua`** (fenêtre « Dripsody Performance », bouton REC PERFORMANCE ; relancer le script pendant un concert = bascule ;
  test `tools/tperf.lua`, faux REAPER). Gère seulement les entrées 2-9 et les loopers 11-18 (constantes `IN_FIRST`, `LP_FIRST`) ; les instruments / aux sont routés
  vers les entrées (confirmé par l'utilisateur) donc enregistrés par elles, les autres pistes restent à sa charge. Entrée **enregistrée** (mode output) si affectée à un looper
  (gmem `6010+i`) **et** sortie vers la piste parent active (`B_MAINSEND` = 1, demandé le 24 nov. ; coupée = « in mute »), looper armé si boucle > 0 et plus en REC / attente (états 1, 7, 8), régions « Morceau n » (1er REC alors que tous les loopers sont vides ; fin =
  début du suivant), marqueur de tempo à chaque nouveau maître looper (tempo estimé `+155`), journal dans l'ExtState du projet `Dripsody_Perf/log` (lignes `S` morceaux,
  `E` évènements) pour l'étape 2. Non testé dans REAPER. Question ouverte : armer aussi les entrées non affectées pendant le concert ?
  Reste : étape 2 (grille alignée après l'arrêt, découpe optionnelle des items par cycle avec les heures exactes du JSFX) ; boutons Launchpad / MIDI Learn pour
  la bascule (ExtState `NowUndo_Perf/cmd` = `toggle`).
- **CORRECTION du 24 nov. (retour de l'utilisateur : « dès que je déclenche le script l'entrée n'entre plus dans le looper »)** : dans son modèle, les pistes
  2-9 / 11-18 sont **ARMÉES avec le mode « Record : disable (input monitoring only) »** (`I_RECARM` 1, `I_RECMODE` 2) : c'est l'**armement** qui fait entrer le signal
  (monitoring). La 1re version désarmait ces pistes au démarrage → plus de signal vers les loopers. **Règle : ne JAMAIS désarmer une piste qui était armée.**
  Le script bascule seulement le **mode** : 2 (monitoring seul) ↔ 3 (output) ; une piste non armée à l'origine est armée pour enregistrer puis désarmée. L'envoi
  vers les loopers n'est jamais touché. **Hypothèse NON vérifiée** : changer `I_RECMODE` d'une piste déjà armée EN COURS d'enregistrement démarre / arrête bien un item
  (l'essai du 24 nov. n'a testé que l'armement). Garde-fou : à l'arrêt, le script vérifie qu'un item existe pour chaque période demandée > 1 s et affiche
  « ATTENTION : rien d'enregistré pour : piste N (…) » (aussi `MANQUANT` dans le journal). Si ça échoue : essai n°2 (`I_RECMODE` en cours d'enregistrement), plan B =
  enregistrer en continu puis couper les items après coup.
- **Saucissonnage = À POSTERIORI et RÉVERSIBLE (24 nov., demandé : « je suis obligé de choisir avant ? »)** : plus de case à cocher avant le concert. Après l'arrêt
  (et même en rouvrant le projet plus tard, le journal est dans le projet), la fenêtre « Dripsody Performance » a deux boutons : **DÉCOUPER PAR CYCLE** (items des **loopers**
  seulement, pas les entrées) et **RECOLLER**. Recollage sûr : les morceaux créés sont marqués `P_EXT:dripsody_cut` ; un morceau n'est recollé au précédent que s'il est
  contigu (< 2 ms), de la même source, même vitesse et même décalage dans le fichier (un morceau déplacé / modifié à la main n'est pas touché, compté « non recollable »).
  Découper deux fois ne coupe rien de plus. Ctrl+Z annule aussi (blocs d'annulation). **Pas de modification du JSFX** : le looper maître publie `gmem[o+3]` = position de
  l'horloge en échantillons **à chaque échantillon** et `[o+2]` = longueur ; à chaque image le script apparie cette position avec `GetPlayPosition` → début de cycle
  `r = (pos − mpos/sr) mod L` ; **médiane circulaire** des 400 dernières mesures = phase T0 (erreur < 0,3 ms avec ±3 ms de gigue au banc) ; coupes = `T0 + k·L`. Écart durable
  (> 15 ms, 10 mesures) = re-phase → nouveau segment (qui démarre à la 1re mesure écartée). Pas de coupe à moins de 30 ms du bord d'un item. Journal `Dripsody_Perf/log`
  (`P.load_log()` : lignes `C` segments, `E start`, `S` morceaux). Réglage fin : ExtState `NowUndo_Perf/cut_ms` (ms, négatif = plus tôt ; la latence « output » peut décaler
  de quelques ms : à régler à l'oreille). Tests `tools/tperf2.lua` (hook `DRIPSODY_PERF_TEST` → `DRIPSODY_PERF`). Non testé dans REAPER. **Reste** : grille de tempo alignée sur
  ces segments (barres de mesure = cycles, mesures de raccord entre segments) ; boutons Launchpad / MIDI Learn pour démarrer / arrêter.
- **GRILLE ALIGNÉE (24 nov., à posteriori et réversible, demandé : « dommage que les boucles ne soient pas calées sur un premier temps »)** : boutons **ALIGNER LA GRILLE** /
  **ANCIENNE GRILLE** de la fenêtre « Dripsody Performance » (hors enregistrement). Pas possible en direct (essai du 24 nov. : une signature posée en milieu de mesure est
  repoussée à la barre suivante ; changer un tempo posé fait sauter la tête de lecture), donc après coup à partir des segments d'horloge du journal (`P.grid_plan` / `grid_build`) :
  par segment tempo exact `60·N/L` (N = temps par cycle = round(bpm estimé × L / 60), le bpm estimé vient des lignes `E sync` du journal), mesure de q temps (q = 1er diviseur de N dans
  4, 3, 6, 8, 2, 5, 7, sinon N) → **chaque départ de cycle tombe sur un 1er temps** ; **mesures de raccord** (`plan_fill` : nombre entier de temps, tempo ajusté entre ½× et 2× la
  référence, dernière mesure raccourcie par une signature) avant le 1er segment (depuis une barre de l'ancienne grille ≥ 2 mesures avant) et entre deux segments (re-phase comprise).
  Marqueurs posés **par numéro de mesure** (`timepos = -1`, `measurepos`, `beatpos = 0` : pas d'arrondi) ; repli automatique **par instant, 1 µs avant la barre** si la vérification
  (départs de cycle sur un 1er temps, tolérance 2 ms) échoue. Sécurité : ancienne carte de tempo sauvée dans l'ExtState du projet `Dripsody_Perf/grid_backup`
  (réaligner repart toujours de l'ancienne), items / régions / marqueurs remis en place s'ils ont bougé (`put_back`), blocs d'annulation. **À confirmer dans REAPER** :
  pose par mesure acceptée, indices de mesure 0-based (`TimeMap2_timeToBeats` / `TimeMap_GetMeasureInfo`), tolérance de 1 µs, aspect du tempo de raccord. Test `tools/tperf3.lua`
  (simulateur de carte de tempo : barres, signature repoussée à la barre suivante) : 15 départs de cycle examinés, tous sur un 1er temps ; restauration exacte ; mode repli.
  **Retour de l'utilisateur (24 nov., captures)** : « c'est les LOOPERS qui doivent être calés, pas les inputs » / « t'appelle ça aligné ? » (début d'un item de looper pas sur la barre).
  Corrections : `P.item_phase` = écart médian du **début des items de loopers** par rapport à la phase de l'horloge ; s'il dépasse 40 ms la grille est **recalée sur les items**
  (message « Grille recalée sur le début des items… ») ; sinon l'horloge (plus précise) est gardée ; le message affiche toujours « ITEMS DE LOOPERS : n, écart médian X ms, max Y ms »
  et le fichier `Dripsody_Perf_grid.txt` (diagnostic, dossier de REAPER) liste chaque item ; `Dripsody_Perf_log.txt` = journal du concert. Les entrées ne sont jamais prises en compte.
  Si ça ne colle toujours pas : demander `Dripsody_Perf_grid.txt` + capture avec règle et grille visibles.
  **Reste** : boutons Launchpad / MIDI Learn pour démarrer / arrêter le concert.
- **QUEUES D'EFFETS (24 nov., demandé : « si je clear un looper et que j'ai un feedback de delay sur la piste, il ne sera pas enregistré ? »)** : à la fin d'une période
  d'enregistrement (Clear d'un looper, entrée désaffectée), la piste **continue d'enregistrer** tant qu'elle sonne (`P.level_db` = pic de `Track_GetPeakInfo`) :
  au moins 0,5 s (`TAIL_MIN`), **sans durée maximale** (demandé le 24 nov.), jusqu'à passer sous -60 dB. Réglages : ExtState `NowUndo_Perf/tail_s` (durée max facultative, s) et `NowUndo_Perf/tail_db` (seuil, dB).
  Redemande pendant la queue = même item. Test `tools/tperf.lua` (6a/6b/6c, niveau simulé `PEAK`). **Non testé dans REAPER.**
- **Essai jetable** `tools/Dripsody_PerfSpike.lua` (à lancer dans un projet vide, ~12 s) : arme / désarme / réarme des pistes en cours d'enregistrement, pose un
  marqueur 5/4, teste `SetCurrentBPM` avec un marqueur, crée et agrandit une région ; rapport `Dripsody_Spike_Report.txt`. Attendre ses résultats avant de coder.

## 25 nov. : page MIDI Learn rationalisée = onglets par catégorie + une cible par looper (non testé dans REAPER)

- Demande de l'utilisateur : « page indigeste » ; **Aux supprimé** (il n'y en avait aucune d'affectée) ; onglets **Transport / Playback / Loop / Slicer / Cloud / Output**
  (+ **Pages**, **Twister**, **Autres**) ; dans chaque onglet, chaque fonction a un learn **Sélection** puis **L1..L8** ; **règle : un looper qui appartient à un
  groupe fait suivre tout le groupe** quand on change sa valeur (sauf « inhibe groupe » maintenu et sauf `Restart Ln`, volontairement individuel).
- `nowundo_midi_learn.lua` : `TABS`, `TAB_SLOTS`, `ACT_TAB` / `PAR_TAB` (onglet de chaque cible), `UIS` (onglet + looper affiché, ExtState `NowUndo_MIDILearn/ui_tab`
  / `ui_slot`). Chaque cible a `tab`, `fn` (fonction commune), `slot` (0 = sélection, 1..8 = looper). Variantes par looper : id `<id>_L<n>` (ex. `par:fdbk_L3`,
  `act:reverse_L2`), champs `looper = n`, `grp = true` ; `group_members(i)` (membres du groupe de i). **Les ids d'avant ne changent pas** (les learns existants restent).
- Nouvelles cibles : **Speed** (1/4 x .. 4 x, comme la page 2 du Twister), **Pitch**, Scaler, Grain, tous les réglages Slicer / Cloud du catalogue Custom (générés depuis
  `CU_KNOBS`), et **In / Out / Width** (`io:in` / `io:out` / `io:width`, fraction de la boucle ; `io_write` : **autonomes** = commandes 1 / 2 / 3, règle absolue). Courbe
  `"log"` gérée dans `param_value` / `param_norm`.
- Interface : barre d'onglets, puces « Afficher : Tous / Sélection / L1..L8 », titres de fonction (lignes `hdr`), touches 1-9 = onglet, 0 = tout, F = recherche
  (cherche dans tout le catalogue). Retiré : lignes Aux, touches A / X / N, résumé « Aux ». Test `tools/tlearn_tabs.lua` (faux REAPER : groupe, In / Out, Restart, Reverse).
  Locales : 141.

## 25 nov. : DASHBOARD (spécification validée, à coder sur la branche `nowundo-dashboard`) — EN SUSPENS, revue le 26 nov.

- **DÉCISION DU 26 NOV. (remplace la fenêtre ReaImGui)** : le dashboard devient un **onglet « Dashboard » de la page web `NowUndo.html`**,
  pensé pour le **tactile**. L'utilisateur a **une tablette et un écran tactile** sur le PC : la même page sert aux deux (tablette par le Wi-Fi,
  écran tactile du PC dans un navigateur à côté de REAPER). Raison : le navigateur gère le **multi-touch** (plusieurs knobs à la fois), une fenêtre
  REAPER / ReaImGui n'a qu'un seul pointeur. Le nom `DashBoard.lua` est déjà pris par un **ancien** panneau gfx des 8 instances (sans rapport) :
  ne pas le réutiliser pour le pont.
- Ce que le dashboard apporte par rapport aux learns seuls (discuté le 26 nov.) : voir valeurs et états au même endroit, **disposition par projet**
  (les learns sont globaux), jouer sans contrôleur, pads de rushes à l'écran. Recoupe la page 7 Custom du Twister et le MIDI Learn par looper.
- Demande : une page blanche pour composer sa propre surface de contrôle, à l'image des pages Custom du Twister et du Launchpad.
- **Grille 8 × 8**. Chaque case = **knob** ou **pad** (vide au départ). Retour visuel en direct (valeurs, états, couleur de famille comme le Twister).
  Interaction directe au doigt (glisser sur un knob, appui ou gate sur un pad ; plusieurs doigts en même temps).
- **Configuration d'une case** : **appui long** sur une case (menu tactile, à la place du clic droit) → knob ou pad → fonction du catalogue
  (paramètres de looper, actions) ou **rush** ; **portée par case** (sélection, L1..L8, groupe, tous). **Cible individuelle par case** (comme les rushes),
  pas de cible globale imposée.
- **Learn par case** : déclenché depuis la page, fait par le MIDI Learn existant (cumul possible, appareil strict).
- **Par projet** : la grille est stockée dans le projet REAPER (ExtState projet, comme `Dripsody_Perf`) par un **petit pont côté REAPER** (comme
  `NowUndo_Twister_Web.lua`). **Modèle par défaut** (fichier) pour les projets neufs.
- **Fermer la page ne coupe rien** : le pont continue de tourner dans REAPER.
- **29 nov. (décisions de l'utilisateur, remplacent la grille 8 × 8 figée)** : objets de **natures différentes** (bouton / pad, knob, slider horizontal
  ou vertical, plus tard pad XY), **placés et redimensionnés librement** sur une **grille fine aimantée** (pas au pixel : propre et adaptable à toutes les
  tablettes), surface qui **s'agrandit** à mesure qu'on la remplit (taille mini d'un objet ≈ 60 px pour le doigt ; au-delà défilement / page suivante) ;
  **double appui sur un knob / slider = valeur d'origine** ; **mode Édition séparé du mode Jeu** (rien ne bouge en concert) ; **une page différente par
  terminal** (choisie et mémorisée dans le navigateur, toutes les pages stockées dans le projet, mêmes valeurs en direct partout).
- **29 nov. : suite anticipée (pas pour la v1, mais le format des objets doit le permettre)** : (1) **objets animés** pour créer des séquences =
  enregistrer un geste sur un knob / slider et le rejouer en boucle **calé sur le cycle du looper** (ou un LFO dessiné), avec bouton marche / arrêt ; **deux formes (29 nov., confirmé)** : **courbe** (dessinée ou geste enregistré, lissée) et **steps** (valeurs par pas, en escalier) ;
  (2) **page step séquenceur pour le Slicer** : une colonne par pas (8..32, = `slicer_steps`), par pas : slice jouée, pitch, reverse, gate / longueur,
  volume, probabilité ; à envoyer au JSFX (le Slicer a déjà des tables de pas `slicer_preset` : à étendre avec une table écrite par le web).
- **29 nov. soir : v1 FAITE (objets simples, non testée dans REAPER)** : onglet **Dashboard** de `NowUndo.html` (web v4.1) + pont dans
  **`NowUndo_Twister_Web.lua`** (table `DB`, pas de nouveau script à lancer). Objets **bouton / knob / slider H / slider V** sur une grille aimantée de
  **24 colonnes** (cases carrées, taille mini 2 × 2), surface pleine largeur qui s'agrandit (6 rangées vides en édition) ; **ÉDITION / JOUER** :
  en édition glisser = déplacer, poignée bleue = redimensionner, toucher = propriétés (Fonction, Cible = Sélection / L1..L8 / Tous, Mode Normal / **Gate**
  pour les boutons à état, Nom, Supprimer, Dupliquer) ; barre : + Bouton / + Knob / + Slider H / + Slider V, + Page, Renommer, Suppr. page,
  **Modèle** ; sélecteur L1..L8 dans la barre (sans quitter l'onglet). Jeu : knob = glisser vertical (180 px = course), slider = position du doigt,
  **double appui = valeur d'origine**, plusieurs doigts en même temps, bouton = appui / relâchement. **Page de chaque appareil** : `localStorage`
  `dripsody_db_page` (nom de page). Protocole (section `nowundo_tw`) : `db_cat` (catalogue `K,id,libellé,min,max,défaut,courbe,format` / `B,id,libellé,gate`),
  `db_vals` (`sel,groupe;i,vivant,état,drapeaux,groupe,valeurs…`, 15 Hz ; drapeaux 1 rev 2 pp 4 slicer 8 cloud 16 BR 32 mute 64 auto), `db_layout` + `db_rev`,
  `db_save` (la page écrit toute la disposition → `SetProjExtState(0, "Dripsody_Dash", "layout")`), `db_cmd` = `@sid;#n:cmd;…` + `db_ack` (renvoi
  jusqu'à l'accusé ; une valeur récente remplace l'ancienne) ; commandes `V,cible,id,valeur` (3 boîtes +180/+195/+197 + file, In / Out / Width =
  commandes d'édition 1 / 2 / 3 **autonomes**), `B,cible,id,1|0,n|g` (gate : agit seulement si l'état diffère ; mute = arg 1 / 2), `M` (modèle =
  `Data/NowUndo_Dashboard_model.txt`, projet sans disposition = modèle, sinon disposition d'usine `DB.DEFAULT`). Cible : `s` = groupe sélectionné
  (`sel_group`) sinon looper sélectionné + son groupe, `1..8` = looper + son groupe, `a` = tous les vivants. Format de la disposition : pages
  `nom~objets` séparées par `|`, objets `type,x,y,l,h,fonction,cible,mode,nom` séparés par `;`. Tests `tools/tdash_bridge.lua` (27, lupa) et
  `tools/tdash.js` (23, Playwright ; catalogue lu dans `/tmp/dbcat.txt`, généré depuis le banc Lua).
- **30 nov. : sélection multiple + copier / coller** (édition) : bouton **Sélection multiple** (toucher = ajouter / retirer ; au PC Ctrl / Maj + clic), **Tout**,
  **Copier**, **Coller** (1re place libre où tout le bloc tient, écarts gardés ; presse-papiers dans le navigateur `localStorage dripsody_db_clip` = coller sur une
  autre page), **Supprimer** ; glisser un objet sélectionné = tout le groupe bouge ; clavier Ctrl+C / V / A, Suppr, Échap. Test `tools/tdash_multi.js` (14).
  **Bug « au-delà de 14 objets ils disparaissent »** : le `main.js` de REAPER met TOUTES les requêtes de la page dans une seule adresse (avec les GET de
  polling) → disposition coupée. Maintenant la disposition part en **morceaux de 150 caractères** (`db_sv_1..n` = `id:k:texte`, un par 60 ms) puis
  `db_save = @id:n` ; le pont recolle (attend 3 s un morceau manquant, sinon abandon ; ancien format accepté). `db_cmd` limité à ~360 caractères par envoi
  (les plus anciennes d'abord). **Règle : ne jamais envoyer de longue valeur en une requête web.**
- **30 nov. midi : incident** (« j'ai ajouté un objet ça m'a tout niqué ») : page neuve + **ancien pont** pas relancé → l'ancien pont a pris `@id:n` pour la
  disposition et l'a écrite dans le projet. Garde-fous : le pont publie **`db_ver` = 2** ; sans lui la page envoie la disposition d'un bloc (ancien format) ;
  la page ignore une disposition sans `~` ou qui commence par `@` ; le pont aussi au chargement. **↶ Annuler** (édition, Ctrl+Z) : 30 dispositions d'avant
  gardées dans le navigateur (`localStorage dripsody_db_hist`), y compris une disposition reçue de REAPER. Test `tools/tdash_multi.js` (19).
- **30 nov. 12h05 (retour : « quand je clique sur un objet en édition il m'ouvre direct une fenêtre »)** : en Édition, **toucher = sélectionner** l'objet
  (remplace la sélection ; Ctrl / Maj ou mode Sélection multiple = ajouter / retirer), **double appui ou bouton Réglages** = fenêtre des réglages, toucher une
  case vide = plus rien de sélectionné. Un nouvel objet ouvre toujours ses réglages.
- **30 nov. 12h20 (« il manque pas mal de paramètres, notamment le link pitch / speed »)** : catalogue du pont élargi (`DB.K` 42 réglages, `DB.B` 36 boutons,
  repris de `CU_KNOBS` / `CU_BTNS` du Twister, mêmes ids / params / lectures) : Scaler, Rec Dens Long., Quantize In/Out, Warp grille / force, tous les réglages
  Slicer / Cloud (LFO forme / rate / depth / smooth…) ; boutons LINK P/S, AUTO-REPLACE, ONE-SHOT, RESET, DUB A/D, SPEED ±1 oct, PITCH ±12 / ±1, QUANTISE, WARP,
  SLICER LINK, SLICER TRANS/GRID, CLOUD FREEZE, CLOUD POS LINK. Knob : 11e champ famille, 12e pas (1 = entier, arrondi) ; lecture `n` = bloc, `"xN"` = 112000,
  `"pN"` = 110000 (`DB.rd`). Bouton : 5e arg, 6e famille, 7e état (`"pN"`, `"xN"`, n, `"s5"` = état du looper), 8e param à basculer ; état de chaque bouton
  publié en **dernier champ de chaque ligne de `db_vals`** (masque dans l'ordre de `DB.B`, `DB.bon`) ; gate possible pour tout bouton à état. Catalogue :
  `K,…,famille,pas` / `B,id,libellé,gate,famille`. Page : couleur = famille, formats `int` / `f3` / `L:nom_nom…` (listes), fonctions rangées par famille dans les
  réglages d'un objet.
- **30 nov. 12h25 (captures PC / téléphone : knobs géants sur le PC, minuscules et tronqués sur le téléphone)** : la case ne dépend plus seulement de la largeur :
  par défaut largeur / 24 **bornée à 30..52 px**, surface de 24 × case (défilement horizontal sur un téléphone) ; boutons **A− / A+** (barre du Dashboard, aussi en
  Jeu) = taille de case de CET appareil (`localStorage dripsody_db_zoom`, 22..110 px).
- **30 nov. après-midi : GRILLE FINE (format 2)** (demandé : objet plus fin entre deux knobs, toute la largeur, zoom global) : disposition préfixée `#2|`
  (sans préfixe = ancienne, x / y / l / h multipliés par 2 au chargement) ; colonnes = max(48, largeur de l'écran / case) ; taille mini 1 × 1 ; case par défaut
  26 px (20 px téléphone) ; **Zoom − / Zoom +** (10..70 px, `localStorage dripsody_db_zoom2`, % affiché) ; presse-papiers `{v:2,o:[…]}`. Pont inchangé.
- **Découpage** : v1 = onglet + grille 8 × 8 + knobs (Pitch, Speed, Feedback, Out vol, In, Out) avec portée par case + sauvegarde projet + modèle.
  v2 = pads et import de rushes. Test d'abord avec faux REAPER + Playwright (`tools/*.js`, `reaper_main.js`), puis essai dans REAPER.

## 26 nov. : idée « Dripsody Net Session » (jouer à plusieurs sur un LAN) — discutée, rien de codé, EN SUSPENS

- Demande : plusieurs utilisateurs de Dripsody se voient sur un LAN et jouent ensemble en partageant la synchro. Mêmes règles qu'en local, mais
  **le premier qui verrouille la synchro la verrouille pour tout le monde** (« super maître »), les autres se calent dessus.
- **Pas d'audio par le réseau** (décidé) : chacun sort sur la table de mixage / son ampli. Le réseau ne transporte que la synchro et un peu d'état.
- **Ableton Link** : protocole LAN de tempo + phase sans serveur (Live, Push, Move, Note, MPC Live / X / Force, Reason, Traktor, Maschine, Max,
  Serato, beaucoup d'apps iOS / Android, Eurorack). REAPER ne l'a pas en natif, mais l'extension **reablink** (ak5k, ReaPack, dernière mise à jour
  juillet 2025) donne l'horloge Link aux ReaScripts (`Blink_GetBeatAtTime`, `Blink_GetPhaseAtTime`, quantum…) et a deux modes : **Puppet** (REAPER suit
  Link : transport, tempo écrit en marqueurs, phase tenue par de petits changements de playrate, actions 40524 / 40525 / 40521) et **Master**.
- **Montage recommandé (B)** : Link → script → **MSV3** (nouveau mode « esclave réseau », proche du mode Host) → loopers ; **REAPER reste libre**
  (pas de Puppet : un changement de tempo en lecture fait sauter la tête, voir 24 nov. ; conflit avec l'Auto-Tempo et l'enregistrement de performance) ;
  grille alignée après coup comme « Aligner la grille ». Montage A (REAPER en Puppet + MSV3 en Host) = option si on joue avec du contenu du projet.
- Boucle du super maître = tempo `60·N/L` + quantum N (temps). **Le déphasage est conservé** : les loopers gardent leur sync point par rapport au
  MSV3 local (précision réseau ~1 ms en câble, plus en Wi-Fi ; au sample près sur une même machine).
- **Un joueur Live dans la session** : Dripsody prend son tempo et sa phase ; 1er REC arrondi à un nombre entier de temps / mesures. Recommandé :
  si Live est là avant, son tempo fait référence (super maître) ; la règle du premier qui verrouille vaut entre joueurs Dripsody. Changement de
  tempo par Live en cours de jeu : recommandé = les boucles suivent (Speed / stretch), avec une option pour refuser les changements pendant qu'on joue.
- Difficultés : dérive des cartes son (corriger en douceur), gigue Wi-Fi (câble + switch recommandé), latence de sortie de chaque machine (CAL / LAT),
  relève du super maître (garder l'horloge tant qu'un joueur a une boucle, comme le Clear du maître du 23 nov.).
- « Se voir » : commencer par liste des joueurs + super maître + longueur de boucle + repère du début de cycle ; état des loopers des autres plus tard.
- L'utilisateur est **sur PC (Windows)** : Mac sans importance. **À faire d'abord** : installer reablink par ReaPack, essai avec Live et le script
  « ReaBlink Monitor » (pairs, tempo, phase).
- **26 nov. après-midi : reablink INSTALLÉ et fonctionne** chez l'utilisateur. Il est dans le dépôt **ReaTeam Extensions** (Browse packages > « ReaBlink »),
  pas besoin d'importer de dépôt (importer `https://github.com/ak5k/reablink` = erreur XML : page GitHub, pas un index). **Essai réussi le 26 nov. : deux REAPER
  (PC fixe + portable) se voient en Link** (ReaBlink_Monitor). Pas d'app Android gratuite fiable trouvée (Soundbrenner payante) ; test Live = version d'essai.
  **Essai Wi-Fi (26 nov., 2 REAPER)** : se cale et suit le tempo, mais **changer le tempo en cours de lecture ne passe pas** (champ tempo de REAPER).
  Lu dans le code de reablink : en Puppet, l'extension réécrit elle-même les marqueurs de tempo ; le changement prévu passe par `Blink_SetTempo`
  (actions fournies `ReaBlink_IncreaseTempoByOneBpm` / `DecreaseTempoByOneBpm`). Pour Dripsody (montage B) : le MSV3 / le script enverra le tempo par
  `Blink_SetTempo`, jamais par le champ tempo de REAPER. À confirmer : essai des actions ReaBlink en cours de lecture.

## 26 nov. : SENDS VERS LES PISTES AUX (spécification validée, rien de codé)

- Demande : doser le signal envoyé dans un effet en le gardant actif (comme un send vers une aux), sans toucher à l'architecture des 4 containers.
  Proposition écartée : mode « Send » par container (container en parallèle REAPER 7 + JSFX de gain en tête). **Choix de l'utilisateur : pistes aux
  partagées** (« moins de plomberie, plus clair, cohérent que les loopers partagent les mêmes reverb / delay »).
- **Pistes aux = 20 à 24** (5 aux, déjà dans son projet). Les containers d'effets restent en **insert** (inchangés). Les **reverbs des entrées restent
  en insert** quand elles doivent être enregistrées dans le looper (un send vers une aux sort de la piste : le looper ne l'entend jamais).
- **Dripsody crée les envois** (comme `LPF.send_nomidi` : MIDI coupé, `I_MIDIFLAGS` = 31) **post-fader** (Out Vol / volume de piste baissent aussi la
  reverb ; mode REAPER post-fader = **après les effets d'insert** de la piste, looper + 4 containers : demandé le 26 nov., ne jamais utiliser le mode pré-FX), des loopers 11-18 et des entrées 2-9 vers les aux 20-24. Si les pistes aux manquent (projet neuf / autre utilisateur) : à créer (à confirmer).
- **Réglage** : niveau de send par looper × aux, au Twister / MIDI Learn / rush (`l1 aux2 0.5`), **règle de groupe** habituelle (un looper groupé fait
  suivre son groupe). Pad = ouvrir / fermer le send avec un court fondu, réouverture au **dernier niveau réglé** ; les queues continuent sur l'aux.
- **Entrées** : sends vers les aux possibles (reverb entendue en direct, non enregistrée). **Quand la sortie vers le parent est coupée (« in mute »,
  `VL.set_input_parent`, gmem `6050+n`), ses sends vers les aux sont coupés aussi**, puis remis à l'identique : enregistrer en silence dans un looper.
- **Les loopers héritent des sends de leurs entrées, COPIE AU REC (choix B de l'utilisateur, 26 nov.)** : quand un looper commence à enregistrer
  (REC, Re-Rec ; **un overdub ne change rien** : les sends du 1er REC sont gardés, c'est au musicien de garder une même famille de sons dans un looper) une entrée qui lui est affectée (masques `6010+i` / `6020+i`), il copie les niveaux de send de cette entrée
  vers les aux 20-24 et les **garde** (la boucle sonne comme jouée ; changer ensuite les sends de l'entrée ne touche pas les boucles déjà posées).
  Réglage à la main du send du looper possible ensuite. **Le « in mute » de l'entrée ne compte pas** : on copie le réglage des sends, pas leur
  coupure (une boucle enregistrée en silence garde sa reverb). Plusieurs entrées → pour chaque aux, le **plus grand** niveau. Suivi en direct
  (choix A) écarté : fermer la reverb de l'entrée changerait les boucles déjà jouées.
- **Le looper impose ses sends à ses entrées tant qu'il a une boucle (demandé le 26 nov., « jamais de différence »)** : looper **vide** = l'entrée
  décide (copie au REC ci-dessus) ; looper **avec une boucle** = les entrées routées vers lui prennent **exactement** ses sends vers les aux (à la place
  de leurs propres réglages, pas un « au moins ») : l'overdub s'entend avec la même reverb que la boucle. Entrée désaffectée ou looper vidé = l'entrée
  retrouve ses propres sends (mémorisés). « In mute » coupe toujours tout. **Entrée routée vers plusieurs loopers aux sends différents** : priorité au
  looper qui **enregistre / overdub** en ce moment, sinon au **looper sélectionné** (Launchpad / 8Waves / web / MIDI Learn, celui de la page 9 du Twister),
  sinon le **plus grand** niveau par aux.
- Conséquences : **Performance** (`NowUndo_Performance.lua`) doit aussi enregistrer les pistes aux 20-24 (sinon la reverb partagée manque dans
  l'enregistrement du concert) ; le **Drop** n'inclut toujours pas les aux (la reverb partagée continue par le send après la bascule).

## 26 nov. : SENDS AUX = FAIT (branche `nowundo-sends`, non testé dans REAPER)

- **Launchpad** (`virtuallaunchpad_main.lua`) : config `aux_track_first = 20`, `aux_track_count = 5`. Moteur `VL.AUX` (remplace l'ancien
  `update_aux_follow`) : `LPF.aux_apply` (fondu 60 ms, fermer = rampe vers 0 puis `B_MUTE` et niveau remis), envois créés post-fader
  (`I_SENDMODE` 0) MIDI coupé ; sends **propres** de chaque entrée mémorisés dans la piste (`P_EXT:nowundo_aux_own`, `on:vol` × 5) ;
  `VL.update_aux_follow` toutes les 0,1 s (`VL.aux_tick` dans `VL.tick`) : (1) copie au REC (passage en état 1, plus grand niveau des
  entrées routées `S.routing.in_l`), (2) entrées : in mute (`B_MAINSEND` 0) > imposé par un looper avec boucle (`LPF.aux_imposed` :
  looper en REC / overdub, sinon sélectionné, sinon max) > propre ; réglage manuel dans REAPER d'une entrée libre = devient le sien,
  d'une entrée imposée / coupée = remis en place ; (3) garde-fou feedback (aux → looper fermé si le looper envoie vers cette aux).
  Les pistes aux manquantes ne sont **pas** créées automatiquement (à faire si besoin).
- **Commandes** `NowUndo_VLcmd/q` : `aux_l_<i>_<a>_<v>`, `aux_in_<k>_<a>_<v>` (v = niveau en millièmes, `on` = dernier niveau, `off`,
  `tog` ; 0 = fermer), `auxrx_<i>_<a>_<on|off|tog>` (aux → looper, refusé si feedback). `VL.aux_cmd`.
- **Rushes** (`NowUndo_Scenario.lua`) : `aux1`..`aux5` [niveau | -6db | 50% | on | off] sur loopers / groupes / `all` / entrées
  (`in1 aux2 -6db`) ; `l3 from aux2 [off]` = envoi aux → looper (loopers seulement). Toggle sans valeur = bascule ; gate / toggle relâché =
  fermé. Palette « Sends aux ». Tests : `tools/taux.lua` (moteur, 24 contrôles) et `tools/taux_rush.lua` (mots → commandes).
- **Reste** : réglage des sends au Twister / MIDI Learn / web ; `NowUndo_Performance.lua` doit enregistrer les pistes 21-24.
- **27 nov. (retours de l'utilisateur)** : aux = **pistes 21 à 24** (4 aux, `aux_track_first = 21`, `aux_track_count = 4`) ; mots `aux1`..`aux4`.
  **Entrée sélectionnée** = dernière entrée choisie comme source FX (page 2 du Launchpad / FX Router, `S.sel_input`, `VL.sel_in()`, publiée en
  gmem **6062**) ; elle reste quand on sélectionne un looper. Rushes `in aux2 0.5`, `in fx 2`, `in mute` (le mot `in` seul suivi de aux / fx / mute ;
  `in 0.25` reste le point In) → cible 100 → commandes `aux_in_0_…`, `fxin_0_…`, `inmute_0_…` (0 = entrée sélectionnée).
  **Tableau de bord des sends** (`VL.aux_publish`) : gmem `6098` = 1re piste aux, `6099` = nombre, `6100 + (L-1)*8 + (a-1)` send du looper
  (> 0 ouvert, < 0 fermé avec son niveau, 0 = pas d'envoi), `6164 + (k-1)*8 + (a-1)` send réel de l'entrée k, `6228 + (L-1)*8 + (a-1)` = 1 si aux → looper.
  **8Waves** : une pastille par aux dans une **colonne à droite de chaque ligne, après le VU de sortie, les unes au-dessus des autres** (27 nov., demandé ; nom de la piste aux + niveau ; turquoise = ouvert, gris = fermé,
  cadre orange + `<` = l'aux revient dans ce looper) ; **clic = ouvrir / fermer, glisser gauche / droite = niveau (200 px = 100 %), clic droit = aux → looper**.
  Tests `tools/taux.lua`, `tools/taux_rush.lua`, `tools/t8waves_aux.lua` (hook `W8_TEST`). **Règle** : pas de message qui interrompt le jeu (live).
  **27 nov. (suite, demandé : « effets prête à confusion »)** : les pastilles s'appellent **« Send n »** (plus le nom de la piste aux) ; **juste avant**,
  une colonne de **petits carrés « FX1..FX4 » = FX d'insert** du looper (masque gmem `6030+L`, rose = actif ; clic = `fxg_<L>_<slot>_tog`, le groupe suit
  comme le pad d'effet ; `VIS.ins_badges`, `UI.fxbadge`, kind `fxi`).
- **27 nov. : bug Ctrl+D (dupliquer un rush) corrigé** : `ED.mpaste` retirait les DERNIERS rushes de la liste pour replacer les copies, mais `mac_add`
  → `mac_save` → `H._msort` avait déjà retrié la liste (perso avant usine) : la copie restait deux fois (même objet, même id → impossible de la
  sélectionner seule) et un rush d'usine disparaissait. Maintenant les copies sont retirées par identité ; au chargement, un id en double reçoit un id
  neuf (`mac_apply`). Test `tools/tdup.lua` (ancienne version : 6 échecs, nouvelle : OK).
  **Séquelle (signalée le 27 nov. : pads L7 FX4 / L8 FX4 de la page Effets toujours vides)** : les rushes d'usine perdus par ce bug étaient recréés par
  `H._rom_fix` mais **hors du Launchpad**. Maintenant un rush d'usine recréé est reposé sur sa case de la page « RC-505 » / « Effets » si elle est vide
  (mode toggle si l'usine est toggle) ; réparation **une fois** (ExtState persistant `NowUndo_Macros/rom_repair1`) des rushes d'usine restés hors du
  Launchpad. Test `tools/tromrepair.lua`.

## 27 nov. : MODE PAR CASE du Launchpad (normal / toggle / gate) + toggles des sends = miroir de l'état réel

- **Mode par case** (demandé : « utiliser plusieurs fois le même rush avec des comportements différents ») : 4e champ de la ligne `L case id [n|t|g]`
  (`n` normal, `t` toggle, `g` gate ; absent = mode du rush). Launchpad : `LPF.macros_parse` → `VL.macros.lmode`, `VL.cell_mode(cell)`,
  `VL.set_cell_mode(cell, md)` ; `VL.macros_layout_edit(fn(lay, lm))` garde les modes (le mode suit le rush déplacé / glissé) ; appui / relâchement /
  état du pad selon le mode de la case (gate = allumé tant qu'on tient). **Clic droit sur un pad occupé de la page 4** = menu « Editer le rush | Mode du
  rush (x) | Normal / Toggle / Gate sur ce pad » (case vide = nouveau rush, inchangé). **Triangles** dans l'angle haut (27 nov., demandé) : bleu à gauche = toggle, violet à droite = gate (fenêtre :
  `VL.cell_band` ; web : `band=1,2g.1,3t` dans `web_meta`, classes CSS `band-t` / `band-g`) ; le vrai Launchpad n'affiche qu'une couleur.
  `mcr` (Launchpad → Scenario) = `id\tcibles\ttemps\tgst\tmode\tcase` ; Scenario : `H._as(m, mode)` (le rush vu avec le mode de la case, proxy),
  `H._cmode`, `H._lmode` (lu / écrit avec la disposition, suit la suppression d'une page) ; liste `on` = rushes toggle OU posés en toggle sur une case.
  **Un même rush sur plusieurs pads (27 nov., demandé)** : déposer un rush depuis le Scenario = **un pad de plus** (`VL.macro_drop` ne le retire plus de
  ses autres pads ; occupant d'une case visée → 1re case libre de la sous-page). **Un état par pad** : le proxy `H._as(m, mode, case)` porte `lid = id@case`,
  la pile `H._live` est indexée par `lid` (sinon id = déclenchement MIDI / scénario) ; liste `on` = jetons `id@case` (pads) et `id` (rush) ; le Launchpad
  allume un pad toggle si `on[id@case]` ou `on[id]`. Scenario : « LP c1.3+2 » (1re case + nombre d'autres pads), vérification du dépôt = un pad de plus.
  **Plus de mode global du rush (27 nov., demandé)** : les cases **T / G** de la liste du Scenario sont **retirées** (reste A ; ▶ en x0+66, nom en x0+92) ;
  le mode se règle **seulement par pad** (clic droit : Éditer le rush | Normal | Toggle | Gate) ; **pad sans mode = normal** (`VL.cell_mode`, `H._cmode`).
  **29 nov. : mode PAR DÉFAUT du rush** (demandé) : clic droit sur un rush de la liste du Scenario > « Mode par defaut (quand on le pose) » > Normal / Toggle / Gate
  (= drapeaux `m.toggle` / `m.gate`, s'applique à tous les rushes sélectionnés, rushes d'usine compris) ; `VL.macro_drop` donne ce mode au pad où on le dépose
  (`dm(id)`) ; chaque pad reste réglable à part (clic droit sur le pad) ; les pads déjà posés ne changent pas. Le même drapeau sert toujours au MIDI du rush.
  Migration une fois au démarrage du Scenario (`H._lmode_mig`) : le mode des rushes déjà posés est recopié sur leurs pads. Le drapeau toggle / gate du rush
  ne sert plus qu'au **MIDI du rush** (pas de case). Test `tools/ttogpad.lua`.
- **Toggles des sends = miroir** (demandé : « si j'active l'aux 1 dans L1 par un rush et que je vais sur L2 le rush est toujours actif ») : `H._mirror`
  inclut `aux1..aux4`, `from auxN`, `in auxN` ; `mac_active` lit l'état réel publié par le Launchpad (6100.. loopers, 6164.. entrées, 6228.. aux → looper)
  sur la cible du moment (sélection) : pad allumé seulement si le send du looper sélectionné est ouvert ; un appui inverse l'état réel.
  Tests `tools/tcellmode.lua` (Launchpad), `tools/taux_mirror.lua` (Scenario), `tools/tbands.js` (web, Playwright). Non testé dans REAPER.

## 27 nov. : page 1 du Launchpad = IN / LOOPER + sends C5-C8 (non testé dans REAPER)

- **B1 (ex FULL LOOP, qui reste au MIDI Learn / Twister) = IN / LOOPER** : la rangée du haut passe en **sélection des entrées** (IN1..IN8,
  vert ; groupe = couleur du groupe ; **in mute = bleu** comme la page 2). `S.top_in`, `VL.set_top_in`, publié en gmem **6063** (1 = entrées).
  Gestes comme les loopers : tap = sélection (`VL.select_input`), **appui long = in mute** (`VL.set_input_mute(k, "tog")` via `d.in_long` dans
  `VL.tick`), chord (entrée tenue + autre), Ctrl / HOLD (1re entrée libre = nouveau groupe), pad GROUP maintenu + entrée = entre / sort.
  **Groupes d'entrées** séparés (`S.in_group_of`, `VL.in_members`, `VL.in_assign`, `VL.in_chord`, mémorisés `nowundo_vl/in_groups`) ;
  pads GROUP en mode entrées = groupes d'entrées (`VL.in_select_group`). Sélectionner un looper en mode entrées ne change pas la source FX.
- **Cible des pads FX D5-D8 et sends C5-C8** = `VL.src_targets()` (source `S.fx_source` + son groupe, looper OU entrée ; pad GROUP tenu = sans groupe).
- **Rangée C** : speed / pitch ±12 retirés (MIDI Learn / Twister) ; **C4 = LINK** ; **C5-C8 = sends vers aux 1-4** (`aux_slot`, toggle ou gate,
  **PAGE 1 maintenue + pad = bascule du mode**, ExtState `VirtualLaunchpad_FX_Mirror/auxmode_<a>`) ; LED = état du send de la source
  (entrée : son réglage propre ; looper : gmem 6100..). `VL.aux_pad_apply`, `VL.aux_sel_cmd`.
- Commandes `NowUndo_VLcmd/q` : `topin_<on|off|tog>`, `auxsel_<a>_<on|off|tog>`. MIDI Learn : `act:top_in` (onglet Pages), `act:auxsel_1..4`
  (Output). Rush : **`inputs`** / `inputs on` / `inputs off` (toggle = miroir de gmem 6063), palette « Groupes / pages ».
- **RÈGLE DES SENDS (27 nov., FINALE, dite par l'utilisateur : « rien dans le looper : looper suit l'état des sends de ses inputs À LA LETTRE.
  Une fois que le premier rec est lancé tu touches plus à rien jusqu'au clear où tu enlèves tout. Et tu me laisses désactiver les sends »)** :
  looper **vide** (pas de boucle et pas en 7 / 1 / 8) = ses sends = ceux de ses sources (`VL.aux_follow_src` : entrées routées = réglage propre,
  loopers routés vers lui = leur send ; plus grand niveau ouvert par aux ; aucune ouverte = fermé). Sans aucune source routée : rien touché.
  **Dès le 1er REC lancé (état 7, 1 ou 8) et jusqu'au Clear : on ne touche plus à rien** (réglage à la main libre, fermer compris).
  **Clear** (passage boucle → vide, `VL.AUX.empty`) : tout est enlevé puis le looper suit de nouveau ses sources. Plus d'imposition looper → entrée,
  plus de copie au REC (`VL.aux_copy_on_rec` / `LPF.aux_imposed` inutilisés). Les essais intermédiaires du 27 nov. ont été retirés.
- **Correction du 27 nov. 18h (retour de l'utilisateur : « interdit de m'empêcher de faire quoi que ce soit, l'utilisateur est toujours prioritaire »)** :
  `VL.aux_follow_src` (sources = entrées ET loopers routés vers lui, confirmé 18h05 : « le looper doit transmettre les sends ») n'agit **que quand
  l'état d'une de ses sources change** (signature par source `VL.AUX.fsig`) ou au Clear : un réglage fait à la main sur un looper vide n'est plus jamais écrasé.
- **Le looper SÉLECTIONNÉ donne ses sends à ses entrées (27 nov., corrigé par l'utilisateur : « c'est pas à l'affectation, c'est le looper
  sélectionné qui donne son niveau d'aux »)** : `VL.aux_sel_give` : si le looper sélectionné a une boucle (ou un REC lancé), les entrées routées
  vers lui prennent EXACTEMENT ses sends (ouvert / fermé + niveau ; les aux que le looper n’a pas sont enlevées, réouvrables à la main) **au moment de la sélection et chaque fois que ses sends changent**
  (signature `VL.AUX.give`) ; entre deux, les entrées restent réglables librement. (L'essai « à l'affectation » `aux_route_pickup` est retiré.)
- **Correction du 27 nov. 18h30** (signalé : couper l'aux de IN1 le coupait aussi dans L1 qui tournait) : « vide » = drapeau collant `VL.AUX.busy[i]`,
  mis dès que l'état est 1..8 ou qu'une des 3 parts a une longueur (`LPF.aux_any_len`), retiré seulement au vrai Clear (état 0, plus aucune longueur,
  looper vivant). Avant : le test exigeait le battement `100+i` → un looper qui joue pouvait être vu vide et suivre ses entrées.
  18h40 : « vide » = ni REC lancé (1, 7, 8) ni longueur sur une part (un état 2..6 à vide reste vide), retour à vide sans exiger le battement.
- **27nov-diag1** (l'utilisateur : « dans REAPER le looper 2 a bien l'aux actif », banc OK) : source routée = routing du Launchpad **ou** envoi REAPER ouvert
  (`LPF.aux_routed`, routing fait à la main) ; doublons d'envois vers une même aux : `LPF.aux_get` = ouvert si l'un l'est, fermer les ferme tous
  (`LPF.aux_mute_dups`) ; diagnostic sans message `Dripsody_aux_diag.txt` (dossier de REAPER, écrit à chaque commande de send d'une entrée : état, longueur,
  busy, sources, sends de chaque looper, sends propres des entrées). Si le bug reste : demander ce fichier.
- **27 nov. 18h15 : SENDS AUX 100 % MANUELS (décision finale de l'utilisateur** : « une entrée qui va aussi dans L1 se retrouve avec l'effet de L1 et contamine L2,
  ça ne pourra jamais marcher ; on laisse l'utilisateur gérer ses affectations, sans rien automatiser »). Config `VL.config.aux_auto = false` (défaut) :
  plus de suivi des sources par un looper vide, plus de don du looper sélectionné aux entrées, plus de coupure des sends au in mute, plus de fermeture auto
  aux → looper (le refus d'ouvrir un envoi qui ferait une boucle de feedback reste dans `VL.aux_cmd`). Restent : pads C5-C8, rushes, MIDI Learn, 8Waves,
  fondus, publication 6100.., réglage fait dans REAPER adopté. `aux_auto = true` = ancien comportement (bancs `taux.lua`, `tinmode.lua`) ; banc du mode manuel
  `tools/tauxman.lua`. **Ne plus rien automatiser sur les sends sans demande explicite.**
- **30 nov. : 8Waves = noms d'effets des sends + COLONNE DES ENTRÉES** (non testé dans REAPER) : pastilles des sends = « n Nom » où Nom = **1er effet actif de la
  piste aux** (dans un container : son 1er effet ; préfixe `VST3:` / `JS:` / chemin / `(éditeur)` retirés, `VIS.track_fx_name`) ; sans effet = nom de la piste, sinon « Send n » ;
  colonne des sends élargie (80..140 px). **Colonne « ENTRÉES » à gauche** (choix de l'utilisateur : colonne à part, fond / cadre verts, cartes plus basses que les
  lignes des loopers et serrées en haut pour que IN n ne soit pas en face de L n ; masquée sous 640 px) : par entrée (pistes 2-9) VU de la piste, pastille INk + nom,
  **OUVERT / MUTE** (6050+k, clic = `inmute_k_tog`), **destination « -> L1 L3 »** (bits des masques 6010+L, affichage seul), **FX 1..4** (6040+k, clic = `fxin_k_s_tog`),
  **sends** nommés par l'effet (6164.., clic = `aux_in_k_a_tog`, glisser = niveau), cadre jaune = entrée sélectionnée (6062) ; clic sur le nom = **`selin_k`** (nouvelle
  commande du Launchpad → `VL.select_input`). `VIS.inputs`, `VIS.in_hit`. Test `tools/t8waves_inputs.lua` (14, écrit aussi `/tmp/w8/8waves.svg`).
- **Effet d'insert activé par une commande** (rush de la page 4 / scénario `fx_` / `fxin_`, web et 8Waves `fxg_`) : Twister → page Effets sur cet effet comme le pad
  (`VL.fx_nav_on`, sauf pages verrouillées `tw_lock`) ; désactiver par une commande ne change pas de page.
- `VL.BUILD = "27nov-manuel"` (une 2e ligne `VL.BUILD = "0.9.24…"` écrasait le marqueur depuis le début : retirée).
- Tests : `tools/tinmode.lua` (Launchpad), `tools/tinputs_rush.lua` (rush) ; taux / tcellmode inchangés OK.

## 27 nov. : 1er REC avec Pitch ≠ 0 = boucle ralentie (JSFX V3.27, corrigé)

- Signalé : 1er enregistrement avec Pitch +X → restitué ralenti, pas pitché, même en D. Cause : le 1er REC s'écrivait toujours à `rec_speed = varispeed`
  (pitch compris) ; en granulaire (Link off) la lecture n'avance qu'à Speed → boucle étirée (×2 pour +12) et pitch annulé. Maintenant :
  **A** = vitesse d'écriture = vitesse de lecture (varispeed en Link / Slicer / Cloud = son tel que joué ; Speed seul en granulaire = son pitché, tempo juste) ;
  **D** = écriture 1:1 (hors Slicer), la boucle est relue transformée (en Link : plus aiguë ET plus rapide). Banc `tools/trecpitch.py . v327.jsfx <0|1 = A|D> <link>` :
  avant 1,99 s / 217 Hz, après 1,00 s / 442 Hz (A et D, Link off) ; A Link on inchangé (220 Hz, 1 s) ; D Link on = 0,5 s / 442 Hz. Non testé dans REAPER.

## 27 nov. : In / Out pré-réglables sur un looper VIDE (JSFX V3.27 + scripts, non testé dans REAPER)

- Demande : « une longueur fictive quand les loopers sont vides pour pré-caler des valeurs de In / Out ». Choix validé : **fractions** appliquées à la fin du 1er REC.
- JSFX : `pre_s` / `pre_e` (fractions), longueur fictive `pre_L` = 1 000 000 ; looper vide (`length` 0, 1er REC compris) = les commandes d'édition +160
  (1 In seul, 5 fenêtre décalée, 2 Out seul, 3 Width, 4 pleine) agissent sur la fenêtre fictive (**même règle In / Out / Width**) ; publiée en
  `112000 + (looper*3 + part)*20` **+4** longueur fictive (0 dès qu'il y a une boucle), **+5** In, **+6** Width (unités fictives). **`+44/+45/+46` restent à 0**
  (rien d'autre ne croit qu'il y a une boucle). Fin du 1er REC (`finish_rec`) : fenêtre appliquée à la boucle puis oubliée ; Full Loop (cmd 22 / edit 4) et
  Clear d'un looper vide = remise à pleine boucle. **Quantize gardé** (`pre_q` / `pre_mw` : In / Out fictifs calés sur 1/divisions de `loop_quant`, largeur mini = 1 case).
- Scripts : fonction **globale `NU_IO(b, 44|45|46)`** (copiée dans Launchpad, Twister, MIDI Learn, Scenario, Twister_Web) = vraie boucle, sinon valeurs fictives.
  Utilisée aux endroits qui écrivent / affichent In / Out : Twister (`read_fb` 44/45/46 ; l'anneau « Clear = boucle / vide » de la page 9 lit la vraie longueur),
  MIDI Learn (`io_write`, page 1, reset), rushes `in` / `out` (`F.iolen/iost/iow`), Launchpad `loop_in_step`, pont web (`read_state`, `set_io`, reset).
  8Waves (signalé : « le réglage ne se reporte pas ») : une ligne vide affiche et fait glisser la fenêtre fictive (`NU_IO` dans le dessin, poignées et cadre comme une boucle). Tests `tools/tpreio.py` (JSFX), `tools/t8waves_preio.lua`. `VL.BUILD = "27nov-preio"`.

## 27 nov. : AUTO-REPLACE qui écrase la boucle sans jouer (JSFX V3.27, corrigé)

- Signalé (« auto replace écrase tout même quand aucun signal ne rentre ») : reproduit au banc (`tools/tautorep.py . <variante> <bruit> <seuil>`) avec un **souffle
  d'entrée à -34 dB** (carte Realtek, micro ouvert) et un **Auto Thresh bas** (0,01) : dans les passages calmes de la boucle, le souffle dépassait le seuil ET la
  boucle → la porte s'ouvrait et remplaçait (écart 0,43). Silence parfait : aucun problème (toutes variantes : base, pitch, D, link, speed, slicer, rev).
- Correction : **plancher de bruit de l'entrée** suivi en continu (`ar_ne` enveloppe, `ar_nf` plancher : descend en 50 ms, remonte en 2 s près du plancher, en
  30 s quand on joue ; départ 0,01) ; ouverture seulement si l'entrée dépasse aussi **le plancher + 10 dB** (`ar_nf * 3.16`), fermeture sous plancher + 6 dB.
  Banc : souffle 0,02 / seuil 0,01 → plus rien d'écrasé ; une note jouée remplace toujours (écart 0,8) ; seuil 0,15 et silence inchangés. Non testé dans REAPER.
- **Suite (19h15, demandé : « quand Auto est activé le Replace n'opère pas tant qu'aucun signal est détecté, comme avant »)** : la commande **9 (Replace)** venue du
  Launchpad / MIDI Learn / rushes passe maintenant en **Auto-Replace (état 5) si Auto est actif** (comme le bouton du JSFX « A-Rep ») ; re-appui (état 4 ou 5) = Play.
  Launchpad `L.replace` = état 4 ou 5 ; rush `replace` (`H.replace`, miroir) = état 4 ou 5. Banc `tautorep.py . auto` OK. Confirmé « ça marche » par l'utilisateur (19h19).
- **19h20 : porte d'Auto-Replace = BASIQUE (demandé : « remplacer par un signal plus grand ne marche pas, au bout d'un moment je dois rentrer de plus en plus fort ;
  signal détecté = on écrase »)** : ouverture dès que l'entrée dépasse **Auto Thresh** (`trans_sens`), fermeture sous -3 dB pendant 30 ms. **Retirés** : comparaison
  avec le niveau de la boucle (`ar_lp`, V3.20) et plancher de bruit (`ar_nf`, 19h05). Le souffle est géré par le réglage Auto Thresh. Ne pas remettre de comparaison.

## 29 nov. : RUSHES CONTINUS (macros sur un knob du Twister ou un CC) — non testé dans REAPER

- Demande : « charger des rushes dans les pages user du Twister et / ou les learner avec des contrôleurs continus, pour faire des macros avec des
  paramètres en continu ». Choix validé : **plages `a..b`** dans le texte du rush (ex. `l1 fb 0.2..0.9, l2 pitch 0..12, l3 cdens 1..0.3` ; plage à l'envers =
  le paramètre descend ; unités gardées `-12db..0db`). Un rush qui contient une plage = **rush continu** (`m.cont`, `H._iscont`, `H._crx`).
- Valeur du knob x (0..1) : ExtState **`NowUndo_Scn/cx_<id>`** (non persistant), écrite par le Twister ou le MIDI Learn, lue par le Scenario (`H._cx_poll`, ~30 Hz) :
  à chaque changement, seules les actions **qui ont une plage** sont rejouées (`H._cont_items` : compilations cumulées pour garder la cible des actions
  précédentes ; « l3 cloud, cdens 1..0.3 » ne relance pas le Cloud) ; les mises à jour en attente du même rush sont remplacées (dernière valeur gagne).
  Déclencher le rush (pad, push du knob, note MIDI) = tout le rush à la valeur actuelle du knob (1 si jamais tourné). Pump : ops `cont` = **3 boîtes de
  paramètres** (+180 / +195 / +197, `H._pbox`) et pas d'attente de 40 ms.
- **Twister** : page Custom 7a..7d, knob d'id **`rush_<id>`** (`CU.rx_get/rx_set/rx_fire`, `CU.rush_name`) : anneau = valeur, push = déclenche le rush, couleur cyan.
  **MIDI Learn** : menu d'un knob Custom = sous-menu « Rushes continus » (`CUL.rushes`, texte avec une plage) ; un rush continu appris sur un **CC** (bouton MIDI
  du rush, comme avant) écrit `cx_<id>` = valeur / 127 au lieu de le déclencher (`RL.binds[].cont`).
- Test `tools/trush_cont.lua` (Scenario, faux REAPER) : 5 contrôles OK ; trush_tgt / tdup / taux_mirror / trush_midi inchangés.

## Ce qui a été fait (session de nov. 2026, résumé)

- **JSFX** : V3.19 anti-clics ; V3.20 slicer précis, largeur Cloud = Stereo, Rec Density aléatoire, Auto-Replace par
  niveau ; V3.21 Cloud v2 (Size/Density/Agitation/Freeze/Diffuse) ; **V3.22** REC calé sur l'appui (pré-enregistrement
  depuis l'historique d'entrée + fin compensée, heure d'appui via gmem 950/951) ; **V3.23** compensation de latence
  aller-retour (overdubs écrits en arrière de la latence, 1er REC esclave tourné), longueur d'un fichier importé = valeur
  musicale **la plus proche** (1/8, 1/4, 1/2, n boucles).
- **Launchpad** : page web indépendante ; PAGE 2 / PAGE 3 = tap (aller) ou **maintien = page temporaire** (retour au
  relâchement, HOLD à la souris pareil) ; Ctrl/HOLD + clic = geste de groupe (1er looper libre → nouveau groupe, groupé →
  édite son groupe) ; ligne de statut sensible aux groupes ; doubles appuis Stop/Play (tout arrêter) et Restart (tout) ;
  pad D5–D8 sur slot vide = le sélectionne ; au Play de REAPER le curseur se cale sur l'horloge du maître (B2) ; rushes
  gate ON/OFF ; pads de rush qui clignotent en attente de synchro. Ports MIDI du Launchpad mémorisés par **nom** (`nowundo_vl/lp_in_name`,
  `lp_out_name`, choix du menu ; « Aucun » = détection auto ; port absent au démarrage = détection auto).
- **Web v4.0** : onglet Loopers (forme d'onde, In/Out au doigt, rangées B/A du Launchpad, modes, sliders Feedback /
  Dégradation / Output / Stereo, VU), navigation commune 8 pages Twister + 8 loopers sur tous les onglets, appeler un
  looper le sélectionne sur le Launchpad, envoi fiable numéroté, HOLD pour PAGE 1/2/3.
- **MIDI Learn** : Beat Repeat, Auto-Replace, Reset corrigé, double appui = action sur les 8 loopers (Clear → Clear All
  Full, Reset, Stop, Restart), modificateurs lus en état réel (plus de faux Alt), raccourcis **en pause pendant toute
  saisie de texte**, cumul clavier + MIDI. V3.25 : saisie détectée aussi dans l'éditeur de code JSFX / ReaScript
  (`KB.text_focus` : classe contenant « edit », ou fenêtre « Development Environment » / titre .jsfx .lua .eel).
- **Twister** : boutons d'effets du web = looper sélectionné + son groupe ; page 7 Custom : « Effet du slot (type) ».
  Page 4 Slicer réorganisée : C = Detect | Detect Hold | Pitch | Link ; D = Root | Release | **Scaler** (24 nov., rose, param 70,
  lu en `112000+…+3`) | **Dry/Wet**. Une case peut avoir sa couleur sur toute page (`spec.col` fenêtre / web, `spec.twc` Twister).
- **8 Panel** : import Adapter/Étirer dès qu'une référence existe ; étirement fait dans le script (Hermite) ; le 1er
  fichier fixe le tempo du projet (A2).
- **Scenario / Rushes** : rushes gate (appui = tel qu'écrit, relâchement = tout défait) ; éditeur avec champ texte,
  curseur, **assistant** (propositions en tapant, Tab/Entrée), palette par catégorie, `off` / `*` sur la dernière action,
  clic droit = action en off, Maj+E = boîte REAPER ; liste : Ctrl+C/X/V/D + clic droit ; titre par défaut = contenu ;
  « macros » renommées **Rushes** à l'écran.

- **Drop de groupe (V3.25, refait)** : `VL.drop_group()` / `VL.drop_tick()` dans le Launchpad, **pad B2 de la page 1** (à la
  place de QUANTISE IN/OUT, qui reste dispo par MIDI Learn / Twister), bouton DROP de l'onglet Loopers du web
  (`ACT,i,drop_group`), pédalier (`drop_group`), action MIDI Learn « Drop de groupe », `drop_group` dans `NowUndo_VLcmd/q`.
  Principe (corrigé : avant, piste « NU Drop » séparée = horloge décalée → saut + boucle bancale) : `NU_DropCapture` est
  posé **en bout de chaîne de la piste du looper cible** (même bloc audio = calage exact), la piste reçoit 2 canaux de
  plus où arrivent les sends post-fader des autres loopers (broches 3/4, gain 1/volume cible) ; tout est retiré à la fin.
  Il enregistre **un passage** de la boucle la plus longue (durée entendue =
  fenêtre / vitesse), effets des pistes et tous les modes compris, raccord fondu sur 10 ms. Puis la cible joue le mixdown
  à plat (vitesse 1, pitch 0, pas de reverse / slicer / cloud / BR / stereo, mix et out vol 100 %, fade 0), ses slots FX
  sont coupés, les autres loopers qui jouaient sont **effacés** dans le même bloc et le **groupe est supprimé**. Undo sur
  la cible = sa boucle d'avant. Les pistes d'effets aux (20-23) ne sont pas incluses (elles mélangent d'autres sources).
  Vérifié par `tools/tdrop.py` (effet sur la piste source, A en reverse, B granulaire, A vitesse ×2 : recalage de 16
  samples sur l'horloge, normal).
- **Rushes gate / toggle (V3.25)** : le **dernier rush actif gagne** (pile `H._live` dans le Scenario, clé = looper + mot).
  Activer = tel qu'écrit (plus d'inversion en toggle : un 2e BR ne coupe pas le 1er, la fraction devient la sienne) ;
  désactiver = chaque action reprend la valeur du rush actif le plus récent qui la porte, sinon défaut. Pad toggle allumé
  = rush dans la pile (et 1er mot vérifié sur le looper). Corrigé : `brf` au relâchement d'un gate revient bien à Free.
- **MIDI Learn (V3.25)** : **Ctrl + clic sur Learn = cumul** (le contrôleur garde ses autres fonctions) ; cible
  « Dry/Wet des effets (Slicer + Cloud + BR) » (`par:fx_mix`, champ `also`) ; écritures de paramètres sur 3 boîtes
  + file d'attente (`PQ`).
- **Mute de looper (V3.25)** : dans le JSFX (fondu ~5 ms, la boucle tourne, l'entrée n'est pas coupée, la piste non
  plus) ; action Launchpad `mute` (bascule, groupe), MIDI Learn « Mute », mot de rush `mute` / `mute off`, bouton MUTE
  (modes) de l'onglet Loopers du web. Pas de pad sur la page 1 (pleine).
- **Page 4 : couche Loop remplacée par « Rushes 2 »** (cases 65-128) ; 128 rushes max dans le Scenario. (Remplacé en V3.27 : sous-pages a..z.)
- **Co-enregistrement (V3.25)** : plusieurs loopers en REC sans synchro, sortie ensemble : le 1er qui sort devient maître ;
  un autre qui voit ce maître apparaître avec la même durée (±0,3 s) sort **avec lui** (même longueur, sync point 0,
  repart avancé du temps écoulé) au lieu d'attendre le tour suivant (`try_finish_rec`, `co_rec`, `tools/tcorec.py`).
- **Enregistrement en Slicer (V3.25)** : **Replace / Auto-Replace remplacent la tranche entendue, comme un Echoplex** :
  au début du remplacement l'écriture part de la tête du slicer, puis avance d'un bloc (vitesse de lecture) sans suivre les
  sauts du slicer (`slc_move`, `sw_on` / `sw_pos`) — avant, chaque répétition de la tranche réécrivait son début et il ne
  restait que la queue de la note. **Overdub** en slicer : écrit à la tête de fond (`slx_pos`, `slw_move`). La porte du
  slicer ne coupe plus l'écriture.
- **Appareils MIDI stricts (V3.25)** : une affectation ne répond **qu'à l'appareil sur lequel elle a été apprise**
  (MIDI Learn `dev_ok`, Twister, pédalier `matches(..., dev)`). Ancienne affectation sans appareil : lignes Twister (`tw:`)
  = Twister seulement ; autres = seulement les appareils déjà utilisés par au moins une affectation. Un appareil sans
  learn (ex. QuNeo) ne déclenche plus rien (il envoyait des Clear via des CC communs).
- **Nouveau REC (V3.25)** : un looper qui lance un nouvel enregistrement (REC sur vide, Re-Rec) termine le REC en cours
  d'un autre looper (> 0,3 s), qui attend son point de synchro puis joue (`tools/trec.py`). Un overdub ne le fait pas.

## Anciens problèmes (RÉSOLUS, confirmé par l'utilisateur le 21 nov.)

Launchpad muet à l'ouverture du MIDI Learn, Clear envoyés par le QuNeo, saut / boucle bancale du Drop, fractions du
Beat Repeat (1/16 vs 1/32) : **tous résolus**. Ne pas les rouvrir sauf nouveau signalement.

## V3.26 (18 nov.) : détection des slices « à l'oreille »

- Avant : les N slices = les N attaques au **volume brut** le plus fort (sans écart) → tout se regroupait dans la partie
  forte de la boucle ; une attaque noyée dans un fond (charley sur basse) n'était pas vue ; l'amorce de l'analyse lisait
  le début de la boucle à l'envers (`%` d'EEL2 sur un négatif) et pouvait retarder la 1re slice.
- Maintenant (`dt_*` dans le JSFX) : 3 bandes (< 150 Hz, médiums, > 2,5 kHz), suiveurs de crête, contraste en dB avec le
  fond (monte en 250 ms, redescend en 60 ms) **et** avec le niveau d'il y a ~25 ms (écarte trémolo / nappe qui enfle),
  seuil 6 dB, masquage 60 ms (la plus forte des deux reste). Choix des N : score = contraste (plafonné 30 dB) + un peu de
  volume, écart mini = moitié de l'écart moyen, bonus d'éloignement (à score égal la zone la moins couverte gagne).
  Coupe recalée sur la montée au-dessus du niveau qui précède (`odf_refine`).
- Test : `cd tools && python3 tdetect.py . <fichier.jsfx> tag [-v]` (scénarios : fort puis doux, basse + charley,
  crescendo, nappe avec trémolo).

## V3.26 : WARP (18 nov., étape 1 livrée, non testée dans REAPER)

- Comme le warp d'Ableton : les attaques (détection V3.26, **toutes**, pas la limite Slices) sont calées sur une grille
  (`warp_grid` 0..5 = 1/4 1/8 1/12 1/16 1/24 1/32, sur la boucle de chaque looper via `loop_beat_len`) avec une force
  (`warp_force` %). Entre deux attaques : étirement sans changer la hauteur (fenêtres de Hann 50 %, WSOLA ±5 ms, jamais de
  lecture au-delà de l'attaque suivante), 10 ms d'attaque jamais étirés, fondus de 3 ms aux raccords. Circulaire (raccord
  de boucle compris), longueur inchangée.
- **Non destructif précalculé** (choix de l'utilisateur) : original = couche d'historique `wp_orig`, version calée =
  couche suivante `wp_wsl`. ON/OFF = undo/redo internes en fondu (sans `sync_hard_resync`). Grille / force / In-Out
  changés (attente 250 ms) → recalcul depuis l'original dans la couche d'après, bascule, recopie dans `wp_wsl`.
  Toute nouvelle couche (overdub…) **fige** le warp (`warp_on` = 0). Undo / redo de l'utilisateur pilotent ON/OFF.
  Clear / changement de part = plus de warp. Calcul étalé sur les blocs (~0,5 s pour 4 s de boucle à 48 kHz).
- Protocole : commande `+48` = **38** (arg 0 bascule / 1 on / 2 off) ; paramètres `+180` **65** grille, **66** force ;
  état publié `+156` (0 off, 1 on, 2 calcul), `+157` grille, `+158` force. Sliders 65-67.
- MIDI Learn : action « Warp ON/OFF », paramètres « Warp : grille », « Warp : force ». Affichage « WARP 1/16 100% »
  en haut à droite de la forme d'onde du JSFX. **Dans la fenêtre du JSFX** (looper utilisé seul) : bas du panneau
  PLAYBACK = bouton Warp, bouton grille (clic = suivante), barre Force.
- Grille = **tempo de la boucle** (`loop_beat_len` : longueur / nombre de temps). Nombre de temps : bouton « Loop Beats »
  (Auto / 2..32), sinon Auto (libre ou maître : puissance de 2 × chiffre de mesure, tempo le plus proche de 112 ;
  esclave Host / d'un maître : déduit du tempo de référence). Le tempo de REAPER ne sert qu'à ce comptage.
- **EEL2 : les noms de variables ne distinguent pas majuscules / minuscules** (`wp_A` = `wp_a`). Le traducteur Python
  le fait maintenant aussi (tout en minuscules).
- Test : `cd tools && python3 twarp.py . <fichier.jsfx> tag [--play [-v]]`.
- (Corrigé plus tard, voir Beat Repeat) un Undo utilisateur à longueur égale faisait un petit clic au tour suivant.

## V3.26 : Cloud qui craque (18 nov.)

- Reproduit (`tools/tvoice.py`) : voix tenue forte + densité 95 % → les grains s'additionnent parfois en phase, crêtes
  au-dessus de 0,95 → écrêtage doux de sortie = craquements. Corrigé : **limiteur à anticipation 2 ms** sur la sortie du
  Cloud (seuil 0,8, `cl_lk` / `cl_lg`), le gain est atteint avant que le pic sorte de la ligne à retard. Le Cloud a donc
  2 ms de retard. Le banc simule maintenant le Cloud (adresses fixes 120 M ramenées dans `bench.py`), `tools/tcloud.py`.
- **Vraie cause des craquements (trouvée sur l'enregistrement de l'utilisateur)** : EEL2 ne distingue pas majuscules /
  minuscules → `cl_W` (somme des fenêtres) = `cl_w` (fenêtre du grain) et `cl_A` (attaque) = `cl_a` (agitation) depuis
  la V3.21 : le gain du nuage sautait à chaque grain. Renommés `cl_wsum` / `cl_atk`. **`tools/eel2py.py` met maintenant
  tous les noms en minuscules** (comme EEL2) : le banc reproduit le bug sur V3.25 (27 sauts / 4 s) et 0 sur V3.26.
  Aucune autre collision réelle dans le JSFX (les autres paires sont des locales de fonctions différentes).
- **Clics inscrits dans la boucle** (enregistrement utilisateur : 2 clics à 17 ms d'écart, au même endroit à chaque tour ;
  le Cloud les fait réentendre partout) : l'overdub démarrait / s'arrêtait d'un coup. Corrigé : **fondu de 5 ms à
  l'entrée et à la sortie de l'overdub** (`dub_pf` / `dub_g`, la sortie continue d'écrire 5 ms en baissant). Les boucles
  déjà enregistrées gardent leurs clics (à refaire). Constaté : Launchpad fermé = plus de clics en lecture normale
  (micro-overdubs involontaires depuis le Launchpad ? non confirmé).
- **Beat Repeat qui clique (18 nov.)** : reproduit sur une voix (`tools/tbr.py`). Causes : (1) au changement de fenêtre,
  la fenêtre « glissait » (`smooth_start/width`) et la tête rebondissait d'un bord à l'autre ; (2) le saut de la tête
  (recalage `sync_hard_resync` / repli dans la fenêtre) était sec. Corrigé : fenêtre posée d'un coup + **fondu 6 ms**
  (`xf_begin(xf_len_rs)`, voix fantôme) à chaque BR on / off / refresh, et tout recalage > 64 échantillons en lecture
  normale passe aussi par ce fondu (petit recalage = anti-clic `pd_arm`). En BR, chaque répétition a au moins 3 ms de
  fondu même si Fade = 0. Effet de bord voulu : l'ancien petit clic après un Undo (recalage au tour suivant) a disparu.
- **Warp + Beat Repeat (18 nov.)** : le BR change In/Out, qui entraient dans la signature du warp → recalcul sur la
  fenêtre du BR (« le warp se réinitialise »). Le warp utilise maintenant la fenêtre de la boucle (`wp_win_s/w` =
  `br_saved_start/width` pendant un BR). Vérifié dans `tools/twarp.py` (cas BR on/off : pas de recalcul, warp gardé).
- Signalé aussi : « en Link il ne suit plus la tête de lecture, le LFO doit avoir Pos comme centre » : pas reproduit
  (en Link le centre suit `pos`, le LFO oscille autour du centre) ; questions posées (Freeze ? curseur violet ? Twister ?).

## 19 nov. : clics = PC + raccord de boucle

- **PC de l'utilisateur** (MSI PRO B840, Ryzen 5 8400F, RTX 5060 Ti, Antelope Discrete 4 en USB, buffer 128) : LatencyMon
  montrait des DPC `Wdf01000.sys` de 2,7 à 4,2 ms (plus long qu'un bloc de 128) quand REAPER tournait. Réglé côté PC :
  Global C-state Control = Désactivé dans le BIOS (Overclocking > Advanced CPU Configuration > AMD CBS) ; après 20 min,
  pire DPC 0,85 ms (NVIDIA). Le trafic MIDI des scripts est faible (Launchpad ~27 msg/s, Twister diff ≤ 33 Hz).
- **Clic au raccord de la boucle** (enregistrement `clic.wav`, Fade = 0) : marche à chaque tour au même endroit. Corrigé :
  au départ du REC on garde les 5 ms d'entrée qui précèdent la boucle (`seam_capture`, historique `ih_*`), à la fin les
  5 dernières ms fondent vers elles (`seam_apply` au début de `finish_rec`, avant la rotation de latence). Pas en reverse /
  ping-pong / vitesse ≠ 1. Test `tools/tseam.py . fichier.jsfx <fade_ms>` ; tlat / tcorec / trec / tdrop / twarp inchangés.

## 19 nov. : bosses énormes avec Slicer + Beat Repeat (bug ancien, présent en V3.25)

- Enregistrement `clic2.wav` : bosse arrondie de 3 ms, 10× le signal, qui s'arrête net. Reproduit (`tools/tslc.py`,
  `tools/tslc2_combo.py`) : Slicer + BR ensemble → 45 sauts / 3 s, sortie collée à ±1. Cause : le Slicer envoie la tête
  hors de la fenêtre du BR (plusieurs fenêtres plus loin) ; le repli de `safe_pos` ne retirait qu'**une** fenêtre, `p1`
  était bloqué au bord et `frac = safe_pos - p1` valait des milliers → `hermite` extrapolait une cubique (jusqu'à 1e11).
  Corrigé : `hermite` borne `frac` à [0,1] (protège les 11 lectures) + vrai modulo pour `safe_pos` / `old_safe_pos`.
  0 saut dans toutes les combinaisons ; tbr / twarp / tseam / tcorec / trec / tdrop inchangés.

## 20 nov. : boucle en retard de la latence + saut à chaque mesure

- `clcic_decall_.wav` (clic à droite, boucle à gauche) : boucle **en retard de ~16 ms** (latence aller-retour non
  compensée). Cause : la rotation de latence V3.23 ne se faisait que si le 1er REC suivait une référence
  (`rec_ref_kind > 0`) ; un 1er REC **libre** (REAPER qui joue le clic) restait en retard. Corrigé : rotation de
  `lat_samps` pour tout 1er REC (`finish_rec`). Test `tools/thost.py . f.jsfx <lat> [host|libre]` → 0,0 ms dans les deux cas.
  `tools/tlat2.py` corrigé : le musicien de l'overdub joue sur les coups **réels** de la boucle (avant : positions codées
  en dur = non rotées) ; ancienne et nouvelle version donnent le même écart.
- `clcic_decall__gauche_ref_droite_looper.wav` : clic 117,4 BPM ; le looper joue des coups espacés de 499,3 ms (120 BPM)
  et saute de ~35 ms à chaque mesure de REAPER (2,044 s) = la boucle dure ~2,0 s au lieu de 2,044 → recalage Host à chaque
  mesure (le « saut sur la 1re attaque »). Cause non trouvée : questions posées (tempo REAPER, Master Sync, Speed, Loop Beats).

## V3.27 (21 nov.) : dub brut A / D (écrit par l'utilisateur) + bouton Mute

- Slider 68 `dub_raw` : **A** (0, « bande ») = overdub compensé d'origine (la couche ressort telle que jouée, sans le
  pitch / speed / reverse en cours) ; **D** (1, « brut ») = l'entrée est écrite à 1 sample par sample vers l'avant
  (`dub_raw_tick`, `raw_splat`) dans les zones d'accumulation du dub compensé, collée au bouclage de la tête
  (`dub_commit_begin`, ou à la sortie de l'overdub), puis relue transformée comme le reste. Seulement hors Slicer et
  seulement quand quelque chose est transformé (pitch / speed, varispeed, reverse) ; sinon chemin normal. Empilement =
  somme (poids plafonné à 1). Compensation de latence au départ de l'écriture (`wr_off`). Changement de mode = `dub_flush`.
- Carré **A / D** en bas à droite du panneau OUTPUT (394, 598). État publié en `+159`. Pilotage : commande **39**
  (0 bascule / 1 D / 2 A) et paramètre **67** ; MIDI Learn « Dub A / D (bascule) » + paramètre « Dub A / D » ; mots de rush `a` / `d`.
- Ajouté par Claude : bouton **Mute** du Transport (venu de la V3.26) ; parenthèses autour d'un `? :` à affectations
  (`rw_pos`, sens inchangé). Test `tools/traw.py . [0|1] [rev|speed]` : A = impulsion revient à sa place, D = relue en
  reverse / à la vitesse ; pas de NaN. Non testé dans REAPER.

## 21 nov. : MIDI des rushes + modèle de démarrage des rushes

- **MIDI d'un rush** : appris dans la fenêtre Rushes (bouton **MIDI** de la rangée ADD…▼, ou clic droit > « MIDI Learn de
  ce rush » ; Ctrl + MIDI = cumul ; Échap / re-clic = annuler ; clic droit > « Oublier le MIDI »). Rangé **dans le rush** :
  9e champ de la ligne `M` = `status:ch:d1@appareil` (`m.midi`, suit export / import / pages). Badge « MIDI » sur la ligne.
  Un contrôle = un seul rush (sauf cumul). **Écoute et déclenchement = script MIDI Learn** (`RL` : `RL.poll`,
  `RL.try_learn`, `RL.fire`) : demande `NowUndo_MIDILearn/rush_learn` = `id\ttemps`, réponse `rush_learned` =
  `id\tclé\ttexte\ttemps` (+ « pilote aussi : … » si une map du MIDI Learn a le même message). Appareil **strict**.
  Gate : appui = on / relâchement = off ; sinon 1 appui = 1 déclenchement (CC : passage au-dessus de 63). Envoi dans
  `NowUndo_Scn/mcr` avec **cible vide = sélection** du Launchpad et l'heure de l'appui (REC calé). Page du MIDI Learn :
  seulement « Rushes appris : N » dans la ligne d'aide. Test `tools/trush_midi.lua`.
- **Modèle de démarrage des rushes** (bouton **MODELE**, 5e de la rangée du bas) : ExtState persistant
  `NowUndo_Macros/model` = fichier de `Data/NowUndo_Macros/`. Démarrage : modèle s'il y en a un, sinon `_autosave.txt`,
  sinon la mémoire de REAPER (le fichier d'abord : un ExtState long peut être relu en partie). **Le modèle n'est jamais
  réécrit automatiquement** (choix de l'utilisateur) : menu « Enregistrer l'état actuel dans le modèle », « Recharger »,
  « Aucun modèle ».

## 21 nov. : SCENARIO + RUSHES fusionnés (une seule fenêtre)

- Plus d'onglets : **scénario à gauche** (`H._scn_draw`, largeur 38 %, 250..440 px), **rushes à droite** (`mac_draw`
  dessiné hors écran image 7 puis `gfx.blit`, souris décalée de `H._ox`) ; un clic dans un panneau lui donne le clavier
  (variable `tab` = panneau actif, liseré jaune). Fenêtre ≥ 1000 px à l'ouverture. Liste des rushes : 1 colonne si < 760 px.
- **Un pas = un rush** (`steps[i] = "@id"`) : GO / BACK lancent le rush (`H._run_step` → `run_macro`, cible vide =
  sélection du LP). Pas texte (anciens, fichiers importés) convertis en rushes perso « S<n> … » par `H._scn_conv`
  (réutilise un rush perso de même texte). Ajout : glisser un rush de droite sur la liste du scénario (`H._to_scn`) ou
  `+ SELECTION`. EDIT d'un pas = éditeur du rush. RETIRER / ▲▼ / → ITEM / VIDER. Capture du scénario (incrémentale) :
  chaque VALIDER crée un rush (`H._mk`) et l'ajoute comme pas. Timeline ON/OFF ; **piste = menu des pistes** (nom).
  Export : le fichier garde le texte des rushes (`# nom` au-dessus) ; Import : reconvertit. Exemple de scénario supprimé
  (l'ancien exemple enregistré est vidé). Test `tools/tscn.lua`.

## 22 nov. : looper seul = esclave d'un maître fantôme + Slicer bloqué sur 2 pas (JSFX V3.27 + MSV3)

- Signalé : looper ouvert **seul** (sans MSV3 ni Launchpad) → « MS: SLAVE » et Slicer qui ne joue que 2 pas. Cause unique :
  gmem garde l'état de la synchro tant que REAPER tourne → maître (`gmem[o]` = 1, id d'un looper disparu) dont l'horloge
  `[o+3]` est figée ; le Slicer (Slicer Clock = Master) suivait cette horloge (`mclk_trk`). Reproduit : `tools/tghost.py`
  (avant : pas -1 / 0 seulement ; après : le Slicer avance).
- Corrigé (@block, après le battement `130+i`, variables `gh_*`) : maître looper sans battement depuis 1,5 s → libéré ;
  Host libéré si le MSV3 a battu un jour (**`gmem[921]`** = battement du MSV3, ajouté au MSV3) puis s'est arrêté. Un looper
  **seul depuis 2 s** avec une boucle devient maître (`gh_want` : seulement au chargement ou après un fantôme ; un Unlock
  fait à la main n'est pas repris). Drop en autonome : pas possible (orchestré par le Launchpad), proposé : bouton
  « Resample » dans le JSFX.

## 24 nov. : page 9 « LOOPER » du Twister (réglages principaux du looper sélectionné)

- `CU.P9` (`CU.p9_build`, `CU.p9_cell` : cellules faites avec `CU_KNOBS` / `CU_BTNS`, règle de groupe `CU.set_group`, push
  `CU.fire`) ; `CU.page_cells(9)`. Disposition (rangées haut → bas, colonnes A..D) : **1** Volume | Feedback | Stereo (rouge) |
  Grain (rose) ; **2** Speed (push = Speed 1 + Pitch 0, boîtes +180 et +195) | Pitch (push = Link P/S) | Scaler | Grn Fade (rose) ; **3** In (push = Full Loop = reset In/Out) | Out (push =
  Out ↔ Width, `CU.p9w`) | BR Mix (push = Beat Repeat) | Quantize `io_frac` (push = Full Loop) (vert) ; **4** Rec Dens (push =
  REC) | Play (knob inactif, anneau = joue, push = Stop/Play) | Clear (knob inactif, anneau = boucle, push = Clear) | Auto
  Seuil (push = Auto) (rouge). Push non précisé = défaut du knob.
- Pages 1..9 partout : `fighter_page()` du Twister, `VL.set_fighter_page` (clamp 9), `twpage_9`, MIDI Learn (`FIGHTER_NAMES`
  + « Looper » → action « Twister page 9 (Looper) » ; pas d'aux pour la page 9), rush `go t9`.
- **Sélection d'un looper → page 9** si les pages ne sont pas verrouillées (`tw_lock`) : `VL.tw_follow_sel()` dans
  `VL.select_looper` / `VL.step_looper` (pas en miroir) ; MIDI Learn `fire_ui` sel_looper (sauf si l'action demande une page).
  Une action qui suit la sélection (REC, Slicer…) garde sa navigation auto (`VL.auto_twister` passe après).
- **Navigation auto vers la page 9 au lieu de la page 1 (Volume)** : REC / Re-Rec / Clear All (Full) / Reset Pitch / Speed,
  Slicer ou Cloud coupés, pitch revenu à 0, speed revenu à 1, plus aucun effet actif (`VL.fx_nav`) ; `VL.AUTO_TW` du
  Launchpad et `AUTO_TW` du MIDI Learn.
- Test : mock lupa (lectures, knob Volume, pushes REC 1 / Stop-Play 3 / Full Loop 22 / BR 33 / Auto 19, Out ↔ Width).
  Non testé dans REAPER ; la page web n'a pas de bouton 9 (elle affiche la page quand elle est active).

## 24 nov. : stretch = alignement des grains réparé + Grn Fade sur la lecture

- **Bug introduit le 23 nov.** (limite « pas de recherche au-delà de ×2,5 ») : un commentaire `//` posé au milieu de la ligne
  de naissance des grains cachait `rd_Wn = min(512, ...)` → `rd_Wn` jamais calculé → **alignement WSOLA de la lecture coupé**
  (bourdon à la fréquence des grains sur les notes graves, répétitions audibles). Réparé. Nouvel outil
  **`python3 tools/eelcomment.py f.jsfx`** (code caché derrière un `//` sur la même ligne) : à lancer avec `eelorder.py`.
- **Grn Fade** (`grain_fade`, 5..50 %) règle maintenant aussi le fondu des grains de **lecture** (avant : 2 % fixes, il ne
  servait qu'aux grains de l'overdub).
- Test `tools/tgrain.py . f.jsfx <pitch> <speed>` (note de 65 Hz, modulation d'enveloppe) : avant 6-16 %, après 0,1 % à
  40 ms, ~5 % à 80/150 ms dont 2-4 % viennent du raccord de boucle dans la mesure (même valeur sans transposition).
- Drop solo : le banc montre que la bascule remet déjà le pitch à 0 (`dr_install`) ; question posée à l'utilisateur.
- **Transposition par un autre contrôleur** (signalé : entrée MIDI de la piste du looper = piano canal 9, mais le QuNeo canal 1
  transposait) : les **envois** créés par le Launchpad (entrées → loopers, looper → looper, drop) transportaient le MIDI
  (défaut REAPER) et contournaient l'entrée MIDI de la piste. Maintenant `LPF.send_nomidi` met `I_MIDIFLAGS` = 31 (MIDI
  coupé) à la création **et** sur les envois existants (`ensure_send` / `set_send_open`, repassé au démarrage par
  `VL.apply_routing()`). Envois faits à la main dans REAPER : non touchés.

## 23 nov. : clavier MIDI = sélection + transposition en lecture + SCALER (JSFX V3.27, Launchpad, Scenario)

- **Sélection** : le Launchpad publie `gmem 6060` = masque des loopers visés (bit i-1 = looper i sélectionné ou dans le
  groupe du sélectionné) et `6061` = heure (`VL.sel_publish`, pas en miroir). Le JSFX n'accepte les notes (sampler à
  l'arrêt **et** transposition en lecture) que si son bit est là ; rien publié depuis 3 s (pas de Launchpad) = tout accepté.
  Les note-off passent toujours.
- **Transposition en lecture** (états 2..6) : notes tenues dans `kb_held[128]` ; la plus grave règle **directement le
  bouton Pitch** (`pitch = sc_snap(note - sampler_root)`, C3 = root 48 = 0) ; au relâchement la hauteur **reste**
  (choix de l'utilisateur). Mono pour l'instant (voix d'harmonie : étape 2, gratuites tant qu'une seule note).
- **SCALER** (slider73 `pitch_scale`, bouton-menu sous Speed dans PLAYBACK, 16,328) : 0 Free, 1 demi-ton, 2 par ton,
  3 penta, 4 majeure, 5 min harm, 6 min mel, 7 diminuée, 8 augmentée (0 3 4 7 8 11), 9 octave. Masques 12 bits
  (`sc_mask`), tonique = hauteur d'origine de la boucle (Pitch 0). `sc_snap` (degré le plus proche), `sc_step` (cmd 21 :
  cible calée, sinon degré suivant). Bouton Pitch du JSFX : tourne librement (`pitch_ui_raw`), affiche la valeur calée.
  Param **4** (Twister, MIDI Learn, web) = calé ; param **69** = pitch **absolu** (rushes) ; param **70** = gamme.
  Changer de gamme par param 70 ne recale pas le Pitch (un rush garde sa valeur) ; le menu du JSFX, si.
  **Pitch Spread** Slicer / Cloud en gamme (`sc_spread`, sauf Free / Octave = sauts d'octave d'origine) : proportion
  min(1, 2×%) des slices / grains, hauteur au hasard dans ±24×% demi-tons calée sur la gamme ; regénéré au changement.
  Publié en `112000 + (i*3+part)*20 + 3`. Knob **« Scaler (gamme) »** dans `CU_KNOBS` (param 70, offset de lecture `"x3"` =
  zone supplémentaire, lu par `CU.rd` dans le Twister, affiché par nom) : posable sur la page 7 Custom.
- Rushes : `pitch` → param 69 (absolu, `pitch 3.5` = 3,5) ; mot **`scale`** 0..9 ou `free demi ton penta maj mharm mmel
  dim aug oct` (`H._scnames`, palette « Niveaux »). Test `tools/tscale.py . v327.jsfx` (midirecv simulé par une file).

## 23 nov. : page 7 Custom du Twister = 4 sous-pages 7a..7d

- Sous-page courante : ExtState persistant `nowundo_vl/tw_cu_sub` (1..4). Assignations : `NowUndo_MIDILearn/custom` (7a,
  inchangé) et `custom2` / `custom3` / `custom4` (7b..7d), toutes dans le modèle du MIDI Learn (`TPL_KEYS`) et rechargées par
  le Twister (`CU.model_boot`). Twister : `CU.sub()`, `CU.ext(sub)`, `CU.cells()` (cache par sous-page) ; fenêtre : boutons
  a b c d en haut à gauche + « Custom 7b ». MIDI Learn : groupes « Custom P7a..P7d » (ids `cu:` = 7a, `cu2:`..`cu4:`),
  `CUL.parse(sub)` ; actions « Twister page 7a..7d » (`fighter:7a`..) ; « Twister page 7 » déjà en page 7 = sous-page
  suivante. Launchpad : re-appui sur le pad Twister 7 = suivante (`VL.tw_cu_sub`), commande `twpage_7_<k>`. Rush :
  `go t7b` (`H._go`, palette). Non testé dans REAPER (syntaxe + locales vérifiées seulement).

## 23 nov. : craquements en STRETCH (vitesse / pitch granulaire sans Link), temps réel seulement

- Signalé : stretch actif = craquements en direct, CPU moyen bas (LatencyMon OK), l'enregistrement de la sortie dans REAPER
  est propre → décrochages temps réel (blocs de 128 en retard), pas un défaut du son. Cause probable : recherche WSOLA
  faite **d'un coup à la naissance de chaque grain** (`rd_pick` lecture ~19 500 lectures, `wg_pick` overdub ~74 000
  produits) ; plusieurs loopers dans le même bloc = bloc trop long.
- Allégé : `rd_pick` 1 point / 8, pas de 8 + affinage ±7 (~5 600) ; `wg_pick` → `wg_sc` + pas grossier pour ~12 000
  produits + affinage (~19 000). Banc : même sortie (`tools/tstretch_q.py`), blocs > 4× la médiane 15 → 0
  (`tools/tcpu.py . v327.jsfx gran`). **Non confirmé dans REAPER** : si ça craque encore, regarder le « RT CPU / longest
  block » du Performance Meter et essayer un buffer de 256.
- Suite (vidéo de l'utilisateur : L1-L4 à ×10, pitch +0,5, 128 samples → trous de bloc + craquements) : **pas de recherche
  WSOLA au-delà de ×2,5** (`abs(pos_step) < 2.5`, ~83 recherches/s/looper à ×10 pour un gain nul) ; **clic au passage
  ×1 → ×10** (3 sauts dans le signal, `tools/tstretch2.py`) : moteur au repos = aucun grain, ~12 ms de trou pendant le fondu
  puis 1er grain normalisé par `total_w` ≈ 0 = plein volume d'un coup → `spawn_timer` forcé quand `grain_mix` = 0 (1er grain
  dès le démarrage) + `total_w = max(total_w, 0.35)`. Banc : 0 clic sur 1→10, 10→1, 1→0,25.
- **Cloud, 4 loopers** : RT longest-block **5,04 ms** pour 2,90 ms (128 samples à 44,1 kHz) = décrochages. Fenêtre des grains
  lue dans `lut_cos` interpolée au lieu d’un `cos()` par grain et par sample (même son à −108 dB, `tools/tcloudcpu.py`) ;
  gain réel dans REAPER inconnu (le banc Python ne mesure pas le coût EEL2). Un « hold » de 248 ms = rechargement du JSFX,
  pas le calcul : remettre le hold à zéro avant de mesurer.
- **Conclusion (mesures de l'utilisateur)** : 4 loopers en lecture simple = 4,34 ms, 1 looper ≈ 3,5 ms, et **2,68 ms sans
  ses plugins Roland Cloud** (piste « rodhes ») → le dépassement venait surtout des plugins Roland, pas de NowUndo.
- Ajouté : **mesure intégrée** du temps de calcul par bloc dans le JSFX (`pf_*` : `@block` → dernier sample du bloc),
  bandeau du haut « CPU bloc max x / y ms (analyse | freeze | warp | drop | import | cloud | stretch | overdub | rec) »,
  vert < 50 %, orange < 100 %, rouge ≥ durée du bloc ; clic = remise à zéro ; publié en `112000 + i*60 + 1` (ms) / `+ 2`
  (tag). Libellé du bandeau passé de « V3.26 » à « V3.27 ».

## 23 nov. : Clear du maître = la synchro reste verrouillée (JSFX V3.27)

- Demande : Clear du looper qui a verrouillé la synchro ne doit **pas** la libérer ; elle ne s'arrête que par unsync /
  Unlock manuel ou quand **plus aucun looper** n'a de boucle. Avant : `do_clear` remettait `gmem[o]` à 0.
- Maintenant (`ck_keep(p)`, `ck_others()`, `ck_active(p)`, variables `ck_on/len/pos/cyc1..3`) : au Clear, si un autre looper
  vivant a une boucle, le looper effacé **garde l'horloge** de la part (même longueur, même phase, publiée en
  `gmem[o+2..4]` à chaque sample, dans `@sample` après les horloges des parts) ; sinon libère. Fin : `gmem[o]` changé par
  quelqu'un (Unlock, unsync) ou plus aucune boucle (`@block`). S'il réenregistre sur cette part, il se cale sur l'horloge
  gardée comme un esclave (`is_self` annulé dans `rec_ref_capture` / `try_finish_rec`). Test `tools/tclearsync.py` (Clear
  de L1 maître : verrouillé, horloge qui tourne ; L1 réenregistre 1,3 s → 2 s calé ; tout effacé → libre ; Unlock → libre).

## 22 nov. : looper seul à la souris (Mac) : boucle décalée vers la droite

- Signalé : en autonome (sans Launchpad), à la souris sur Mac, la boucle a la bonne longueur mais son contenu est en
  retard (silence au début), relecture « pas instantanée ». Causes : (1) le clic sur REC n'a pas d'heure d'appui (le
  Launchpad l'envoie en gmem 950/951) → pas de pré-enregistrement ni de fin ramenée au clic ; (2) la latence aller-retour
  n'est fournie que par le Launchpad (gmem 955/956) → pas de rotation de latence.
- Corrigé : `ui_rec_t` = heure du clic sur REC (entrée et sortie) → `rec_lag_pend` (≤ 0,1 s) dans `rec_cmd` ;
  **slider70 `lat_own`** (-1 = Auto = Launchpad, sinon ms) = bouton **« LAT auto / LAT n ms »** (menu) dans le panneau
  OUTPUT (VU raccourcis à 300 px). Test `tools/tstart2.py . v327.jsfx <retard_clic_ms> <latence_ms> <LAT>` (latence 30 ms,
  LAT 30 → 1er son à 0 ms ; LAT auto sans Launchpad → 30 ms). `tools/tstart.py` : REC + son simultanés → 0 ms.
- **Bouton CAL (23 nov.)** sous LAT (panneau OUTPUT, 330, 592) : 8 clics (2 kHz, 1,5 ms, 0,6) joués **à la place de la
  sortie** du looper toutes les ~0,47 s, retour écouté à l'entrée (bruit de fond 120 ms avant, pic dans les 300 ms
  après) ; délai = pic − milieu du clic ; tri, médiane, ≥ 3 retours à ±1 ms → `lat_own` (LAT) ; sinon message (retours
  incohérents / non entendus) et LAT inchangé ; re-clic = annuler ; message 8 s sur la ligne d'aide du bas. Mémoire
  `cal_d = sm_r + 528` (16 cases). Mesure l'aller-retour réel (pilote + effets après le looper + air). Test `tools/tcal.py`
  (23 ms → 22,9 ; 47,3 ms faible → 47,4 ; trop faible → « non entendus »).
- **Calibration partagée** : `gmem[958]` = ms mesurés, `gmem[959]` = date (`time()`) ; sliders 71/72 `cal_sv_ms` /
  `cal_sv_d` (sauvés avec le projet, la plus récente gagne, republiée au chargement) ; LAT « auto » = calibration si
  présente, sinon Launchpad (955 + 956) ; après CAL le looper repasse en Auto ; menu LAT : « Oublier la calibration ».
  Test `tools/tcal2.py`.
- Si le décalage reste grand : piste du looper armée avec monitoring (sinon REAPER calcule les effets en avance,
  « anticipative FX », et le retard dépasse la latence de la carte).

## 21 nov. : FILTRE de la liste des rushes + clic sur « LP c1.3 »

- Bouton **FILTRE ▾** en haut de la liste (à côté de `< RUSHES … >`), menu `gfx.showmenu` : **Page du Launchpad** (toutes /
  pas posés / 4a..4z avec le nombre de rushes) et **Cible** (toutes / **ciblés** = cible écrite `l1`, `l2/l3`, `g2`, `in1`,
  `l3 to g2` / **all** = `all` écrit ou case A / **non ciblés** = sélection du LP ; `go`, `g(2)`, `sync` = non ciblés).
  Les deux se combinent ; bouton bleu avec le résumé + `×` pour tout afficher. `H._flt`, `H._tclass` (cache par texte),
  `H._view()` (indices affichés), `H._vpos` ; flèches, Maj+clic, Ctrl+A, glisser suivent la liste filtrée ; le numéro de
  ligne reste celui du rush.
- **Clic sur « LP c1.3 »** d'un rush : la page 4 du Launchpad passe sur cette sous-page (`p4page_k` dans `NowUndo_VLcmd/q`,
  va aussi en page 4) et les boutons LAUNCHPAD PAGE 4 du bas la gèrent (`H._show_pg`). Test `tools/tflt.lua`.

## 21 nov. : `*` quantise sur le cycle du looper (demande de l'utilisateur)

- `*` = prochain début de cycle **du looper visé** (sa position +47 dans In/Out, sens de lecture compris : en reverse le
  cycle entendu repart de Out) ; `*1/4`, `*1/8` = prochain 1/4, 1/8 de cycle ; `*2` = 2e début de cycle (`*0.5` permis,
  `H._qparse`) ; boucle en cours de création (longueur 0 ou état 1 = 1er REC) : **immédiat** (sortie de REC comprise).
  Avant : point de synchro de l'horloge maître + grille globale gmem 99. `sync_ready` mesure l'avance (cycles/s) et part
  un peu avant le point (latence script) ; looper arrêté (position figée 0,6 s) = part quand même. Éditeur : OFF / `*`
  gardent le suffixe. Test `tools/tstar.lua`.

## 2 dec. : `*` sur un looper VIDE = cycle du MAITRE (Scenario, non teste dans REAPER)

- Demande : « si le rush est execute alors que le looper est vide c'est la longueur du Master qui fait foi » (ex. `rec, rec off *2` = 2 cycles puis sortie).
  `sync_ready` : looper vide (longueur 0, ou etat 1 / 7) **et** maitre sur sa part (gmem `so` = 1 ou 2, periode `so+2` > 0) :
  vide et pas en REC = grille du cycle du maitre (phase `so+3` / periode) ; **1er REC en cours** = compte depuis le depart du REC (heure de l'appui
  950 / 951, ou le moment ou l'etat 7 passe a 1) et envoie la sortie `qv × periode` plus tard, 30 ms avant (la sortie du JSFX s'arrondit au cycle
  superieur, `calc_sync_len`) ; etat 7 = on attend. Pas de maitre = immediat comme avant. Test `tools/tmaster_star.lua` (4) ; tstar inchange.
- Les actions qui suivent un `*` attendent leur tour (file par looper) : `rec, rec off *2, rev` = reverse juste apres la sortie, pas besoin de repeter `*2`.
  Corrige : le delai d'abandon (3 s) d'une action sans `*` compte depuis son arrivee en tete de file (`op.th`), avant elle etait jetee au bout de 3 s d'attente.

## 21 nov. : rushes d'usine = ROM + ordre de la liste

- Usine (64 RC-505 + 64 Effets, `H._fdefs`) : **lecture seule** (`m.rom`, 10e champ `R` de la ligne `M`, le Launchpad
  l'ignore) : pas d'effacement / édition / nom / couleur / T-G-A / déplacement (`H._ro`) ; MIDI Learn, pose sur le LP et
  Ctrl+D (copie perso) permis. Au chargement (`H._rom_fix`) : anciens rushes d'usine reconnus à nom + texte d'origine,
  manquants recréés (non posés) si la migration est faite (`fx_page` = 1). Ordre (`H._msort`, appelé par `mac_save`) :
  perso d'abord (ordre choisi), puis usine dans l'ordre fixe. Lignes d'usine : fond gris-bleu, « ROM » à la place de ×.
  Test `tools/trush_rom.lua`.

## 21 nov. : onglet Rushes réorganisé (l'utilisateur : « aucune hiérarchie »)

- Haut, au-dessus de la liste (`LY = LIST_Y + 30`) : `< RUSHES 1-64 sur 134 >` à gauche, `● CAPTURE` (`■ VALIDER` en
  capture), `+ NOUVEAU`, `EDIT` à droite. Bas, sous petits titres : **RUSH SELECTIONNE** (NOM, COULEUR, MIDI, ▲, ▼) |
  **FICHIER** (EXPORT, IMPORT, MODELE) ; **LAUNCHPAD PAGE 4** (`<` sous-page `>`, + PAGE, RENOMMER, SUPPRIMER, VIDER,
  RETIRER SEL.). Plus de gros boutons. Tient en 620 px. Reverse du Drop : `dr_tau` −1 en reverse (calé sur `sync_expected`).

## 21 nov. (corrigé) : DROP garde TOUT depuis DROP ON

- Première version ON / OFF = seulement le dernier cycle : **faux** (l'utilisateur veut tout ce qui a été joué). Maintenant :
  `NU_DropCapture` écrit tout linéairement (échantillon n en `LD_BASE+16 + n mod LD_MAXN`, publie `392` = instant du cycle
  au départ, `397` = n) ; la cible recopie au fil de l'eau à l'index `début + n` de la couche suivante ; DROP OFF fixe
  K = tours entiers jusqu'à la fin du tour en cours ; bascule quand n ≥ K + X ; repliage (index ≥ K → début) et raccord
  fondu de la fin (n = K..K+X-1) vers l'amorce (n = 0..X-1). Nouvelle longueur = K (multiple du cycle → synchro gardée).
  Place max = couche d'historique (~83 s à 48 kHz) : presque pleine sans DROP OFF → bascule sur les tours complets.
  L'ancien raccord par gmem 390/391/113000 n'existe plus.

## 21 nov. : DROP ON / OFF + drop fidèle en Slicer (JSFX V3.27 + NU_DropCapture refait)

- **Demande de l'utilisateur** : 1er appui DROP = la capture démarre ; 2e appui = bascule au **prochain début de cycle**
  (choix du moment laissé au musicien) ; appui long sur B2 = annuler (`VL.drop_cancel`). Pad : clignote (`armed`) pendant la
  capture, fixe après DROP OFF. MIDI Learn / web / pédalier appellent `VL.drop_group` = même bascule ON / OFF.
- `NU_DropCapture` tourne **en continu** sur un cycle (index = instant du cycle donné par la cible) et publie `392` (prochain
  index), `397` (nb écrit), `391` (X = 10 ms), `390` = jeton quand les X valeurs écrasées avant le début du cycle sont gardées
  (gmem `113000+k` / `114000+k`). La cible **recopie au fil de l'eau** dans la couche d'historique suivante (choisie à
  l'armement ; un nouvel état d'historique = annulation) ; DROP OFF = `380 = jeton + 0.25` → la cible bascule seule au début
  de bloc où son horloge repasse par 0 (dès qu'un cycle complet est recopié), fond la fin du cycle vers ce qui précédait son
  début, publie `jeton + 0.5` ; les sources s'effacent en voyant cet accusé ; le script coupe ensuite les effets de la piste
  cible (~1 tick de script de double effet), retire sends / capture, supprime le groupe. Commande 36 = sans effet.
- **Slicer** : durée = un cycle de l'horloge du looper (`length`, ou `mclk_len` si le slicer suit le maître), phase =
  `master_pos` (ou `mclk_pos`) + 2 (mesuré). Avant : largeur / vitesse « pitchée » (128 145 au lieu de 96 000 en pitch −5) et
  phase prise sur la tête du slicer (boucle décalée). `VL.drop_period` : slicer = longueur.
- Test : `tools/tdrop.py . [base|arev|speed|gran|solo|slc|slcp]` (protocole ON / OFF ; slc/slcp : après la bascule, A rejoue
  exactement le dernier cycle capturé au même instant).

## 21 nov. : DROP SOLO

- `VL.drop_group()` : **sans groupe sélectionné** (ou groupe où un seul looper joue) = drop du looper seul : il enregistre
  un passage de ce qu'il fait entendre (vitesse, reverse, slicer, cloud, effets de sa piste) puis le rejoue à plat ; aucun
  send, rien d'effacé, le groupe éventuel est **gardé** (`R.g = 0`). Même pad B2 / bouton web / MIDI Learn / pédalier.
  Test `tools/tdrop.py . solo` (A seul en reverse : écart 0 après la bascule, B intact, Undo OK).

## 21 nov. : page Cloud du Twister refaite + LFO Random / Smooth (JSFX V3.27 en place)

- Page 5 (disposition de l'utilisateur), A en haut : **A** Pos (push = Link/Free) | Density | Size | Agitation ;
  **B** Spread | LFO forme (Sine / Saw / InvSaw / **Random**) | Rate | Depth ; **C** Width | Diffuse (push = **Freeze**) | **PSpread** (23 nov., param 35, 0-100 %) |
  **Smooth** ; **D** - | - | **Scaler** (24 nov., rose, même case que la page Slicer, `scaler_cell()` partagée) | Dry/Wet. Push = valeur par défaut ailleurs. PSpread (pitch) retiré de la page (reste en page 7
  Custom / MIDI Learn). `SCN.P5` (capture du Scenario) suit la nouvelle disposition.
- JSFX : forme 3 = Random sample & hold (`cl_lfo_rnd` tiré à chaque période) ; Smooth (`cloud_lfo_smooth`, param 68) =
  glissement à un pôle, constante = Smooth × demi-période (`cl_lfo_sm`). Mot de scénario `clfoshape` 0..3. Test `tools/tlfo.py`.

## 21 nov. : 8Waves interactif

- `NowUndo_8Waves.lua` (table `UI`, géométrie des lignes dans `VIS.R[i]`) : **clic rapide** (< 0,4 s, sans glisser) sur la
  forme d'onde = sélection + **tap du pad de statut** (2e rangée du LP : `VL.status_pad_tap`, groupe compris) ; clic sur
  l'étiquette ou les VU = sélection seule ; **Ctrl + clic** = geste de groupe (1er clic : looper libre → nouveau groupe,
  groupé → son groupe ; clics suivants Ctrl tenu : entre / sort) ; **flèches haut / bas** = looper actif précédent / suivant ;
  **glisser** : poignées In (commande d'édition 1) / Out (2), milieu de la fenêtre = déplacer In/Out (5) ; Cloud : milieu de la
  zone des grains = position (param 38, passe en Free param 37 par la boîte +195), bords = Spread (param 28 = demi-largeur /
  demi-fenêtre). Curseur souris selon la cible. Écran tactile : REAPER ne donne qu'un seul pointeur (pas de multi-doigts).
- Launchpad, file `NowUndo_VLcmd/q` : `sel_<i>`, `stap_<i>`, `ctrlgrp_<i>_<1|0>` (`VL._w8g` = groupe du geste en cours).
- Tests : `tools/t8waves_ui.lua` (gestes → commandes / écritures gmem), `tools/tlp_8waves.lua` (Launchpad en `VL_TEST`).

## 21 nov. : ping-pong qui restait en reverse (JSFX V3.27, corrigé en place)

- Symptôme : PP activé (rush ou Launchpad) = parfois juste du reverse, un coup sur deux selon le moment de l'appui.
  Cause : au rebond du début, le recalage sur l'horloge (`is_normal_playback && wrapped`, écart ~1 sample avant que le
  maître boucle) sautait à l'équivalent « modulo » = l'autre bout de la fenêtre → nouveau rebond → reverse pour toujours.
  Corrigé : en ping-pong le recalage reste du côté de la tête (`pos - sync_dev` borné) ; PP on/off remet `ping_pong_dir = 1`.
  Test `tools/tpp.py` (4 activations : toutes rebondissent) ; thost / tseam inchangés.

## 21 nov. (suite) : liste des rushes en pages, bouton POSER, palette après une cible

- Liste de l'onglet Rushes = **pages de 64** (2 colonnes × 32, `H._lp`, boutons `< LISTE n/N >` en haut à droite) ; un rush
  sélectionné / créé ouvre sa page (`mwant`). Avant : seuls les 64 premiers étaient visibles.
- Bouton « → LAUNCHPAD » **supprimé** (jugé superflu ; CAPTURE pleine largeur) ; rangée des pages = « LAUNCHPAD PAGE 4x ».
- **Clic droit sur un pad de la page 4 du Launchpad virtuel** : case vide = le Scenario (rouvert s'il était fermé) ouvre
  l'éditeur de nouveau rush, le rush validé est posé sur cette case (`ED.cell`) ; case occupée = édition du rush.
  Protocole : `NowUndo_Scn/lp_new` = `case\tid (0 = vide)\ttemps` → `H._lpreq` traité dans `main`.
- **Glisser un rush vers le Launchpad** : le Launchpad refusait toute case > 64 (reste d'avant les sous-pages) → impossible de
  déposer ailleurs qu'en 4a. Corrigé (limite 26 × 64 ; hors d'un pad = 1re case libre de la sous-page affichée). Le Scenario
  vérifie 1,5 s après (`H._dropchk`) et dit « posé en c1.3 » ou « le Launchpad n'a pas pris le rush ».
- **Rush toggle `a` / `d` = interrupteur A / D** : `mac_check` réécrit un toggle `a` (ou `l1 a`, `all a`, 1re action) en `d` ;
  pad allumé = **D**, miroir de l'état réel (`H._mirror`). Test `tools/trush_ad.lua`.
- Palette de l'éditeur : rangée **« Cible »** (l1..l8, g1..g4, all). Cible cliquée après une cible seule = combinée
  (`l1` + `l3` → `l1/l3`, `all` remplace) ; puis le mot d'action est collé par une espace (`l1/l3 rec`).
- `ED.add` : après une cible seule (`all`, `l3`, `g2`, `in1`) ou `… to`, le mot de la palette est collé par une espace (`all a`), plus par une virgule.

## 21 nov. : page 4 = pages de rushes, `to g`, `go`

- **Page 4 du Launchpad = sous-pages de rushes a..z** (couches `rp1`..`rp26`, `VL.p4_moff()`, menu = pages existantes
  avec leur nom, PAGE 4 = page suivante). **Couches Effects / Groups / RC-505 / Rushes / Rushes 2 retirées.**
  Pages créées / nommées / supprimées / choisies dans le Scenario (onglet Rushes : `<` `PAGE 4x (n/64) v` `>` `+ PAGE`
  `NOM PAGE` `SUPPR PAGE` ; « → LAUNCHPAD » pose dans la page affichée ; « VIDER LA PAGE »). `H._pages`, `H._pg`,
  `H._pg_*`, lignes `P` ; 26 × 64 rushes max. Supprimer une page : ses pads sont retirés, les suivantes remontent.
- **Migration (une fois, set sans ligne `P`)** : page a = **RC-505** en 64 rushes (`H._rc505` : `l<n> rec` / replace / rev /
  pp / slicer / cloud en toggle, `l<n> clear` / `restart` simples ; bas → haut comme avant), anciens Rushes → b,
  Rushes 2 → c (cases +64). Import d'un ancien fichier : pages déduites des cases, sans RC-505.
- Mots : **`l3 to g2`** (groupe, exclusif ; `to g0` = sans groupe ; sans cible = sélection ; toggle / gate OFF = sort
  du groupe ; pad toggle allumé = membre) → `grp_` / `grpoff_` ; **`go lp 2`**, **`go 4c`** / `go lp 4c` (sous-page),
  **`go t3`** (Twister) → `lppage_` / `p4page_` / `twpage_` (`H._go`). Palette « Groupes / pages ».
- REC / Re-Rec d'un rush : heure de l'appui du pad écrite en gmem 950/951 (comme le Launchpad) → REC calé sur l'appui
  aussi via les rushes (`run_macro(..., press_t)`, pas pour `*`).
- **Effets en rushes** : `l1 fx 2` = `l1 e2` (`fx(2)` aussi, `H._norm`) ; **entrées** `in1` / `i1` / `in2-4` / `in(1/3)`
  (codées 100 + n dans les cibles, seulement `fx` / `e` dessus) → `fxin_<n>_<slot>_<on|off>`. Page **« Effets »** créée
  une fois en dernière page (`H._fxpage`, ExtState persistant `NowUndo_Macros/fx_page` = 1) : rangées 1-4 = FX 1-4 de
  IN1-8, rangées 5-8 = FX 1-4 de L1-8, en toggle. Rushes toggle **miroir** (`H._mirror` : 1re action = effet ou `to g`) :
  pad allumé = état réel (masques 6030 / 6040, groupe 6000), un appui inverse l'état réel (pas la pile).
- **`in1 mute` / `in1 mute off`** = **sortie du parent** de l'entrée (`B_MAINSEND`, comme l'appui long de la page 2 ;
  demandé par l'utilisateur : PAS un mute de piste) → `VL.set_input_mute` → `VL.set_input_parent`, commande
  `inmute_<n>_<on|off|tog>`, état publié en `6050+n` (= `VL.input_parent_cut`). Les loopers reçoivent toujours l'entrée.
  Rush toggle = miroir.
- Limites connues : LED des pads RC-505 = allumé / éteint (plus de rouge / orange / clignotant du REC) ; Restart n'est plus
  en gate ; effets des entrées : revenus en rushes (`in1 fx 2`, page Effets).
- Tests : mocks lupa (`tools/trush_tgt.lua` + scénario pages / commandes) ; non testé dans REAPER.

## 21 nov. : cibles dans les rushes (préparation du chantier « tout est rush »)

- Rush = même syntaxe qu'un pas de scénario, **cible facultative** : rien = looper / groupe sélectionné (`rec`) ; `l1`,
  `l1/3`, `l2-4`, `l(1/3)`, **`g2`, `g1/3`, `g(2)`** (groupe du Launchpad, gmem `6000+i`, lu à l'exécution), mélange
  `l2/g1`, `all`. Après une virgule sans cible = cible précédente (`rec, l6 play, stop` : stop sur L6). `g(2)` **seul**
  dans une action reste le rappel du preset de groupe. Scénarios : mêmes cibles, pas recompilé au GO (groupes à jour).
- Mots `a` / `d` (dub A / D, param 67) ; `a` reste un mot de liaison ailleurs qu'en position de mot (`l1 in 0.25 out a 0.5`).
- Pile « dernier actif gagne » : comparaison par items (looper + mot), plus par la sélection. Pad toggle allumé : vérifie le
  1er mot sur la cible écrite. Message = loopers réellement visés. `parse_target` / `is_tgt` dans le Scenario (193 locales).
- Test : `tools/trush_tgt.lua` (lupa, faux REAPER, 8 loopers, groupes). Non testé dans REAPER.

## 21 nov. : 8Waves VU / Mute / saturation + bouton Mute du JSFX

- `NowUndo_8Waves.lua` : VU d'entrée / sortie verticaux, état MUTE, saturation selon Out Vol (voir tableau). `NowUndo_V3.26.jsfx` :
  bouton **Mute** dans le panneau Transport (6 boutons, `lp_mute`). Non testé dans REAPER.

## 20 nov. : 8 Panel — Cloud en bleu + zone des grains

- JSFX publie la zone jouée par les grains en % de la longueur : `+178` début, `+179` fin (-1 si Cloud off) =
  `cloud_center_draw` ± dispersion (`cl_zspray`, dernière valeur de `spray`) + longueur d'un grain (`cl_zspan`, du côté
  de la lecture). Le 8 Panel : forme d'onde **bleue** en lecture Cloud, bande bleue translucide + bords sur la zone,
  repliée dans la fenêtre In/Out. Non testé dans REAPER.

## 19 nov. : démarrage du Twister, Scenario fermé, verrou des pages, source du FX Router

- **Twister inactif au démarrage tant qu'on n'avait pas ouvert le MIDI Learn** : cause probable = les affectations
  (`maps`, `maps_dev`, `custom`…) tiennent sur plusieurs lignes et l'ExtState persistant de REAPER ne les relit pas en
  entier ; le MIDI Learn recharge `nowundo_midi_learn_model.txt` à son lancement. Maintenant le Twister recharge
  lui-même ce modèle au démarrage si le MIDI Learn ne tourne pas (`CU.model_boot`, sauf `tpl_open` = 0 ; le port de
  sortie déjà choisi n'est pas écrasé). **Hypothèse non confirmée dans REAPER.**
- **Scenario** : fermer la fenêtre (croix / Échap) ne coupe plus le script : rushes, scénarios, file d'actions et
  capture continuent (`H._bg`) ; relancer le script rouvre la fenêtre (instance unique via `NowUndo_Scn/alive`,
  `NowUndo_Scn/ui_req`). Fermer la fenêtre arrête une capture en cours.
- **Verrou des pages du Twister** : ExtState `nowundo_vl/tw_lock` = "1" (persistant). Coupe la navigation auto
  (`VL.auto_twister`, `VL.fx_nav` → pages 6/1, `auto_twister` du MIDI Learn) ; les rappels manuels marchent toujours.
  Bascule : action MIDI Learn « Twister : verrou des pages » (`fighter:lock`), bouton en haut à droite de la fenêtre
  du Twister. Source / slot FX continuent de suivre les pads d'effets.
- **FX Router → Launchpad** : choisir une source à la main dans le FX Router envoie `fxsrc_<n>` dans
  `NowUndo_VLcmd/q` ; le Launchpad règle `S.fx_source` → les pads D5-D8 affichent et pilotent les slots de cette
  source, **entrées comprises** (plus besoin de la page 2).

## 29 nov. : PRESETS DU SLICER étendus + patterns (demande, proposition faite, rien de codé, attend validation)

- Constat : les 4 presets actuels (`preset_store` / `preset_load`, `preset_mem`) ne gardent que la séquence (`seq_mem`), le pitch par pas
  (`slice_pitch_mem`), le mode (slider13) et le nombre de pas ; **pas sauvés avec le projet** (rien dans `@serialize`).
- Demande : preset = **tous les réglages du Slicer** ; gestion plus large (**sauver, copier d'un looper à l'autre**…) ; **interface pour écrire** les
  presets ; **homogénéiser** avec les patterns joués au MIDI à l'arrêt (sampler : vélocité + polyphonie).
- Proposition (par étapes) : (1) preset complet (réglages + pattern) sauvé dans le projet, copie Ln → Lm ; (2) bibliothèque de fichiers
  `Data/NowUndo_Slicer/` + mot de rush ; (3) éditeur web = la page **step séquenceur** du Dashboard ; (4) **format de pas commun** : par pas
  une ou plusieurs slices (polyphonie), vélocité, pitch, durée, reverse, probabilité ; ce qu'on joue au MIDI à l'arrêt peut être capturé
  (calé sur les pas) en pattern rejoué en lecture.

- **Étape 1 FAITE (29 nov., JSFX V3.27 + rush, non testée dans REAPER)** : case de preset agrandie (`pslot = 4 + 2·MT + 24`) : [4..] **numéro de slice**
  de chaque pas (plus la position : le motif suit une autre boucle / un autre looper, `sp_idx`), [4+MT..] pitch par pas, [4+2MT..] **réglages** : rate (14),
  decay (15), source (31), grille (32), pitch spread (33), horloge (46), max slices (48), detect (50), hold (51), attack (55), auto source (56), link (57),
  strict (58), dry/wet (60), root (42), release (44) ; + mode (13) et steps (47). `preset_load` : si un réglage qui change les slices diffère → nouvelle
  analyse et motif posé après (`pp_pend`, appliqué dans `@block` quand `!analysing && !grid_pending && !an_after_wp && trans_count > 0`) ; pas encore
  de boucle → motif posé à la 1re analyse. **@serialize** : après `wp_cfg_ok`, `sp_ver = 3` + `file_mem(preset_mem, pslot·4)` ; relecture → `sp_ser`
  → le preset courant est rechargé. **Copie** : commande **41** (arg = looper source 1..8) : la cible incrémente `gmem[116000 + (src-1)·1000 + 999]`,
  la source range son preset courant en `116000 + (src-1)·1000 + 0..pslot-1` et répond en `+998` (≥ demande) ; la cible recopie dans **son preset
  courant** (timeout 1,5 s) ; plusieurs cibles à la fois OK. Rush **`slcopy n`** (`l3 slcopy 1`, `g1 slcopy 3`, palette Slicer + `spreset`).
  Tests `tools/tslpreset.py` (18 OK : réglages + motif rendus, ré-analyse, copie A → B, preset 3 de B, projet relu) et `tools/tslcopy_rush.lua`.
  **Reste** : copie depuis le Launchpad / web / MIDI Learn ; étapes 2 à 4.

## 30 nov. : onglet SLICER de la page web (gestion des presets) — non testé dans REAPER

- Décision : la copie par rush (`slcopy n`) est « ingérable » (on ne sait pas à l'avance de quel looper vers lequel) → **retirée** du Scenario. Place à un
  **onglet « Slicer »** de `NowUndo.html` (« script dédié » : tablette / écran tactile). Une ligne par looper : SLICER on/off (`O,n` → cmd 6), presets 1-4
  (`R,n,k` → param 49), nombre de pas, **COPIER** (`C,n` → cmd 42) / **COLLER** (`P,n` → cmd 43), en haut l'état du presse-papiers et **COLLER SUR TOUS**
  (`P,a`). Ligne grisée = looper absent, cadre jaune = sélectionné. Commandes par le canal du Dashboard (`db_cmd` / `db_ack`), pont `NowUndo_Twister_Web.lua`
  publie `sl_vals` = `src,preset,jeton;i,preset,pas…`. Tests `tools/tslpreset.py` (19, copier / coller compris), `tools/tslicer_web.js` (13).
  **30 nov. (demandé : « un seul en haut suffirait »)** : plus de COPIER / COLLER par ligne ; en haut **COPIER Ln / COLLER SUR Ln** = looper sélectionné
  (cadre jaune), **toucher une ligne = sélectionner ce looper** (`SEL,n` au Launchpad), puis COLLER SUR TOUS.
  **Suite prévue** : réglages du Slicer dans l'onglet, bibliothèque de fichiers, éditeur de pas (step séquenceur), format commun avec le MIDI.

## 30 nov. : presets du Slicer = CLEAR ALL + FICHIERS (non testé dans REAPER)

- JSFX : à droite des boutons de preset 1-4 (rétrécis à 17 px) : **c** = clear all (`sl_clear_all`, commande **44**) : Slicer remis aux réglages
  d'origine et **les 4 presets réinitialisés à ces valeurs** (demandé : « ré-initialise les 4 presets aux valeurs par défaut » ; réécrits après la
  nouvelle analyse si une est lancée, `sl_clr_pend`) ; **i** / **e** = import / export en fichier : le JSFX ne peut pas ouvrir de dialogue → demande
  au Launchpad par gmem `125990` looper, `125991` 1 export / 2 import, `125992` jeton.
- Launchpad (`VL.SLF`, `VL.slf_export` / `slf_import` / `slf_tick`) : export = cmd 42 (presse-papiers 125000..125539) puis dialogue d'enregistrement
  (`JS_Dialog_BrowseForSaveFile`, sinon nom demandé) dans `Data/NowUndo_Slicer/`, nom par défaut « Ln preset k.dslicer » ; import = dialogue d'ouverture →
  presse-papiers → cmd 43 = **dans le preset courant du looper visé** (le presse-papiers COPIER / COLLER est remplacé). Format texte
  `DRIPSODY_SLICER_PRESET 1` / `looper n preset k` / `540` / valeurs. File `NowUndo_VLcmd/q` : `slexp_n`, `slimp_n`, `slclr_n`.
- Web (onglet Slicer, v4.4) : boutons c / i / e par ligne (`X,n` → cmd 44, `E,n` / `I,n` → Launchpad : le dialogue s'ouvre sur le PC).
  Rush **`slclear`** (cmd 44, cibles habituelles). Tests `tools/tslpreset_all.py` (43), `tools/tlp_slfile.lua` (9).

## 30 nov. : changer la fraction Quantize In / Out ne bouge plus In / Out (JSFX V3.27, non testé dans REAPER)

- Demandé : « que la fraction ne s'applique que lorsque je change le In ou le Out ». Param 59, commande 23 et menu « Quant » du JSFX ne recalent plus
  In / Out ; la grille s'applique au **prochain réglage** de In (commandes 1 / 5) ou de Out / Width (2 / 3). **Beat Repeat** inchangé : la fraction reste la
  taille de sa fenêtre (`br_refresh`). Test `tools/tquantio.py` (5). L'idée « Quantize global » (plus bas) gardait déjà cette contrainte.

## 30 nov. : ONE-SHOT refait + Pitch lisse en Scaler Free (non testé dans REAPER)

- **One-Shot** (demandé : « chaque appui = une seule lecture d'un cycle depuis le début, ou la fin en reverse, ou un cycle du Slicer ; l'horloge peut se
  désynchroniser ; au retour en boucle, synchronisé avec le bon déphasage ») : mode à part `os_on` (plus `play_mode` 2, **combinable avec le Slicer**).
  Commande **18** = `os_fire` (entre dans le mode et joue UNE passe : tête au début / à la fin en reverse, s'arrête après une longueur de fenêtre ; en Slicer
  horloge propre `os_cnt` depuis 0, un cycle = tous les pas une fois) ; silence entre deux passes par `os_g` (fondu 3 ms, `g_main *= os_g`) ; depuis l'arrêt
  ça joue aussi. **Sortie** : Play (cmd 3 en One-Shot = `os_leave`, ne stoppe pas), bouton Normal du JSFX, **commande 45** (rush `oneshot off`) → recalage
  habituel sur l'horloge (`leave_oneshot` = `prev_os_on && !os_on`). Stop / Clear coupent aussi le mode. Publication : `+8` = 2 si One-Shot hors Slicer,
  **`112000 + (i*3+part)*20 + 7` = os_on** (Launchpad `L.oneshot`, Scenario `F.oneshot`). Ancien `play_mode` 2 (projet / slider) = converti en une passe.
  **Le One-Shot ne relance JAMAIS la boucle : seul Play (cmd 3) le fait** (30 nov., demandé) : commande 45 / bouton Normal du JSFX = quitter le mode, boucle **arrêtée** ; rush `oneshot` = une passe à chaque appui (toggle aussi), relâchement d'un gate = rien, `oneshot off` = commande 45. Test `tools/toneshot.py` (15).
- **Pitch en Scaler Free** (demandé : « on entend les crans ») : glissement ~50 ms (`pt_slow`) quand la gamme est Free ; saut > 2 demi-tons (clavier, x2, rush)
  ou gamme ≠ Free = rapide comme avant (0,005 / sample). **Knob Pitch du Twister / MIDI Learn / SL25 / Dashboard = -24..+24** (2× plus fin ; `CU_KNOBS`
  identiques dans les deux fichiers ; le JSFX accepte toujours ±48 par rush / fenêtre du JSFX). Test `tools/tpitchglide.py` (4).

## 30 nov. : SLICE DENSITY séparée de REC DENSITY (Quantize Replace façon Echoplex, non testé dans REAPER)

- Avant : en Slicer, Rec Density (`dens_occ`, param 29) réglait à la fois les slices **jouées** et les slices **enregistrées**. Maintenant :
  **Slice Density** (`slc_dens`, slider74, **param 71**, publiée en `112000 + (i*3+part)*20 + 8`) = % de slices jouées (lecture) ;
  **Rec Density** = seulement l'écriture (en Slicer : une slice sur deux enregistrée à 50 % en Replace / overdub = Quantize Replace).
- JSFX : petit slider « Dens » après Dry/Wet du panneau Slicer (Dry/Wet raccourci à 68 px) ; gardée dans les presets du Slicer (`st[17]`, `st[18]` = 1 ;
  ancien preset = 100 %), remise à 100 par Reset / clear all. Twister page 4 : **C4 = S.Dens** (push = Link Rate, comme avant). Catalogue `CU_KNOBS` /
  Dashboard : `sl_dens` (lecture `"x8"`). Rushes **`sdens`** (0..100) et **`rdens`** (Rec Density 0..100). Test `tools/tslcdens.py` (5).

## 30 nov. : Slicer en GRILLE = l'ordre des slices ne bouge plus après un overdub (non testé dans REAPER)

- Signalé : « chaque overdub change les slices, pas de vrai Quantize Replace ». Cause : à la sortie d'un overdub (et au bouclage pendant), re-scan →
  `grid_build` mettait toujours `grid_pending` → `generate_slicer_sequence` = nouvel ordre aléatoire (mode Steps / Random). Maintenant : `grid_build` ne
  refait la séquence que si la grille change (signature longueur / In / Out / tempo / fraction / link, ou nombre de slices) ; `an_commit` (transitoires)
  remet `grid_sig = -1` ; Slicer actif en grille (Grid ou Auto qui a choisi la grille) = **pas de re-scan après un overdub / undo**. En **Auto avec
  transitoires** les slices suivent toujours le contenu (choisir **Grid**). Test `tools/tslcgrid_keep.py` (avant : ordre changé ; après : identique, undo compris).

## 30 nov. : AUTO-REPLACE qui efface sans signal (encore signalé, 16h40)

- Banc `tools/tautorep.py` (étendu : `slgrid`, `_steps`, `_sd` Slice Density, `_rd` Rec Density, `_pitch`) : **aucun effacement en silence ni avec un
  souffle de -34 dB** dans tous les modes. Causes possibles hors banc : (1) **groupe** : Replace envoyé à un groupe dont un membre n'a pas Auto →
  ce membre faisait un Replace normal (efface en silence) → **corrigé dans le JSFX** : commande 9 sur un looper sans Auto dont un looper du même
  groupe (gmem `6000+n`) a Auto = Auto-Replace (`rep_grp_auto`, test `tools/trepgrp.py`) ; (2) bruit / autre source au-dessus d'Auto Thresh →
  **diagnostic** dans le bandeau du JSFX en Auto-Replace : « entree X dB | seuil Y dB | ouvert n fois (niveau) » (`ar_nopen`, `ar_olvl`).
  Ne pas remettre de comparaison avec la boucle ni de plancher de bruit (refusé le 27 nov.).
- **17h12 : CAUSE TROUVÉE par l'utilisateur** : « replace écrase si Auto est enclenché après » (Replace lancé sans Auto = Replace normal, puis Auto allumé :
  restait en état 4). Corrigé (@block) : **Auto allumé pendant un Replace (état 4) = passage en Auto-Replace (état 5)** sans nouvelle couche d'historique,
  l'écriture en cours finit en fondu. Banc `tautorep.py . late` (avant : ECRASE 0,40 ; après : OK).

## 30 nov. : QUANTIZE REPLACE en Slicer (façon Echoplex, non testé dans REAPER)

- Demandé : « la longueur du rec = la longueur d'une slice ; en 1/64, chaque fois qu'un signal est détecté il enregistre 1/64 ; Rec Density = probabilité de rec,
  fragment = une slice, synchronisé aux slices ». En Slicer, **Replace (4) et Auto-Replace (5) n'écrivent plus en continu** (`slc_move` plus appelé) :
  à chaque slice (`sq_step`, appelé au déclenchement de la slice) un fragment est préparé ; à la slice suivante (`sq_close`) il part dans une file de 16
  (`sq_q`, 8 valeurs) ; `sq_tick` (chaque sample) l'écrit quand l'entrée est disponible. Fragment = **toute la slice** (de son début, `sl_lo` ou `sl_hi`
  en reverse, longueur = durée de la slice × vitesse, bornée à la slice), source = anneau d'entrée **`sq_l` / `sq_r`** (adresse fixe 127 400 000, 262 144
  samples ≈ 5 s à 48 kHz ; banc : 13 850 000 / 65 536, patch dans `bench.py`) décalé du pre-roll + `delay_len` + latence, fondus de 2 ms aux bords.
  Replace = chaque slice ; **Auto-Replace = seulement si l'entrée dépasse Auto Thresh dans la fenêtre de la slice** (scan progressif, pas le hold de la porte) ;
  **Rec Density** = probabilité par slice (`sq_ok`). Entrée en Replace au milieu d'une slice = départ à la slice suivante (quantisé). Overdub inchangé.
  Test `tools/tqrep.py` (salve courte = une slice exacte calée ; Replace + Rec Density 50 = slices entières) ; tautorep / tslcgrid_keep / tslcdens OK.
- **Correctif (signalé : « replace n'écrase plus rien en slicer »)** : la longueur d'un fragment n'était pas entière dans REAPER (vitesse lissée ≈ 1, bords de slice
  fractionnaires) → la file `sq_q` restait bloquée sur une fraction de sample après le 1er fragment. Longueur arrondie (`floor`), fondus réparés (`F` / `f` = même variable
  en EEL2 → renommé `fl`). Test `tools/tqrep2.py . frac` (avant : file bloquée, 1 seul fragment ; après : OK).

## 30 nov. : Slicer AUTO = grille sur une note tenue (non testé dans REAPER)

- Signalé : « avec une note tenue Auto choisit presque toujours Transitoires même s'il ne détecte qu'un ou deux slices ». Cause : **Strict ON (défaut)**
  = jamais de grille de secours, même en Auto (et sans Strict, seuil < 2 attaques). Maintenant en **Auto** : grille dès que les attaques sont rares
  (**< 3, ou < 25 % du nombre de Slices voulu**), Strict ou pas (`an_ag`). Trans / Grid choisis à la main : inchangés. Test `tools/tslcauto.py`
  (avant : note tenue = 0 slice, 2 attaques = 3 slices en transitoires ; après : grille ; batterie = toujours transitoires).

## 30 nov. (nuit) : INSTRUMENTS DANS LES ENTREES 2-9 + BOUNCE (decide par l'utilisateur, non teste dans REAPER)

- **Remplace « une piste par instrument » (25-40)** : les instruments vont dans les **entrees** (pistes 2-9). Le Launchpad (`VL.instr_tick`, 2 s)
  pose le tap `NU_MidiTap` juste avant l'instrument de chaque entree (slider1 = **n de l'entree**). Les pistes d'entree ne sont jamais (des)armees.
- **Mode AUDIO / MIDI par entree** (projet `Dripsody_In/mode`, gmem **129900+n** = 1 en MIDI ; `VL.set_in_mode`, commande `inmode_<k>_<midi|audio|tog>`,
  k = 0 = entree selectionnee ; 8Waves : pastille AUDIO / MIDI dans la carte de l'entree ; rush `in3 midi` / `in3 audio` / `in midi [off]`) : la matrice
  d'affectation habituelle decide quels loopers recoivent l'entree ; en MIDI ils enregistrent ses **notes** (looper : entree routee = masque gmem `6011+looper`,
  `mx_live` remplace l'ancien bouton M / `mx_on` / commande 46, le M du JSFX n'est plus qu'un temoin) et son **audio part sur les canaux 5/6** du looper
  (`VL.in_apply_chan` : `I_DSTCHAN` 4 + piste du looper a 6 canaux ; le JSFX lit `spl4/spl5` pour le bounce puis les met a 0 : pas entendu en double).
  Le son de l'instrument sort toujours par la piste d'entree, quel que soit le mode. **Canal de jeu** par entree (`Dripsody_In/ch`, gmem 129940+n, `inch_<k>_<c>`,
  rush `in3 ch 5`) : les notes des claviers sont mises sur ce canal (multitimbral dans une entree).
- **Claviers** (bouton **CLAV** de la fenetre du Launchpad, a gauche de IN / OUT ; global `nowundo_vl/clavs` = lignes `nom\tcible`) : un clavier coche = une piste
  « Clavier n - nom » **en fin de projet** (P_EXT `dripsody_clav`, entree MIDI = ce port, armee en monitoring, pas de sortie, `NU_Clavier.jsfx` = tout son MIDI sur le
  **bus n**, envois MIDI seuls vers les 8 entrees). Le tap ne laisse passer un clavier que s'il vise cette entree : gmem **129910+n** = 0 → **entree selectionnee**
  (gmem 6062), k → toujours IN k (`clav_<n>_<k>`, rush `clav2 in4` / `clav2 sel`), -1 = pas de clavier n. Le MIDI qui arrive par l'entree de la piste elle-meme
  (bus 0) passe toujours. Un clavier qui ne vise plus une entree y relache ses notes. `nowundo_vl/clav_loop` = 1 (`clavier_<inst|loop|tog>`, rush `clavier`) :
  pistes Clavier desarmees (claviers pour les loopers). Gmem **129930** = 1 si un clavier coche est aussi l'entree MIDI d'une piste de looper (les loopers
  ignorent alors leur clavier : pas de transposition / sampler). `instru 3` = selectionner IN3 ; SL25 (bouton INSTRUMENT) = `selin_k`.
- **Tap** : publie (gmem 130000, 6 champs, instrument = n de l'entree), battement **129900** (avant 130995, qui etait DANS l'anneau 130001..133072, comme
  130996 : bug corrige). `ext_midi_bus` : sortie sur le bus 0.
- **BOUNCE (option C)** dans le JSFX (`bo_*`) : tant qu'une entree MIDI est routee et que la boucle a des notes, le looper enregistre en continu ce qu'on
  entend (wet avant Mix / Mute / Out Vol + canaux 5/6 / gain de sortie), un cycle par tampon (**3 tampons** a partir de **92 000 000**, `bo_cap` = single_buf_len ;
  banc : 9 200 000), index = instant du cycle (`bo_geom` = calcul du DROP : `dr_tau`, Slicer sur l'horloge ; pas en ping-pong). Une entree routee qui passe de
  MIDI a AUDIO (`mx_sw`) : dernier cycle complet **sans note jouee en direct non enregistree** (`bo_dt`), sinon le dernier ; recopie par morceaux de 262 144 dans
  la couche d'historique suivante, raccord fondu 10 ms avec le debut du cycle d'apres, bascule (`bo_install`, comme `dr_install` mais Mix / Out Vol / Mute gardes) :
  boucle a plat (vitesse, pitch, reverse, Slicer, Cloud, BR, Stereo, Fade remis a zero), **plus de notes dans cette couche, UNDO = version MIDI**. Pas encore
  de cycle complet = rien (le MIDI continue). Limite : le bounce fige **tout** ce que joue le looper (une 2e entree encore en MIDI sur ce looper est figee aussi).
  Bandeau du JSFX : « bounce pret / 1er cycle / en cours ».
- Tests : `tools/tbounce.py . v327.jsfx [rev|live]` (son identique apres la bascule, note jouee en direct exclue, undo), `tools/tmidi.py` (19), `tools/tmidi_al.py`,
  `tools/tinstr.lua` (28), `tools/tinm_rush.lua`, `tools/tsl25.lua` (23), `tools/t8waves_inputs.lua`. **A verifier dans REAPER** : `midi_bus` conserve par les envois
  (I_MIDIFLAGS 0 = bus d'origine), pose du tap / de NU_Clavier par nom, canaux 5/6, latence d'un instrument logiciel (compensation pensee pour l'aller-retour audio).
- Constate au banc : le rejeu MIDI place les fins de note a ±1 bloc d'un tour a l'autre (a regarder si c'est audible).
- **Premiers essais dans REAPER (30 nov., 22h-23h)** : ca marche (« ça a l'air de marcher »). Corrige en route : envois de la piste Clavier crees
  **muets** par REAPER → ouverts **une seule fois** (P_EXT `dripsody_clav_open`, ensuite un envoi coupe a la main est respecte) ; note-off toujours
  transmis par le tap (les notes restaient bloquees, en fait l'ancien tap encore charge : **rouvrir le projet apres avoir copie un JSFX**) ; fenetre de
  **diagnostic du tap** (@gfx : note-on / note-off recus et envoyes, bus, dernier message) ; **re-tap sur l'entree selectionnee = plus d'entree**
  (`S.kb_off`, `VL.select_input_tog`, pad eteint, gmem 6062 = 0 : le clavier ne joue rien ; l'entree reste source FX / sends ; `selin_k` de 8Waves / SL25 pareil).
- **Retour de l'utilisateur** : « impossible de faire la correlation entre ce que je joue, ce que j'entends, ce que j'enregistre ». Propose (pas fait) :
  dans 8Waves, symbole clavier sur l'entree jouee, « notes → L1 » / « audio → L1 », voyant de notes, sources du looper avec leur type (♪ / ∿),
  « joue le PG-8X (IN1) », « REC : audio IN2 + notes IN1 », temoin du bandeau JSFX recopie ; + procedure de test pas a pas.
- **PIANO ROLL dans 8Waves (30 nov. 23h, non teste dans REAPER)** : le looper publie les notes de la couche jouee en gmem **150000 + looper*3000**
  (~23 Hz : +0 compteur, +1 nombre (600 max), +2 longueur, +8.. notes = debut / longueur / note / velocite ; velocite + 1000 = CETTE note sonne : cle qui sonne ET declenchee depuis ce debut, `mx_sst` ; corrige 23h20 : avant toutes les notes de meme hauteur s allumaient).
  8Waves (`VIS.notes`, cache sur le compteur) dessine des barres **bleues** par-dessus la forme d'onde (hauteur = note, plage de la boucle, 1 octave mini,
  contour sombre, raccord de boucle coupe en 2), **blanches quand elles sonnent** ; etiquette « MIDI n ». **Entree en mode MIDI = bleu** (demande) : carte de
  8Waves bleue + pastilles IN / MIDI bleues ; Launchpad : rangee du haut (mode entrees) et rangee de la page 2 en **bleu ciel 0x1EC8FF** (le « in mute » reste
  bleu fonce 0x2D5BFF). Tests `tools/t8waves_piano.lua` (+ `/tmp/w8/piano.svg`), `tools/tmidi.py` (20).
- **23h30 : rejeu MIDI en reverse / Beat Repeat / Slicer + bounce fiable** (non teste dans REAPER) : en **reverse** une note part quand la tete
  rencontre sa **vraie fin** (`mx_rent`, `mx_rscan` : entree = fin, repliee au debut de la fenetre si elle deborde de Out, haut de la fenetre si la note
  couvre toute la zone) et sonne jusqu'a son debut ; **saut** (BR, slice, restart) et depart = les notes qui **couvrent** le point d'arrivee sonnent tout de
  suite pour ce qu'il leur reste (`mx_span`, pas de relance d'une cle qui sonne deja au changement de couche) ; **bouclage** d'une fenetre In / Out : une note
  commencee avant In et qui couvre le debut de la zone est rejouee a chaque tour. Test `tools/trevmidi.py` (6). **Bounce** (signale « il drop quand il veut ») :
  passage en AUDIO **avant le 1er cycle complet** = attente de la fin du cycle (`bo_wt`, l'instrument est alors pris sur les canaux 1/2 de l'entree ; bandeau
  « attend la fin du cycle ») au lieu de ne rien faire ; petit recalage de la tete (64 echantillons a 20 ms) = recalage sans jeter les cycles complets
  (avant : tout repartait de zero). `tools/tbounce.py` variante `tot`.
- **1er dec. 0h10 : QUANTIZE DES NOTES** (non teste dans REAPER) : commande **47** (`mx_quant`, fait seulement a l'arret ou en lecture : pendant un REC /
  overdub = en attente `qn_pend`) ; arg 0 = 1/16, 100 %, debuts ; sinon `1 + grille*1000 + fins*200 + force` (grille 0..5 = 1/4 1/8 1/8T 1/16 1/16T 1/32,
  pas = `loop_beat_len()` / 1 2 3 4 6 8, depuis le debut du buffer) ; nouvelle couche d'historique (`push_new_history_state`) : **Undo = notes d'avant**.
  Rush **`qnotes [1/16] [80%] [fins]`** (`H.qnotes`, valeurs multiples lues apres le mot ; assistant : `ED.VALS.qnotes`, propose ce qui manque encore) ; **8Waves** : clic droit sur une ligne > sous-menus « Quantiser les
  notes MIDI » 100 % / 50 % (items 5..16). Tests `tools/tqnotes.py` (10), `tools/tqn_rush.lua`. Suite prevue : **edition dans le piano roll de REAPER en direct**
  (item MIDI au tempo de la boucle, ignore le tempo du projet, piste « Dripsody edition », changements renvoyes au looper en continu, nouvelle couche a l'ouverture).
- **1er dec. 0h30 : LOOP BEATS** (non teste dans REAPER) : bouton « Auto / n bt » du JSFX (PLAYBACK, 338) = **menu** (avant : cycle 2/4/8/16/32) : Auto (avec le
  nombre de temps devine et son tempo) + valeurs « nice » (`lb_nice` : 1..10, puis par 4 / 8 / 16 / 32 / 64) dont le tempo tombe entre 40 et 260 BPM (`lb_ok`),
  chaque ligne affiche le tempo ; slider30 jusqu'a 2048 ; **param 72** = Loop Beats (0 = Auto) ; rush **`beats 12`** / `beats auto` (palette Modes).
  **Auto** (`auto_nb`) : si la boucle contient un nombre entier de temps au **tempo du projet** (ecart total < 6 % d'un temps) -> ce nombre (12, 48, 480...),
  sinon puissance de 2 x chiffre de mesure la plus proche de 112 BPM, jusqu'a 2048 temps (avant 256). Tests `tools/tbeats.py` (10), `tools/tbeats_rush.lua`.
- **1er dec. 0h50 : SLICER sur une boucle MIDI** (non teste dans REAPER) : (1) **Auto / Trans** : si la boucle a des notes et un audio quasi muet
  (`ana_max_peak` < 0,01) les slices = **debuts des notes** de la fenetre (`an_midi` : accords regroupes a 30 ms, trop de notes = on garde les plus
  fortes ; `an_mn` avant le choix grille / transitoires) ; quantize des notes = nouvelle analyse ; (2) **transposition** : `mx_tr` = pitch + hauteur du
  pas (`current_slice_pitch` : pitch par pas, Pitch Spread, Scaler) ; (3) **decay** : enveloppe de la slice finie (decay < Infini) ou slice muette (Slice
  Density) = notes coupees et pas de nouvelle note (`mx_slm`, `mx_nt` bloque `mx_trig`). Test `tools/tslcmidi.py` (5, audio muet).
- **Demande suivante (30 nov. 23h10)** : enregistrer aussi **CC, pitch bend, aftertouch** ; questions en suspens : agir sur la hauteur des notes, quantize des notes.

## 1er dec. : ENTRÉES = container 1 pour les instruments + aux en 20-23 (non testé dans REAPER)

- Demandé : « les VST sont après les 4 containers d'effets, je ne peux pas appliquer les effets aux VST » → **1er container des entrées réservé aux instruments**
  (VST + tap Dripsody), les 4 containers d'effets suivent (slots 1-4). Réorganisation des pistes faite **par l'utilisateur** dans REAPER (rien n'est déplacé
  automatiquement, sauf le tap). Reconnaissance (Launchpad `LPF.input_skip` / `LPF.fx_has_instr`, FX Router `get_containers`, Twister `fx_get_containers`) :
  un effet / container qui contient un instrument (type ou nom d'effet en ...i : VSTi, VST3i, CLAPi, AUi, LV2i, DXi) ou le tap n'est **pas** un slot d'effet ;
  sans instrument reconnu, une piste à 5 containers ou plus garde son 1er container réservé (container d'instrument encore vide). Ancienne disposition
  (4 containers puis tap + VST) : inchangée. **Tap** (`VL.instr_tick`, `LPF.find_instr` / `LPF.find_tap`, 1 niveau de container) : posé **juste avant le VST,
  dans son container** (ajouté en fin de piste puis déplacé par `TrackFX_CopyToTrack`) ; un tap mal placé (ex. resté en fin de piste) est supprimé puis reposé.
  `VL.instr_list` et « entrée à instrument jamais coupée » cherchent aussi dans les containers. **Renommer** est permis partout : containers (repérés par
  leur place / leur contenu, jamais par leur nom), VST (nom d origine lu par `fx_name`), tap (fichier lu par `fx_ident`). Test `tools/tinstr_cont.lua` (9) ; FX Router / Twister vérifiés
  par extraction de la fonction.
- **16h31, signalé : « il me fait de la merde partout, plus aucune cohérence entre ma sélection et le son »** : cause probable = boucle du tap (tap jugé mal placé →
  supprimé → reposé → encore « mal placé » selon la façon dont REAPER range le déplacement → supprimé… toutes les 2 s : pendant ce temps le VST reçoit tout le
  MIDI sans filtre). Corrigé : tap accepté **n'importe où avant le VST** dans le même container ; posé en **1re position du container d'instrument** (formule
  d'adresse déjà utilisée par le FX Router) ; **2 essais maximum** par piste et par lancement du Launchpad, puis plus rien (journal « tap mal placé »).
  Test `tools/tinstr_cont.lua` (13, dont REAPER qui rangerait le tap après le VST). Capture de la chaîne d'effets demandée à l'utilisateur.
- **Aux = pistes 20 à 23** (`aux_track_first = 20`, l'utilisateur : « le premier est en 20, pas en 21 ») ; gmem 6098 = 20 ; tests `taux` / `tauxman` mis à jour.

## 1er dec. : 1re note MIDI mangée au REC + vélocité = Out Vol (JSFX V3.27, non testé dans REAPER)

- Signalé : « il n'est pas rare qu'un rec MIDI me mange la première note ». Cause : le REC arrive au looper quelques blocs APRÈS l'appui (l'audio est repris de
  l'historique d'entrée, V3.22) mais les notes jouées entre l'appui et l'arrivée du REC n'étaient pas enregistrées. Maintenant : les 32 dernières notes jouées
  hors REC sont gardées avec leur heure (`mx_h`, `mx_hadd` / `mx_hoff`, heure = `ih_n`, `mx_ht`) ; à l'entrée en REC (`mx_hrec`, origine = `ih_n - pos / rec_speed`
  = l'appui) : notes jouées depuis l'appui = à leur place ; jouées **moins de 100 ms avant** l'appui = posées au début ; notes encore tenues (débutées < 2 s avant) =
  ouvertes au début. Test `tools/tmidirec.py` (ancienne version : 5 échecs ; nouvelle : 6 OK).
- Demandé : « que le volume du looper agisse sur la vélocité des notes » : vélocité rejouée = vélocité × **Out Vol** (arrondie, 1..127 ; Out Vol < 1 % = pas de note ;
  au-dessus de 100 % elle monte, plafond 127). Fixée au départ de la note (une note tenue ne change pas). Le bounce divisait déjà l'audio de l'instrument par Out Vol :
  niveau gardé après la bascule (exact pour un synthé à réponse linéaire en vélocité).

## 1er dec. : audit du @sample (CPU, demandé : « sur les machines un peu anciennes je dépasse vite le RT block max »)

- Outil **`tools/tprof.py . v327.jsfx [top]`** (eel2py `MARKS = True` : chaque instruction générée porte sa ligne du JSFX) : instructions EEL exécutées
  **par échantillon**, par ligne et par fonction, en 8 situations (vide, 1er REC, lecture, overdub, pitch, Slicer, Cloud, arrêt). Mesure relative, pas un temps CPU.
- Trouvé et corrigé (travail fait à chaque échantillon pour rien) : (1) **Cloud coupé** = les 32 grains remis à zéro à CHAQUE échantillon (~200 instr.) →
  une seule fois (`cl_dirty`) ; (2) **sampler** = 16 voix parcourues même sans note (~110) → seulement après une note (`smp_live`) ; (3) **`mx_tick`** (~65)
  → seulement s'il y a des notes, un tap, des notes ouvertes / en attente ou un changement d'état (`mx_st0`).
- Résultat : vide 674 → 460 (-32 %), lecture 1787 → 1309 (-27 %), overdub 1952 → 1474, pitch 2526 → 2048, Slicer 1997 → 1519, arrêt avec boucle 722 → 508.
  Le reste = petites lignes d'environ 10 instructions chacune (synchro, fondus, VU, historique d'entrée) ; prochaine étape possible : sortir en @block ce qui ne change
  pas dans un bloc. Non mesuré dans REAPER (bandeau « CPU bloc max » du JSFX).
- **Après-midi (machine de test i7-3770K, buffer 256 : CPU 31 % mais RT longest-block 7,1 / 5,8 ms ; « quand je pitch l'ordi est par terre »)** :
  outil **`tools/tpeak.py`** (instructions par BLOC, moyenne / pire, lignes du pire bloc). Trouvé : **`sync_eval`** (16 × 16 essais) refait à CHAQUE échantillon
  dès que la vitesse glisse (`rate_t` : pitch qui tourne en Slicer / Link) → Slicer + pitch qui tourne = 1,45 M instr. / bloc au lieu de 0,4 M ; maintenant 16 essais
  (seul le `a` arrondi peut passer sous 8 échantillons) → 0,54 M. **`rd_tp`** (WSOLA de la lecture) : début / longueur de fenêtre calculés une fois par recherche
  (`rd_s` / `rd_L`) → pire bloc en pitch tenu 0,87 M → 0,70 M. Sortie identique à l'échantillon près (`tools/tcmp.py`, ancienne / nouvelle version).
  **Compteur du bandeau** : 2 lignes « CPU moy x  max y / bloc ms » + « lents n (> moitié du bloc)  >bloc n  pire <étape> » ; étapes nommées en plus :
  histo (nouvelle couche d'historique), grille / sequence (Slicer), lecture (rien de spécial) ; clic = tout remettre à zéro.
  Reste possible : étaler la recherche WSOLA d'un grain sur les échantillons qui précèdent sa naissance (pointe x1,4 en pitch).

## 1er dec. : hasard PROPRE a chaque looper (JSFX V3.27, non teste dans REAPER)

- Signale : « 2 slicers avec la meme Slice Density s'interrompent en meme temps ». Cause : `rand()` d'EEL donne la meme suite dans chaque instance
  (le banc le reproduit : 32 / 32 slices coupees pareil). Maintenant **tous les tirages du @init / @block / @sample** passent par `nu_rnd(x)` (Park-Miller
  en flottant, graine = heure + `instance_id`, juste apres `inst_idx`) : Slice Density, Rec Density, ordre Random du Slicer, pan / pitch des slices,
  grains du Cloud, souffle de la degradation. `@gfx` garde `rand()`. Test `tools/tslcindep.py` (avant : 32 / 32 identiques ; apres : 15 / 32).

## 1er dec. : EDITION DES NOTES dans l'editeur MIDI de REAPER, en direct (JSFX V3.27 + 8Waves, non teste dans REAPER)

- 8Waves : clic droit sur une ligne > « Editer les notes MIDI dans REAPER (en direct) » (item 17 ; coche = en cours, re-clic = finir). Table `EDT`
  (`EDT.start`, `EDT.tick`, `EDT.fill`, `EDT.send`, `EDT.stop`). Piste « Dripsody edition » (P_EXT `dripsody_edit`, `B_MAINSEND` 0) creee en fin de projet,
  item MIDI a 0 s de la longueur de la boucle, **tempo de l'item = tempo de la boucle** (`IGNTEMPO 1 <bpm> 4 4` ecrit dans le chunk, bpm = 60*srate/temps ;
  positions en ppq = echantillons / temps * PPQN, sinon conversions de REAPER), editeur ouvert par l'action 40153. Canal de la note = canal d'origine ;
  instrument (entree) rendu par canal (`EDT.insch`, sinon le plus frequent). Note **mutee** dans l'editeur = pas envoyee.
- Aller-retour : hash des notes (`MIDI_GetHash`) toutes les 50 ms ; changement → envoi 0,1 s apres (au plus toutes les 0,3 s pendant un geste).
  Notes changees **dans le looper** (overdub, undo…) : signature publiee differente → item recharge (pas pendant une edition, 0,5 s de calme).
  Fin : editeur ferme (js_ReaScriptAPI `JS_MIDIEditor_ListAll` : meme sans le focus ; sinon editeur actif) ou item supprime → item + piste retires ; 8Waves ferme = fin.
- JSFX : commande **48** (arg 1 ouverture = nouvelle couche d'historique si arret / lecture, puis envoi ; 2 = notes du script → couche jouee, `mx_xin` + `mx_norm`,
  sans couper les notes qui sonnent ; 3 = renvoi), zone gmem **180000** (+0 accuse = jeton +7, +1 looper, +2 nombre (-1 = pas de boucle), +3 longueur, +4 temps,
  +5 srate, +6 signature, +16.. notes debut / longueur / cle / velocite+128*canal), signature `mx_sig()` aussi en **112000 + (looper*3+part)*20 + 11**.
  Tests `tools/tmidiedit.py` (17), `tools/t8waves_midiedit.lua` (24). **A verifier dans REAPER** : IGNTEMPO accepte par le chunk (grille calee), `JS_MIDIEditor_ListAll`.
- **17h50 (demandé : « les voir dans une boucle au lieu qu'à l'arrêt dans une timeline globale »)** : **tête du looper = curseur d'édition** (`EDT.head`,
  `SetEditCurPos` = item + `+47` % × longueur, seulement en états 1..6, REAPER reste à l'arrêt), vue de l'éditeur zoomée sur l'item à l'ouverture
  (`MIDIEditor_OnCommand` 40466, id à vérifier), curseur de l'utilisateur remis en place à la fin. Limite : Coller dans l'éditeur colle au curseur = à la tête.
- **17h50, signalé : « dès que j'ajoute une note il me supprime celle présente » / « il me raccourcit toutes les notes »** : cause probable = longueur de la
  **source MIDI** créée au tempo du projet (dernier évènement `E <ticks> b0 7b 00`) ; avec IGNTEMPO au tempo de la boucle elle peut finir avant les notes →
  REAPER coupe / supprime ce qui dépasse à la 1re modification. Corrigé : `set_tempo` réécrit cet évènement = boucle + 25 % (et jusqu'à 2× pour les notes
  au raccord, `EDT.srclen`). Diagnostic sans message **`Dripsody_midiedit_diag.txt`** (dossier de REAPER : ouverture, envois, accusés, rechargements avec la liste
  des notes en ppq). Si ça reste : demander ce fichier.
- **17h55 : VRAIE CAUSE (diagnostic de l'utilisateur)** : la source n'était pas en cause (boucle 8 temps à 108 bpm < source au tempo du projet) ; le looper avait
  **chaque note en double** (même clé, même début, 1 tick) : la même note-on reçue 2 fois (deux taps / deux chemins MIDI) → `mx_in` fermait la 1re à 16 échantillons
  et rouvrait la 2e ; dans l'éditeur, la correction des chevauchements de REAPER raccourcit / supprime alors les notes. Corrigé : **JSFX** = une note-on d'une clé déjà
  ouverte depuis moins de 5 ms est ignorée (`tools/tmididup.py` : avant 2 notes dont une de 16 échantillons, après 1 note de la bonne longueur) ; **8Waves** `EDT.fill` =
  doublons fusionnés (la plus longue) à l'ouverture. Les boucles déjà abîmées restent courtes (Undo du looper ou réenregistrer). Question posée : 2 taps sur l'entrée ?

## Idées en suspens (proposées, pas faites)

- **ROADMAP (ajouté le 26 nov., demandé par l'utilisateur)** :
  - **Supprimer l'ancien `NowUndo/Scripts/DashBoard.lua`** (panneau gfx des 8 instances, v1.3) : « n'a plus aucune raison d'être ».
    Il est encore cité dans l'ancien `index.xml` (paquet ReaPack du 1er nov., régénéré à la publication) et ignoré par
    `.reapack-index.conf` (ligne `--ignore` à retirer avec le fichier). Vérifier qu'aucun `__startup.lua` ne le lance.
  - **Miroir de 8Waves en page web** : onglet de `NowUndo.html` qui reprend l'affichage de `NowUndo_8Waves.lua` (8 formes d'onde
    empilées, couleurs d'état, In / Out, tête, Cloud / Slicer, VU, Mute, saturation selon Out Vol) et, si possible, ses gestes au doigt
    (sélection, tap de statut, In / Out). Base existante : l'onglet Loopers du web (forme d'onde d'un looper, In / Out au doigt) et le
    pont `NowUndo_Twister_Web.lua` (`lv_wave`). À penser avec l'onglet Dashboard (même page, tablette + écran tactile).

- **GRAND CHANTIER « tout est rush » (validé sur le principe, à faire plus tard, par étapes)** :
  1. Moteur commun `NowUndo_Rush.lua` (langage des rushes sorti du Scenario), exécuté **directement par le Launchpad**
     (pas de détour par le Scenario : garder l'heure d'appui du REC calé) ; les mots qui ont une action Launchpad passent
     par elle (règles de groupe, Launch/GO, Exclu) ; cibles : rien = sélection (looper ou groupe), `l1`, `l1/l3`, **`g2`,
     `g1/g3` (sans parenthèses : `G(n)` reste le rappel de preset)** ; dans un scénario, pas sans cible = cible
     précédente du pas, sinon sélection.
  2. Rushes **d'usine** (lecture seule, illimités, ~40 fonctions : page 1 + Launch/GO, Exclu, Sync, Drop, pas du
     scénario, FX 1-4, pages Twister, presets) qui n'occupent pas les 64 rushes perso ; un pad = rush + cible
     (« REC du looper 3 » = `rec` + `l3`, pas d'entrée en plus).
  3. Page 1 et RC-505 = **dispositions de rushes** (défaut = disposition actuelle) ; pad = court / long / double
     (+ relâchement gate), les comportements suivent la fonction ; Ctrl+clic sur un pad = réaffecter ; bouton
     « Disposition d'usine » ; LED = état du 1er mot sur la cible du pad (REC : rouge / orange / clignote).
     Zones fixes : rangée du haut (loopers) et colonne de droite (groupes / pages / HOLD) ; couches Effects / Groups
     de la page 4 inchangées.
  4. Le web reprend les dispositions.

- **CHANTIER « Quantize global » (demandé, à faire plus tard)** : une action (rush + MIDI Learn) qui, activée,
  **quantise toutes les actions du looper** et pas seulement In/Out : REC (début / fin), Restart, activation /
  désactivation du Slicer, Cloud, Beat Repeat, Reverse, effets (slots FX), Stop/Play, etc., ainsi que les unités de
  **Rec Density**. Grille au choix : **cycle, temps, croche, double croche**. La grille est calculée sur **la durée
  de la boucle de chaque looper** (pas sur l'horloge globale). Comme les autres rushes, elle s'active pour **tous**,
  un **looper ciblé** ou **la sélection** (looper / groupe). Pistes : un état `qz` par looper dans le JSFX + une file
  d'actions en attente déclenchées au prochain point de grille (comme `*` / exclu), effets FX déclenchés par le
  Launchpad au même moment ; LED qui clignote en attente.
  **Contrainte (demandée)** : activer le quantize global ne doit **jamais modifier une boucle déjà calée** : In / Out
  existants et l'écart (largeur) restent tels quels (contrairement au bouton Quant actuel qui recale In / Out au
  changement) ; seules les actions **à venir** sont quantisées.
- **WARP étape 2 (à faire si le son plaît)** : mot de rush `snap 1/16 80%` (cible sélection / `l3` / `all`), grille par
  looper partagée avec le futur « Quantize global » ; bouton web / Launchpad ; swing éventuel.
- MIDI direct au JSFX via un JSFX « Clock » sur une piste Contrôle (horodatage à l'échantillon des appuis).
- Conflit possible entre les touches à une lettre du Scenario et les raccourcis du MIDI Learn quand sa fenêtre a le focus
  (options proposées : laisser, pause quand focus, pause seulement pour les touches du Scenario).
- Titre par pas de scénario ; poser un même rush sur plusieurs pads ; bouton pour désactiver le calage du Play (B2).
- Page Display / VU du Twister : coût MIDI déjà discuté, rien à faire.

## Outils de test (`tools/`)

- **`python3 tools/eelcomment.py f.jsfx`** (un `//` au milieu d'une ligne de code cache la suite : déjà arrivé) · **`python3 tools/eelorder.py f.jsfx`** (EEL2 : fonction appelée avant sa définition = « undefined » dans REAPER, invisible au banc Python ; à lancer après chaque modif du JSFX) · `python3 tools/lualoc.py f.lua` (locales au niveau principal) · `python3 tools/luabal.py f.lua` (équilibre des blocs ;
  l'écart de parenthèses peut être un faux positif dû à `"%("` dans un motif).
- `eel2py.py` + `bench.py` : traduisent le JSFX en Python pour mesurer clics / calage. Copier le JSFX en `v322.jsfx` /
  `v323.jsfx` / `v325.jsfx` (+ `cap.jsfx` pour `tdrop.py`) dans `tools/`, puis `cd tools && python3 tlat.py .` (REC calé), `tlat2.py .` (latence overdub),
  `tld.py .` (longueur d'import). Lent (plusieurs minutes).
- Tests de la page web (Playwright, Chromium préinstallé dans le cloud) : `node tools/holdtest.js`, `navtest.js`,
  `lvshot.js`, `lptest.js`, `acktest.js`, `legacy.js`, `realtest.js` (simule le `main.js` de REAPER avec `reaper_main.js`).
- Lua : `pip install lupa` donne un vrai Lua 5.4 (`import lupa.lua54`) : vérifier la syntaxe avec `load()`, et le Launchpad se
  charge sans GUI avec `VL_TEST = true` + un faux `reaper` (le script renvoie `VL`).

## 29 nov. : station Novation SL MkII = `NowUndo_SL25.lua` (non testé dans REAPER)

- Modèle Ableton (port 2, canal 1), écran par SysEx `F0 00 20 29 03 03 12 00 04 00 …` (repris du script `sl_volumes.lua` de l'utilisateur :
  `02 01 00 <ligne 1..4> 04 <72 car.> 00` (29 nov. : **72 caractères** = 8 cellules de 9 ; 36 = demi-écran seulement), lignes 1 / 3 = écran des encodeurs
  (haut / bas : noms / valeurs), 2 / 4 = écran montré après un fader / bouton (état de L1..L8 / Out Vol) ; clavier = **SL25 MkII** ; `01 01` = en ligne). Anneaux : CC 0x70+e (0..11), mode CC 0x78+e.
- CC relevés par l'utilisateur : transport 0x30..0x37 (Rewind, Forward, Stop, Play, Loop, Rec, bouton 7, bouton 8 ; 1 / 0), sélection 0x28..0x2F,
  faders 0x10..0x17 (absolus), encodeurs 0x38..0x3F (relatifs, bit 0x40 = négatif), knobs 0x08..0x0F (absolus).
- Transport (sélection + groupe) : Undo / Redo / Stop-Play / Restart / Replace / Rec-Dub ; **bouton 8 = SHIFT** (Rewind = Slicer, Forward = Cloud (29 nov., à la place de looper préc. / suiv.), Mute, Reverse,
  Multiply, Re-Rec, Clear Full) ; **bouton 7 = CLEAR** (demandé le 29 nov. ; **double appui < 0,4 s = Clear Full des 8 loopers**) ; **petit bouton après la rangée (CC 0x57) = INSTRUMENT** (29 nov., demandé ; appui = suivant, tenu + sélection n = instrument n, tenu + Rewind / Forward). Sélection = `sel_<n>` au Launchpad ;
  Shift + sélection n = page des encodeurs (LOOPER, PITCH, IN/OUT, SLICER, CLOUD, CLD LFO, FX 1-2, FX 3-4 = 4 premiers réglages des effets d'insert du looper).
  **Knobs = volume des pistes d'entrée 1..8** (pistes 2..9, courbe du fader REAPER, demandé le 29 nov.). Faders = Out Vol de L1..L8.
  **Page des encodeurs contextuelle** (`context_tick`, d'après le looper SÉLECTIONNÉ, pas la fenêtre ouverte) : changement de sélection = Cloud actif (`+24`) → CLOUD,
  Slicer actif (`+8`) → SLICER, sinon LOOPER ; Cloud / Slicer qui s'allume → sa page, qui s'éteint → recalcul ; slot FX qui s'allume (masque `6030+L`) → FX 1-2 / 3-4 ;
  Shift + sélection = page manuelle jusqu'au prochain évènement.
- Instruments (**30 nov. soir**) = **une piste par instrument** (`CFG.instr_first..instr_last` = 25..40, pistes qui ont un tap NU_MidiTap) ; instrument
  choisi = gmem 130996 (voir « MIDI DANS LE LOOPER »).
- **Bouton CC 0x55 = Beat Repeat en GATE** (appui = on, relâchement = off, demandé ; cmd 33 seulement si l'état diffère, LED = `+189`) ; **tant que le BR est actif, l'encodeur 7 = Dry/Wet du BR (param 60, `+194`) et l'encodeur 8 = fréquence du BR** (param 59 = fraction 0..9, lue en `+25`, quelle que soit la page ; 29 nov., demandé).
- **Pad XY** (CC 0x44 = X, 0x45 = Y, absolus, pas de message de toucher) : 2 réglages de la page affichée (`xy` de chaque page ; FX = réglages 1 / 2 du 1er effet de la page). Molette de modulation = port 1 (`B0 01`), ne pas cocher « Control » sur ce port.
- Test `tools/tsl25.lua` (lupa, faux REAPER) : 13 contrôles OK.

## 29 nov. : rushes glissés sur la page 7 du Twister + suppression propagée (non testé dans REAPER)

- **Glisser un rush** de la liste du Scenario et le lâcher sur un knob de la **fenêtre du Twister en page 7** (sous-page affichée 7a..7d) : le knob
  devient `rush_<id>` et son push d'avant est retiré (push = déclenche le rush). Plusieurs rushes : les suivants sur les knobs libres d'après.
  Le Scenario écrit le même dépôt dans `NowUndo_Macros/drop` (Launchpad) **et** `NowUndo_Macros/drop_tw` (Twister : `CU.drop_poll`, appelé dans `main`
  avec la géométrie de la grille) ; chacun ne le prend que si le curseur est sur sa fenêtre. Accusé `NowUndo_Macros/drop_tw_ok` (« page 7b, knob 6 »,
  ou « passe le Twister en page 7… ») affiché par le Scenario. Rush non continu sur un knob : affichage « push ».
- **Suppression / Couper d'un rush** : `H._tw_unassign` retire ses `k<n>=rush_<id>` de `custom`..`custom4` (les pushes réglés à la main restent) ;
  le Twister affiche aussi une case vide pour un rush qui n'existe plus (`CU.rush_load`, cache remis à zéro quand `NowUndo_Macros/rev` change).
- Test `tools/trush_tw.lua` (11 contrôles OK).

## 30 nov. : rush INSTRU (non testé dans REAPER) — REMPLACÉ le soir même par « une piste par instrument » (voir MIDI DANS LE LOOPER)

- Demandé (simplifié par l'utilisateur : « une seule piste, 1 container ») : **piste 25** (`VL.config.instr_track`) = un container qui contient tous les instruments.
  Rush **`instru 3`** = slot 3 du container **allumé, les autres bypassés** (exclusif), container allumé, piste 25 armée en monitoring ; **`instru next`** /
  **`instru prev`** = slot suivant / précédent (courant = 1er slot actif). Scenario → commande `instru_<n|next|prev>` (`NowUndo_VLcmd/q`) → `VL.instr`
  (Launchpad, pas en miroir). Adresse d'un effet du container : `0x2000000 + i·(TrackFX_GetCount+1) + c + 1`. Relâchement d'un gate / toggle = rien.
  **SL25** : même logique (bouton INSTRUMENT = slot suivant, tenu + sélection n = slot n), il relit le slot actif. Le routage piste 25 → entrée est fait à la main.
  Tests `tools/tinstr.lua` (Launchpad, 7), `tools/tinstru_rush.lua` (mots), `tools/tsl25.lua` (23).

## 30 nov. : MIDI DANS LE LOOPER (étape 1, non testé dans REAPER)

- Décision (l'utilisateur) : plus de looper MIDI séparé (`NowundoMidi.jsfx` abandonné) : le looper audio enregistre AUSSI les notes de l'instrument,
  **en MIDI seulement** (l'audio de l'instrument peut toujours entrer par une entrée si l'utilisateur la route : son choix) ; capture **après
  l'arpégiateur** ; plus tard : éditer dans le piano roll / déposer la boucle dans la timeline ; transformations (reverse, slicer, pitch…).
- **`NowUndo/NU_MidiTap.jsfx`** = un par **piste d'instrument** (30 nov. soir, décidé : « une piste par instrument », l'ancien container
  multitimbral / `NU_MidiChan` / `instru multi` est **supprimé**), juste avant l'instrument (après un arpégiateur). slider1 = **numéro
  d'instrument** (posé par le Launchpad). Notes en direct : passent **seulement si l'instrument est choisi** (gmem **130996** = son numéro ;
  0 = tout passe) — le **canal du clavier n'a aucune importance** (claviers qui n'émettent que sur le canal 1) ; publiées en gmem **130000**
  (compteur, 512 × **6** : heure du bloc, offset, status, d1, d2, **instrument**) ; changer d'instrument relâche les notes tenues.
  Rejeu : lit **134000 + looper·1600** (compteur, 256 × 6) et ne joue que les notes de **son** instrument, un bloc après l'écriture ; `130995` battement.
- **JSFX V3.27** : slider75 `mx_on` (**MIDI Rec**, bouton **M** au-dessus du carré A / D ; commande **46** arg 0 bascule / 1 on / 2 off ;
  publié `112000 + (i*3+part)*20` **+9** (on) / **+10** (nb de notes)). Notes rangées à leur **position dans le buffer** (`mx_*`, mémoire
  127 300 000..127 362 000) : 10 couches (parts 1-3 + historique 1..7), 1200 notes / couche ; note = début, longueur (chemin de la tête), clé
  canal·128+note, vélocité (0 = effacée). Les couches suivent `switch_history_slot` (copie de la couche quittée : nouvelle couche, warp, drop) sauf
  `mx_nocarry` (undo / redo / part / clear / import / nouveau REC). Entrée en REC = couche vidée ; fin du 1er REC = `mx_norm`. Enregistrement en
  1 / 8 / 3 / 4 / 5 / 6 quand MIDI Rec est on (position = `pos` à l'arrivée, reculée d'un bloc si le tap a été calculé au bloc d'avant). Pédale de
  sustain repliée dans la longueur. Lecture (`mx_tick`, fin de @sample) : la tête déclenche les notes qu'elle croise (speed, In / Out, BR, slicer,
  pitch = transposition arrondie), un bloc d'avance (sauf Slicer / ping-pong), longueur décomptée sur le chemin de la tête ; saut = notes coupées
  (note posée 10 ms avant le point d'arrivée jouée quand même) ; Stop / Mute / One-Shot muet = coupées ; **Replace** efface les notes croisées
  (Auto-Replace : seulement porte ouverte ou note tenue). Reverse : ordre des notes inversé, chaque note jouée à l'endroit (étape 2). MIDI Rec on =
  pas de transposition / sampler par le clavier sur ce looper. Rush **`midi`** / `midi off` (palette Modes). **Témoin** dans le bandeau du looper quand M est allumé : « MIDI : tap OK | recues n | boucle n notes | jouees n » ou « PAS DE TAP » (`mx_nrcv`, `mx_nsent`).
- **Instruments = une piste chacun** (Launchpad `VL.instr_tick`, toutes les 2 s) : pistes `instr_first..instr_last` (25..40) ; toute piste
  qui a un instrument (`TrackFX_GetInstrument`) reçoit un tap **juste avant l'instrument** s'il n'en a pas (`TrackFX_AddByName(...,-1000-inst)`),
  les taps sont numérotés 1, 2, 3… dans l'ordre des pistes, les pistes sont **armées en monitoring** (jamais désarmées). `VL.instr_list`.
  `instru n` / `next` / `prev` (rush, commande `instru_…`) = gmem 130996 = n (`VL.instr`) ; **SL25** pareil (bouton INSTRUMENT, `ins_read` liste
  les pistes qui ont un tap, nom = nom de la piste). Les boucles gardent **l'instrument d'origine** (clé = instrument·128 + note, vélocité +
  128·canal d'origine). **Routage** : les pistes d'instruments vont au master (pas dans une entrée), sinon l'audio entre aussi dans le looper
  (choix de l'utilisateur). Le son d'une boucle MIDI sort sur la piste de l'instrument (effets / Out Vol / Mute du looper ne s'y appliquent pas).
- Tests : `tools/tmidi.py` (19 : rejeu, durée, position, dub / undo / redo, pitch, stop, replace + undo, tap en retard, speed ×2, clear, 2 instruments / canal d'origine),
  `tools/tmidi_al.py` (note et clic audio joués ensemble = même position), `tools/tinstr.lua` (13 : taps posés / numérotés, armement, instru n / next / prev).
- Reste (étape 2) : vrai reverse (note jouée depuis sa fin), Multiply, dub A (compensé) pour le MIDI, CC / pitch bend, notes de la tête Cloud,
  export vers la timeline / piano roll et réimport.

## Journal du 2 au 4 déc. 2026 (déplacé de CLAUDE.md le 5 déc.)

- **2 déc.** : `*` sur un looper vide = cycle du maître (`sync_ready` du Scenario ; 1er REC compté depuis l'appui, sortie 30 ms avant) ;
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
- **2 déc.** : tap NU_MidiTap : l'utilisateur peut insérer ce qu'il veut entre le tap et le synthé ; le Launchpad ne déplace plus le tap s'il est AVANT l'instrument (même dans un autre container / au 1er niveau). Non testé dans REAPER.
- **2 déc.** : nettoyage : supprimés JSFX V3.6.10 et V3.19..3.26, `8Looper_Panel`, `virtual_launchpad_web`, `DashBoard`, anciens scripts de `NowUndo/Scripts/` (racine), `NowUndo_Web_Package`, `openners`, `__pycache__`. Gardé : `Scripts/__startup.lua`, `NowUndo/README.md` (très ancien, à réécrire).
- **2 déc.** : base propre : branche `dripsody-dev`, ce fichier résumé, ancien `CLAUDE.md` → `docs/HISTORIQUE.md`.

## Journal du 5 au 6 déc. 2026 (déplacé de CLAUDE.md le 6 déc., branche `ccr-f1fd7d65-mh4fv4`)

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

## Journal du 6 au 9 déc. 2026 (déplacé de CLAUDE.md, branche `claude/magical-carson-398z7u`, base de `dripsody-dev3`)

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

## Journal du 9 déc. (branche `dripsody-dev3` / `claude/elegant-ritchie-w1eber`)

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

- **9 déc. (REC>DUB + Reverse / Auto Reverse partout)** : même démarche que l'Auto (la logique qui n'était que dans les pads du Launchpad passe
  dans le JSFX). **Reverse intelligent** (cmd 50) : appui court = reverse on / off, ou retour en NORMAL si le looper est en AUTO REV ;
  appui long (arg 1) = reverse de l'appui annulé + AUTO REV on, sauf si l'appui court vient de sortir de l'AUTO REV (drapeau `rv_exit`).
  **REC>DUB** : mode global gmem **6090** ; le JSFX surveille la fin du 1er REC (état 1 ou 8 → 2, `rd_prev`) et part directement en overdub
  (mode ou `rd_once` = cette prise seulement) ; cmd 51 = geste long du pad REC (prise vide annulée + mode on / off), 52 = rush `overdub`,
  53 = bascule du mode (anti-rebond 0,3 s pour les groupes). Launchpad : `rec_dub_tick` ne renvoie plus rien (il suit gmem 6090 pour la LED et
  la sauvegarde) ; MIDI Learn : appui long REC / REVERSE sans Launchpad, bouton Custom « REC>DUB (mode) » (Twister + MIDI Learn + web, `CU_BTNS`
  / `DB.B`), `CMD.reverse = 50` partout sauf les pads du Launchpad (qui gardent leur logique à 3 états en Lua : cmd 4 / 5). Rush `overdub` :
  direct (cmd 52). Bancs `trecdub.py`, `tretour_classic.lua`, `toverdub.lua`. Non testé dans REAPER.

- **9 déc. (Auto intelligent partout)** : la logique du pad AUTO (looper vide = Auto + REC qui attend le signal, état 7 ; boucle = Auto +
  Auto-Replace tout de suite ; éteindre = Auto-Replace coupé, REC encore en attente annulé par un clear, puis Auto coupé ; un REC déjà
  parti continue) passe **dans le JSFX** : commande **49** (arg 0 bascule, 1 ON, 2 OFF), états acceptés pour l'Auto-Replace : arrêt, lecture,
  Multiply (pas pendant REC / Dub / Replace : seul Auto s'allume). Tables de commandes : Launchpad (`CMD.auto`), MIDI Learn (`CMD.auto` + bouton Custom
  « Auto Rec »), Twister (`CU_BTNS` + `twisterinoutreset.lua`), web (`DB.B` « auto »), pédalier. `VL.auto_pad` n'envoie plus qu'un « auto »
  par looper qui diffère. **Pas touché** : Scenario / rushes (`H.auto` = cmd 19 brute, ils enchaînent `rec` / `replace` eux-mêmes). Banc
  `tools/tauto_smart.py` (9 contrôles OK), `trepgrp.py` OK. Non testé dans REAPER (JSFX à recharger : rouvrir le projet).

- **9 déc. (vrai retour MIDI des learns classiques)** : case **Return** sur une ligne classique = état réel du looper visé (looper
  nommé, sinon sélection), renvoyé à la sortie MIDI quand il change (`RT.poll`, toutes les 0,1 s). Boutons : REC, Stop/Play, Replace,
  Auto-Replace, Multiply (état gmem +2), Reverse, Auto Rev, Cloud, Beat Repeat, Mute, Auto Rec, Link P/S, Warp, Dub A/D, Slicer :
  127 allumé / 0 éteint. Knobs « param » (Volume, Mix, Fade, Feedback…) : valeur 0..127 lue dans le looper (changer de sélection
  renvoie la valeur du nouveau looper). Pour ces cibles l'ancien écho de l'appui (127 / 0) est supprimé ; pas d'écho de la valeur
  qu'on vient de tourner. Actions sans état (Clear, Undo, Restart, Part…), In/Out/Width, Twister (renvoyé par son script) : inchangé.
  MIDI Learn **`9dec-retour2`**. Banc `tools/tretour_classic.lua` (10 contrôles OK ; `tdblearn`, `tlearn_dual`, `tlearn_tabs` sans
  régression). Non testé dans REAPER.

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


### 9 déc. (soir, 4) — pads perso, étape 2
Page 1 du Launchpad personnalisable : couche `VL.p1o_*` (parse / apply / tick / menu) dans `virtuallaunchpad_main.lua`, ExtState `NowUndo_Macros/p1o`, pseudo-macros pour les rushes écrits, `BIND[1]` remplacé par un proxy dynamique (appui long / double via popt). Banc `tools/tpage1.lua`.

## Journal du 9 au 11 déc. 2026 (déplacé de CLAUDE.md le 13 déc., branche `dripsody-dev4`)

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
