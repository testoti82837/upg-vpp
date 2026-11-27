# Plan des modifications : `vpp-pgwu` pour l'EPC LOL

Ce document recense **toutes** les suppressions, modifications et ajouts prévus dans le fork, et ce dont ils dépendent hors du dépôt. Il doit être mis à jour à chaque changement : passer le statut à « Fait », avec le commit.

## Objectif

1. **`vpp-pgwu` remplace uniquement le PGW-U d'Open5GS** (`open5gs-upfd` en mode EPC). Le SGW-U reste `open5gs-sgwud`, le SGW-C et le PGW-C restent ceux d'Open5GS.
2. Compiler UPG directement sur **VPP 26.10 officiel**, sans la version retouchée de Travelping (`fpp-vpp`). On ne modifie VPP que si un test ou la production montre que c'est nécessaire.
3. Remplacer erGW par notre Open5GS modifié comme plan de contrôle d'UPG.

## Bilan

| Domaine | Supprimé | Modifié | Ajouté | À surveiller |
|---|---|---|---|---|
| Dépôts et build | 1 | 3 | 1 | 0 |
| Patches VPP (39 chez Travelping) | 31 non repris | 0 | 0 appliqué au départ | 8 |
| Plugin UPF | 0 | 0 | 1 | 0 |
| Tests | 0 | 2 | 4 | 0 |
| Documentation | 0 | 1 | 2 | 0 |

