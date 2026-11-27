# Plan des modifications : UPG-VPP pour l'EPC LOL

Ce document recense **toutes** les suppressions, modifications et ajouts prévus dans le fork, et ce dont ils dépendent hors du dépôt. Il doit être mis à jour à chaque changement : passer le statut à « Fait », avec le commit.

## Objectif

1. Compiler UPG directement sur **VPP 26.10 officiel**, sans la version retouchée de Travelping (`fpp-vpp`). On ne modifie VPP que si un test ou la production montre que c'est nécessaire.
2. Faire porter à UPG **les rôles SGW-U et PGW-U sur la même instance**, en gardant le SGW-C et le PGW-C séparés côté Open5GS (deux sessions PFCP, Sxa et Sxb).
3. Sortir le SGW-U noyau d'Open5GS (`ogstun`) du chemin des données, pour que le débit ne dépende plus que de VPP.
4. Remplacer erGW par notre Open5GS modifié comme plan de contrôle d'UPG.

## Bilan

| Domaine | Supprimé | Modifié | Ajouté | À surveiller |
|---|---|---|---|---|
| Dépôts et build | 1 | 3 | 1 | 0 |
| Patches VPP (39 chez Travelping) | 31 non repris | 0 | 0 appliqué au départ | 8 |
| Plugin UPF | 0 | 0 | 4 | 0 |
| Tests | 0 | 2 | 6 | 0 |
| Documentation | 0 | 1 | 2 | 0 |

Statuts : **À faire**, **En cours**, **Fait**, **À valider** (dépend d'un test).

## 1. Dépôts et build

Le plugin trouve VPP à la compilation par `find_package(VPP)` (`upf-plugin/cmake/FindVPP.cmake`). Il peut donc se compiler contre les paquets officiels de VPP, sans `fpp-vpp`.

| # | Type | Élément | Détail | Statut |
|---|---|---|---|---|
| D1 | Suppression | Sous-module `vpp-base` | Retirer l'entrée de `.gitmodules` et le dossier `vpp-base`, qui pointent vers `travelping/fpp-vpp` | À faire |
| D2 | Modification | Build : `Makefile`, `build/buildenv.sh`, `upf-plugin/Makefile` | Compiler contre VPP 26.10 officiel : paquets FD.io (`vpp`, `vpp-dev`, `vpp-plugin-core`, `vpp-plugin-dpdk`), ou VPP compilé depuis le tag `v26.10` | À faire |
| D3 | Modification | `Makefile` (`BASE_REPO`, `BUILDER_REPO`, `UPG_REPO`) | Pointent vers `quay.io/travelping/...` : passer sur notre registre d'images | À faire (registre à choisir) |
| D4 | Modification | `build/ci-build.sh`, `build/get-images-names.sh`, `build/ensure-upg-image-to-retag.sh` | Mêmes registres en dur que D3, et références à l'image `fpp-vpp` | À faire |
| D5 | Ajout | Notre image de base (Dockerfile) | VPP 26.10 officiel, plus les dépendances du plugin repérées dans `upf-plugin/CMakeLists.txt` : Hyperscan (détection d'applications) et libnl | À faire |

## 2. Patches VPP

**Point de départ : VPP 26.10 officiel, sans aucun patch.** Les 39 patches de Travelping ne sont pas repris d'office. Leur analyse détaillée reste dans [`rebase-vpp-26.10/patch-audit.md`](rebase-vpp-26.10/patch-audit.md) et sert de référence si un problème apparaît.

### 2.1 Non repris (31)

| Raison | Patches |
|---|---|
| Déjà dans VPP 26.10 | 0005, 0006, 0014, 0021, 0025, 0032, 0033, 0035, 0036, 0037, 0038, 0040, 0043 |
| Corrigé autrement ou obsolète | 0003, 0011, 0020, 0026 (**à confirmer par T3**) |
| Propre à l'environnement de Travelping (build, CI, outils) | 0001, 0004, 0039, 0041 |
| Propre aux tests de Travelping, remplacé par M2 | 0008 |
| Fonction dont on n'a pas besoin | 0042 (af_xdp en mode SKB : on utilise DPDK), 0018 (namespace réseau par défaut de `linux-cp`), 0009, 0017 et 0034 (renommage d'interfaces et de nœuds en cours de route), 0029 (pages mémoire de 4 Ko : on utilise des hugepages) |
| Revert sans justification | 0012 (trace af_packet), 0028 (remplacé par la modification de test M1) |
| Remplacé par une option d'UPF | 0002 (remplacé par l'ajout A4) |

### 2.2 À surveiller (8)

