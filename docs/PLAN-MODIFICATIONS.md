# Plan des modifications : UPG-VPP pour l'EPC LOL

Ce document recense **toutes** les suppressions, modifications et ajouts prévus dans le fork, et ce dont ils dépendent hors du dépôt. Il doit être mis à jour à chaque changement : passer le statut à « Fait », avec le commit.

## Objectif

1. Passer la base VPP de 24.02 à **26.10**.
2. Faire porter à UPG **les rôles SGW-U et PGW-U sur la même instance**, en gardant le SGW-C et le PGW-C séparés côté Open5GS (deux sessions PFCP, Sxa et Sxb).
3. Sortir le SGW-U noyau d'Open5GS (`ogstun`) du chemin des données, pour que le débit ne dépende plus que de VPP.

## Bilan

| Domaine | Supprimé | Modifié | Ajouté | En attente |
|---|---|---|---|---|
| Dépôts et build | 0 | 4 | 1 | 0 |
| Patches VPP (`fpp-vpp/vpp-patches`, 39 au départ) | 20 | 9 réécrits | 0 | 1 (0027) |
| Plugin UPF | 0 | 0 | 4 | 0 |
| Tests | 0 | 1 | 6 | 0 |
| Documentation | 0 | 1 | 2 | 0 |

Statuts : **À faire**, **En cours**, **Fait**, **À valider** (dépend d'un test).

## 1. Dépôts et build

| # | Type | Élément | Détail | Statut |
|---|---|---|---|---|
| D1 | Ajout | Fork de `travelping/fpp-vpp` | Nécessaire pour porter les patches VPP. Sous `testoti82837/fpp-vpp` | À faire (fork à créer sur GitHub) |
| D2 | Modification | `.gitmodules` | `vpp-base` pointe vers `git@github.com:travelping/fpp-vpp.git` : le faire pointer vers le fork D1, en HTTPS | À faire |
| D3 | Modification | `fpp-vpp/vpp.spec` | `VPP_BRANCH=stable/2402`, `VPP_RELEASE=v24.02`, `VPP_COMMIT=80e95038…` → `stable/2610`, `v26.10`, commit `18220f24` (ou plus récent sur `stable/2610`) | À faire |
| D4 | Modification | `Makefile` (`BASE_REPO`, `BUILDER_REPO`, `UPG_REPO`) | Pointent vers `quay.io/travelping/...` : passer sur notre registre d'images | À faire (registre à choisir) |
| D5 | Modification | `build/ci-build.sh`, `build/get-images-names.sh`, `build/ensure-upg-image-to-retag.sh` | Mêmes registres en dur que D4 | À faire |

## 2. Patches VPP (`fpp-vpp/vpp-patches`)

Le détail et les preuves de chaque décision sont dans [`rebase-vpp-26.10/patch-audit.md`](rebase-vpp-26.10/patch-audit.md). Sur 39 patches : **20 supprimés, 9 gardés tels quels, 9 réécrits, 1 en attente**.

### 2.1 Supprimés (20)

| Patch | Sujet | Raison de la suppression |
|---|---|---|
| 0003 | Bump scapy to v2.4.4 | VPP 26.10 est déjà en scapy 2.4.5 |
| 0005 | PAPI: add socket import to provider | Déjà en amont |
| 0006 | vnet: install fib_entry_track/fib_walk headers | Déjà en amont |
| 0011 | GRE KEY support for tunnel matching | Réimplémenté en amont (`74cf9657`), API différente. UPF ne l'utilise pas |
| 0012 | Revert « devices: add tx trace for af-packet » | Revert non justifié, qui ne touche que la trace de débogage. UPF n'utilise pas af_packet |
| 0014 | vlib: include dma.h into install header files | Déjà en amont |
| 0020 | ip: fix crash in ip4_neighbor_advertise | Corrigé autrement en amont (`3ac2ac53`), même résultat |
| 0021 | test: fix import in vpp_ipsec.py | Déjà en amont |
| 0025 | fix: avoid scan of PCI devices | Déjà en amont (`05c625f1`) |
| 0026 | fix: delete session properly if rst came for ready session | Chemin réécrit en amont (`625d7391`). **À confirmer par T3** |
| 0028 | Revert « vlib: add error checks to thread pinning » | Remplacé par la modification de test M1. En production, l'échec d'épinglage doit rester bloquant |
| 0032 | fix load_balance_pool not taking barrier on removal | Déjà en amont (`d6c8d33f`) |
| 0033 | fix: af_xdp: invalid recvmsg argument | Déjà en amont (`421964a8`) |
| 0035 | vlib: fix typo in ASAN stack size calculation | Déjà en amont (`7538c864`) |
| 0036 | vlib: fix typo in ASAN fiber switching | Déjà en amont (`495cc71f`) |
| 0037 | memif: fix invalid pointer after suspend | Déjà en amont (`e55ba7e8`) |
| 0038 | http_static: fix memory hss_session using after be freed | Déjà en amont (`bf0a6f88`) |
| 0040 | vppinfra: fix mhash oob after unset and add tests | Déjà en amont (`70328922`) |
| 0043 | af_xdp: processing free buffer | Déjà en amont (`4e93a82b`) |
| 0002 | Increase reassembly limit | Remplacé par l'ajout A4 (réglage au démarrage via `ip4_full_reass_set()`) |

### 2.2 Gardés tels quels (9)

Ils s'appliquent sans conflit sur 26.10.

| Patch | Sujet | Remarque |
|---|---|---|
| 0001 | CI and build infrastructure adjustments | Spécifique au build |
| 0004 | Add downstream marker | Spécifique au build |
| 0010 | nat: fix handling checksum offload in nat44-ed | À proposer à FD.io |
| 0013 | dpdk: fix buffer overrun | À proposer à FD.io |
| 0015 | vnet: fix returning tag in interface details | À proposer à FD.io |
| 0017 | Rename VPP node error counters | Va avec 0034 |
| 0019 | ipfix-export: IPFIX_EXPORTERS_MAX 5 → 64 | Utilisé par l'export IPFIX d'UPF |
| 0023 | vppinfra: collect heap stats in constant time | Évite des pertes de paquets sur les workers |
| 0039 | skip unnecessary slow assert in debug | Builds debug |

### 2.3 Réécrits (9)

Ils sont toujours nécessaires, mais ne s'appliquent plus.

| Patch | Sujet | Ce qu'il faut adapter | Priorité |
|---|---|---|---|
| 0030 | [CENNSO-2440] force tcp app notification | Pile TCP refactorée (`625d7391`). Réintroduire `TCP_CONN_APP_DONT_NOTIF` et `TCP_CONN_FORCE_NOTIFY` dans le nouveau code | Haute (proxy UPF) |
| 0009 | stats: handle interface renames properly | Recréer `src/vnet/interface/stats.h` et adapter `stats.c`. `vlib_stats_rename_symlink` existe toujours | Haute |
| 0034 | don't rename nodes of tunnel interfaces | Ajouter `has_common_nodes`. `vxlan_gpe.c` est maintenant dans `src/plugins/vxlan-gpe/` | Haute |
| 0018 | lcp: use clib_netns_open() for the default netns | `lcp.c` ouvre encore `/var/run/netns/%s` à la main | Moyenne |
| 0029 | align buffers to page boundary | Le code amont saute toujours les buffers à cheval sur deux pages | Moyenne |
| 0042 | af_xdp: support skb mode | L'API af_xdp est passée en 1.2.0 (drapeaux multi-buffer, mac-reuse) : ajouter le mode SKB | Selon déploiement |
| 0031 | increase sync timeout 1.0 → 5.0 | Seul le contexte a changé | Faible (trivial) |
| 0041 | cli: add VPP_CLI_SOCKET env variable | `vppctl.c` a changé | Faible (trivial) |
| 0008 | Use heapsize 2G for UPG-VPP tests | `test/asf/asfframework.py` a changé | Tests |

### 2.4 En attente (1)

| Patch | Sujet | Décision |
|---|---|---|
| 0027 | Revert « fib: fix fib_path_create() with drop targets » | Dépend du test T4 : on garde le comportement amont si les routes blackhole marchent sans ce revert |

## 3. Plugin UPF (`upf-plugin/upf`)

Aucune suppression de code n'est prévue.

### 3.1 Ajouts

| # | Ajout | Détail | Fichiers concernés | Statut |
|---|---|---|---|---|
| A1 | **Rôle SGW-U** (sessions Sxa venant du SGW-C) | Session SGW : une PDR côté accès sur l'extrémité S1-U, avec retrait de l'en-tête GTP, et une FAR qui recrée l'en-tête vers l'extrémité S5-U du PGW-U (et l'inverse). La création d'en-tête GTP n'est pas limitée à un sens (`upf_sxu_1_provide_actions.c`), donc ça devrait déjà marcher. Valider d'abord par T1, et ne compléter le code que si T1 échoue | `sxu/`, `rules/upf_gtpu_*` | À valider |
| A2 | **Mise en tampon du trafic descendant (BAR)** et **Downlink Data Report** | Appliquer les actions `BUFF` et `NOCP` d'une FAR : garder les paquets descendants dans une file par session, bornée par `DL Buffering Duration` et `Suggested Packet Count`. Envoyer une PFCP Session Report Request avec un Downlink Data Report (PDR ID) au SGW-C, qui déclenche le paging via le MME. Vider la file quand la FAR repasse en `FORW`. Les IE PFCP sont déjà décodés (`pfcp_proto.c`), et l'envoi de rapports existe déjà pour les URR (`upf_pfcp_server.c`) | Nouveau module de tampon, `rules/upf_forward_node.c`, `sxu/upf_sxu_3_compile_rules.c`, `pfcp/upf_pfcp_handlers.c`, `pfcp/upf_pfcp_server.c` | À faire |
| A3 | **Enchaînement interne SGW-U → PGW-U** (version 2) | Si la destination d'une FAR est une extrémité GTP-U de la même instance, passer le paquet directement à la recherche de PDR de la session locale, sans réencapsuler. En version 1, le paquet est réencapsulé puis décapsulé par VPP, sans modification de code | `rules/upf_gtpu_encap_node.c`, `rules/upf_forward_node.c` | À faire (après A1) |
| A4 | **Réglage du réassemblage IPv4** | Option de configuration UPF qui appelle `ip4_full_reass_set()` au démarrage, avec `max_reassembly_length` 8 par défaut. Remplace le patch 0002 | `upf.c`, `upf_cli.c` | À faire |

### 3.2 Hors périmètre de ce document (rappel)

- Framed routes : l'IE est décodé mais pas appliqué. À ajouter seulement si le besoin apparaît.
- Haute disponibilité par pod de secours (rejeu des sessions PFCP, conservation du Recovery Time Stamp, TEID identiques) : sujet H10 de la conception, à documenter à part.

## 4. Tests

| # | Type | Élément | Détail | Statut |
|---|---|---|---|---|
| M1 | Modification | `upf-plugin/test/e2e/upg_test.go` | Choisir les cœurs dans l'affinité du processus (`sched_getaffinity`), pas parmi tous les CPU de la machine. Remplace le patch 0028 | À faire |
| T1 | Ajout | Scénario EPC Open5GS et interop PFCP | SGW-C et PGW-C Open5GS séparés, deux sessions PFCP sur la **même** instance UPG. Attachement, trafic montant et descendant, détachement. Vérifier en même temps l'interop PFCP, puisque Open5GS remplace erGW (le seul plan de contrôle avec lequel UPG tourne en production) : association et heartbeat, Network Instance, F-TEID alloués par UPG (FTUP), URR pour la taxation, QER, modification et suppression de session, comportement en cas d'erreur PFCP | À faire |
| T2 | Ajout | Scénario veille et paging | UE en veille, arrivée de trafic descendant : mise en tampon, Downlink Data Report, paging, vidage de la file. Valide A2 | À faire |
| T3 | Ajout | Non-régression TCP | Tests proxy et PFCP d'UPF sur la pile TCP de VPP 26.10. Valide la suppression de 0026 et la réécriture de 0030 | À faire |
| T4 | Ajout | Routes blackhole via `linux-cp` | Route blackhole posée par FRR (pool UE et pool public) : vérifier que le trafic vers une adresse non attribuée est jeté, et que les /32 posés par UPF (`upf_session_dpo.c`) restent prioritaires. Avec et sans 0027 | À faire |
| T5 | Ajout | Relais roaming S1-U → S8-U | Visiteur en home-routed : UPG ne fait que le SGW-U, vers un PGW externe | À faire |
| T6 | Ajout | Mesure de débit (TRex) | Mesure en paquets par seconde et en Gbit/s, avec notre profil de trafic : version 1 (réencapsulation) puis version 2 (A3) | À faire |

## 5. Documentation

| # | Type | Élément | Détail | Statut |
|---|---|---|---|---|
| R1 | Modification | `README.md` | Les QER y sont notés « not yet working » alors qu'ils sont appliqués (gate et MBR dans `rules/upf_forward_node.c`) : corriger. Ajouter le rôle SGW-U après A1, et retirer BAR des manques après A2 | À faire |
| R2 | Ajout | `docs/rebase-vpp-26.10/` | Audit des 39 patches, script `audit.sh`, `presence.py` | Fait (`dddf654`, `8b2e8ff`) |
| R3 | Ajout | `docs/PLAN-MODIFICATIONS.md` | Ce document | Fait |

## 6. Dépendances hors dépôt

| Où | Ce qui doit être vrai | Lié à |
|---|---|---|
| Open5GS (modifié, remplace erGW) | Le plan de contrôle d'UPG est notre Open5GS modifié, pas erGW. Le Network Instance envoyé dans les PDR et FAR doit correspondre aux noms `upf nwi` (le nom de l'APN, par exemple `internet` et `ims`). Laisser UPG allouer les F-TEID : `upf specification release 16` annonce FTUP | T1 |
| Open5GS | SGW-C et PGW-C **restent séparés**. Leurs règles de choix doivent envoyer le SGW-U et le PGW-U d'une même session sur la **même** instance UPG, sinon le S5-U repasse par le réseau | A1, A3, T1 |
| Open5GS | Le SGW-C doit gérer le Downlink Data Report et le paging via le MME (S11 Downlink Data Notification) | A2, T2 |
| Réseau | Le VLAN S5-U (1008) reste utile : bascule sur une autre instance, ou SGW-U et PGW-U séparés | A1 |
| FRR + `linux-cp` | Les routes blackhole des pools sont synchronisées dans VPP | T4, 0027 |
| GitHub | Fork de `fpp-vpp` à créer | D1 |

## 7. Ordre de réalisation

1. D1 à D5 : forks, `vpp.spec`, registres.
2. Section 2 : supprimer les 20 patches, garder les 9, réécrire les 9 (d'abord 0030, 0009, 0034).
3. Compiler le plugin UPF sur 26.10 et corriger les API cassées. Noter chaque correction dans une section « 3.3 Adaptations d'API » à créer ici.
4. Repasser `make test` et `make e2e`, puis T3, M1 et A4.
5. T1, puis A1 si T1 échoue. T5.
6. A2, puis T2.
7. T4, puis décision sur 0027.
8. A3, puis T6. R1 au fil de l'eau.