Statuts : **À faire**, **En cours**, **Fait**, **À valider** (dépend d'un test).

## 1. Dépôts et build

Le plugin trouve VPP à la compilation par `find_package(VPP)` (`upf-plugin/cmake/FindVPP.cmake`). Il peut donc se compiler contre les paquets officiels de VPP, sans `fpp-vpp`.

| # | Type | Élément | Détail | Statut |
|---|---|---|---|---|
| D1 | Suppression | Sous-module `vpp-base` | Retirer l'entrée de `.gitmodules` et le dossier `vpp-base`, qui pointent vers `travelping/fpp-vpp` | À faire |
| D2 | Modification | Build : `Makefile`, `build/buildenv.sh`, `upf-plugin/Makefile` | Compiler contre VPP 26.10 officiel : paquets FD.io (`vpp`, `vpp-dev`, `vpp-plugin-core`, `vpp-plugin-dpdk`), ou VPP compilé depuis le tag `v26.10` | À faire |
| D3 | Modification | `Makefile` (`BASE_REPO`, `BUILDER_REPO`, `UPG_REPO`) | Pointent vers `quay.io/travelping/...` : passer sur notre registre d'images, sous le nom `vpp-pgwu` | À faire (registre à choisir) |
| D4 | Modification | `build/ci-build.sh`, `build/get-images-names.sh`, `build/ensure-upg-image-to-retag.sh` | Mêmes registres en dur que D3, et références à l'image `fpp-vpp` | À faire |
| D5 | Ajout | Image du conteneur `vpp-pgwu` | VPP 26.10 officiel, plugin UPF, FRR et le plugin `linux-cp` de VPP (pour que FRR voie les interfaces). Plus les dépendances du plugin repérées dans `upf-plugin/CMakeLists.txt` : Hyperscan et libnl | À faire |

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

Aucune suppression de code n'est prévue. UPG fait déjà le PGW-U : c'est son usage en production.

### 3.1 Ajouts

| # | Ajout | Détail | Fichiers concernés | Statut |
|---|---|---|---|---|
| A4 | **Réglage du réassemblage IPv4** | Option de configuration UPF qui appelle `ip4_full_reass_set()` au démarrage, avec `max_reassembly_length` 8 par défaut. Remplace le patch 0002 | `upf.c`, `upf_cli.c` | À faire |

### 3.2 Adaptations d'API

Elles seront à compléter pendant la première compilation contre VPP 26.10 (étape 2 de la section 7) : une ligne par API de VPP qui a changé depuis 24.02, avec le fichier corrigé.

### 3.3 Écarté

| Sujet | Raison |
|---|---|
| Rôle SGW-U dans UPG, mise en tampon (BAR) et enchaînement interne SGW-U → PGW-U (anciens A1, A2, A3) | Le SGW-U reste `open5gs-sgwud`, qui gère déjà la mise en tampon et le relais roaming. Limite connue : tout le trafic abonnés passe aussi par lui, donc le débit total dépend de `open5gs-sgwud` autant que de `vpp-pgwu` |
| Framed routes | L'IE est décodé mais pas appliqué. À ajouter seulement si le besoin apparaît |
| Haute disponibilité par conteneur de secours | Sujet H10 de la conception, à documenter à part |

## 4. Tests

| # | Type | Élément | Détail | Statut |
|---|---|---|---|---|
| M1 | Modification | `upf-plugin/test/e2e/upg_test.go` | Choisir les cœurs dans l'affinité du processus (`sched_getaffinity`), pas parmi tous les CPU de la machine. Remplace le patch 0028 | À faire |
| M2 | Modification | Configuration VPP des tests UPF | Régler `heapsize 2G` dans la config de démarrage des tests UPF, au lieu de patcher le cadre de test de VPP. Remplace le patch 0008 | À faire |
| T1 | Ajout | Intégration dans le cœur Open5GS | PGW-C Open5GS ↔ `vpp-pgwu` en Sxb, et `open5gs-sgwud` ↔ `vpp-pgwu` en S5-U. Attachement, trafic montant et descendant, détachement, APN `internet` et `ims`. Vérifier en même temps l'interop PFCP, puisque Open5GS remplace erGW (le seul plan de contrôle avec lequel UPG tourne en production) : association et heartbeat, Network Instance, F-TEID alloués par UPG (FTUP), URR pour la taxation, QER, modification et suppression de session, comportement en cas d'erreur PFCP. Inclure un abonné en roaming sortant (S8-U) | À faire |
| T3 | Ajout | Non-régression TCP | Tests proxy et PFCP d'UPF sur la pile TCP de VPP 26.10. Décide de 0026 et 0030 | À faire |
| T4 | Ajout | Routes blackhole via `linux-cp` | Route blackhole posée par FRR pour les pools UE : vérifier que le trafic vers une adresse non attribuée est jeté, et que les /32 posés par UPF (`upf_session_dpo.c`) restent prioritaires. Décide de 0027 | À faire |
| T6 | Ajout | Charge et débit (TRex) | Mesure en paquets par seconde et en Gbit/s, avec notre profil de trafic. Surveiller aussi les pertes pendant la collecte des stats et les blocages entre threads (décide de 0023, 0031 et 0013). Mesurer séparément `open5gs-sgwud`, qui est sur le même chemin | À faire |

## 5. Documentation

| # | Type | Élément | Détail | Statut |
|---|---|---|---|---|
| R1 | Modification | `README.md` | Les QER y sont notés « not yet working » alors qu'ils sont appliqués (gate et MBR dans `rules/upf_forward_node.c`) : corriger. Indiquer la compilation sur VPP officiel (D2) et le nom `vpp-pgwu` | À faire |
| R2 | Ajout | `docs/rebase-vpp-26.10/` | Audit des 39 patches de Travelping, script `audit.sh`, `presence.py` | Fait (`dddf654`, `8b2e8ff`) |
| R3 | Ajout | `docs/PLAN-MODIFICATIONS.md` | Ce document | Fait |

## 6. Dépendances hors dépôt

| Où | Ce qui doit être vrai | Lié à |
|---|---|---|
| Open5GS (modifié, remplace erGW) | Le PGW-C (`open5gs-smfd`) déclare l'adresse Sxb de `vpp-pgwu` comme PGW-U. Le Network Instance envoyé dans les PDR et FAR doit correspondre aux noms `upf nwi` (le nom de l'APN, par exemple `internet` et `ims`). Laisser UPG allouer les F-TEID : `upf specification release 16` annonce FTUP | T1 |
| Open5GS | `open5gs-sgwud` reste le SGW-U. Il joint `vpp-pgwu` en S5-U grâce à l'adresse reçue lors de la création de session | T1 |
| Réseau | VLAN S5-U (1008) entre `open5gs-sgwud` et `vpp-pgwu`. VLAN SGi vers le CGNAT, et SGi IMS vers le P-CSCF | T1 |
| FRR + `linux-cp` | Les routes blackhole des pools sont synchronisées dans VPP, et FRR les annonce en BGP | T4 |
| FD.io | Paquets officiels VPP 26.10 disponibles pour notre distribution, sinon compilation depuis le tag `v26.10` | D2, D5 |

## 7. Ordre de réalisation

1. D1 à D5 : retirer `fpp-vpp`, compiler sur VPP 26.10 officiel, construire l'image `vpp-pgwu`.
2. Corriger les API de VPP qui ont changé depuis 24.02, et les noter en 3.2.
3. Repasser `make test` et `make e2e` avec M1 et M2, puis T3 et A4. Réintroduire un patch de la section 2.2 seulement si son symptôme apparaît.
4. T1 : intégration dans le cœur Open5GS.
5. T4, puis T6. R1 au fil de l'eau.