Ils ne sont pas appliqués au départ. On les réintroduit, en les réécrivant pour 26.10 si besoin, seulement si le symptôme apparaît.

| Patch | Sujet | Symptôme qui justifierait de le réintroduire | Détecté par |
|---|---|---|---|
| 0030 | Notification TCP forcée | Le proxy de détection d'applications par URL laisse des connexions mal fermées | T3 |
| 0027 | Revert « chemins drop » de la FIB | Les routes blackhole venant de FRR se comportent mal dans VPP | T4 |
| 0023 | Stats du tas en temps constant | Pertes de paquets sur les workers pendant la collecte des statistiques | T6 |
| 0031 | Timeout de synchronisation 1 s → 5 s | Blocages ou arrêts sous forte charge (barrière entre threads) | T6 |
| 0013 | Dépassement de buffer DPDK | Corruption ou plantage côté DPDK | T6 |
| 0019 | 64 exportateurs IPFIX au lieu de 5 | Besoin de plus de 5 collecteurs IPFIX | Configuration |
| 0010 | Checksum avec offload dans le NAT44-ED | Si on utilise le NAT de VPP dans UPG : checksums faux | Si NAT utilisé |
| 0015 | Tag dans le détail des interfaces | Si on utilise les tags d'interface de l'API | Si utilisé |

## 3. Plugin UPF (`upf-plugin/upf`)

Aucune suppression de code n'est prévue.

### 3.1 Ajouts

| # | Ajout | Détail | Fichiers concernés | Statut |
|---|---|---|---|---|
| A1 | **Rôle SGW-U** (sessions Sxa venant du SGW-C) | Session SGW : une PDR côté accès sur l'extrémité S1-U, avec retrait de l'en-tête GTP, et une FAR qui recrée l'en-tête vers l'extrémité S5-U du PGW-U (et l'inverse). La création d'en-tête GTP n'est pas limitée à un sens (`upf_sxu_1_provide_actions.c`), donc ça devrait déjà marcher. Valider d'abord par T1, et ne compléter le code que si T1 échoue | `sxu/`, `rules/upf_gtpu_*` | À valider |
| A2 | **Mise en tampon du trafic descendant (BAR)** et **Downlink Data Report** | Appliquer les actions `BUFF` et `NOCP` d'une FAR : garder les paquets descendants dans une file par session, bornée par `DL Buffering Duration` et `Suggested Packet Count`. Envoyer une PFCP Session Report Request avec un Downlink Data Report (PDR ID) au SGW-C, qui déclenche le paging via le MME. Vider la file quand la FAR repasse en `FORW`. Les IE PFCP sont déjà décodés (`pfcp_proto.c`), et l'envoi de rapports existe déjà pour les URR (`upf_pfcp_server.c`) | Nouveau module de tampon, `rules/upf_forward_node.c`, `sxu/upf_sxu_3_compile_rules.c`, `pfcp/upf_pfcp_handlers.c`, `pfcp/upf_pfcp_server.c` | À faire |
| A3 | **Enchaînement interne SGW-U → PGW-U** (version 2) | Si la destination d'une FAR est une extrémité GTP-U de la même instance, passer le paquet directement à la recherche de PDR de la session locale, sans réencapsuler. En version 1, le paquet est réencapsulé puis décapsulé par VPP, sans modification de code | `rules/upf_gtpu_encap_node.c`, `rules/upf_forward_node.c` | À faire (après A1) |
| A4 | **Réglage du réassemblage IPv4** | Option de configuration UPF qui appelle `ip4_full_reass_set()` au démarrage, avec `max_reassembly_length` 8 par défaut. Remplace le patch 0002 | `upf.c`, `upf_cli.c` | À faire |

### 3.2 Adaptations d'API

Elles seront à compléter pendant la première compilation contre VPP 26.10 (étape 2 de la section 7) : une ligne par API de VPP qui a changé depuis 24.02, avec le fichier corrigé.

### 3.3 Hors périmètre de ce document (rappel)

- Framed routes : l'IE est décodé mais pas appliqué. À ajouter seulement si le besoin apparaît.
- Haute disponibilité par pod de secours (rejeu des sessions PFCP, conservation du Recovery Time Stamp, TEID identiques) : sujet H10 de la conception, à documenter à part.

## 4. Tests

| # | Type | Élément | Détail | Statut |
|---|---|---|---|---|
| M1 | Modification | `upf-plugin/test/e2e/upg_test.go` | Choisir les cœurs dans l'affinité du processus (`sched_getaffinity`), pas parmi tous les CPU de la machine. Remplace le patch 0028 | À faire |
| M2 | Modification | Configuration VPP des tests UPF | Régler `heapsize 2G` dans la config de démarrage des tests UPF, au lieu de patcher le cadre de test de VPP. Remplace le patch 0008 | À faire |
| T1 | Ajout | Scénario EPC Open5GS et interop PFCP | SGW-C et PGW-C Open5GS séparés, deux sessions PFCP sur la **même** instance UPG. Attachement, trafic montant et descendant, détachement. Vérifier en même temps l'interop PFCP, puisque Open5GS remplace erGW (le seul plan de contrôle avec lequel UPG tourne en production) : association et heartbeat, Network Instance, F-TEID alloués par UPG (FTUP), URR pour la taxation, QER, modification et suppression de session, comportement en cas d'erreur PFCP | À faire |
| T2 | Ajout | Scénario veille et paging | UE en veille, arrivée de trafic descendant : mise en tampon, Downlink Data Report, paging, vidage de la file. Valide A2 | À faire |
| T3 | Ajout | Non-régression TCP | Tests proxy et PFCP d'UPF sur la pile TCP de VPP 26.10. Décide de 0026 et 0030 | À faire |
| T4 | Ajout | Routes blackhole via `linux-cp` | Route blackhole posée par FRR (pool UE et pool public) : vérifier que le trafic vers une adresse non attribuée est jeté, et que les /32 posés par UPF (`upf_session_dpo.c`) restent prioritaires. Décide de 0027 | À faire |
| T5 | Ajout | Relais roaming S1-U → S8-U | Visiteur en home-routed : UPG ne fait que le SGW-U, vers un PGW externe | À faire |
| T6 | Ajout | Charge et débit (TRex) | Mesure en paquets par seconde et en Gbit/s, avec notre profil de trafic : version 1 (réencapsulation) puis version 2 (A3). Surveiller aussi les pertes pendant la collecte des stats et les blocages entre threads (décide de 0023, 0031 et 0013) | À faire |

## 5. Documentation

| # | Type | Élément | Détail | Statut |
|---|---|---|---|---|
| R1 | Modification | `README.md` | Les QER y sont notés « not yet working » alors qu'ils sont appliqués (gate et MBR dans `rules/upf_forward_node.c`) : corriger. Indiquer la compilation sur VPP officiel (D2). Ajouter le rôle SGW-U après A1, et retirer BAR des manques après A2 | À faire |
| R2 | Ajout | `docs/rebase-vpp-26.10/` | Audit des 39 patches de Travelping, script `audit.sh`, `presence.py` | Fait (`dddf654`, `8b2e8ff`) |
| R3 | Ajout | `docs/PLAN-MODIFICATIONS.md` | Ce document | Fait |

## 6. Dépendances hors dépôt

| Où | Ce qui doit être vrai | Lié à |
|---|---|---|
| Open5GS (modifié, remplace erGW) | Le plan de contrôle d'UPG est notre Open5GS modifié, pas erGW. Le Network Instance envoyé dans les PDR et FAR doit correspondre aux noms `upf nwi` (le nom de l'APN, par exemple `internet` et `ims`). Laisser UPG allouer les F-TEID : `upf specification release 16` annonce FTUP | T1 |
| Open5GS | SGW-C et PGW-C **restent séparés**. Leurs règles de choix doivent envoyer le SGW-U et le PGW-U d'une même session sur la **même** instance UPG, sinon le S5-U repasse par le réseau | A1, A3, T1 |
| Open5GS | Le SGW-C doit gérer le Downlink Data Report et le paging via le MME (S11 Downlink Data Notification) | A2, T2 |
| Réseau | Le VLAN S5-U (1008) reste utile : bascule sur une autre instance, ou SGW-U et PGW-U séparés | A1 |
| FRR + `linux-cp` | Les routes blackhole des pools sont synchronisées dans VPP | T4 |
| FD.io | Paquets officiels VPP 26.10 disponibles pour notre distribution, sinon compilation depuis le tag `v26.10` | D2, D5 |

## 7. Ordre de réalisation

1. D1 à D5 : retirer `fpp-vpp`, compiler sur VPP 26.10 officiel, choisir le registre d'images.
2. Corriger les API de VPP qui ont changé depuis 24.02, et les noter en 3.2.
3. Repasser `make test` et `make e2e` avec M1 et M2, puis T3 et A4. Réintroduire un patch de la section 2.2 seulement si son symptôme apparaît.
4. T1, puis A1 si T1 échoue. T5.
5. A2, puis T2.
6. T4.
7. A3, puis T6. R1 au fil de l'eau.
