# Audit des patches VPP pour un rebase sur VPP 26.10

## Conclusion

Sur les 39 patches que `fpp-vpp` applique à VPP 24.02, **17 peuvent être abandonnés** : 13 sont déjà dans VPP 26.10, et 4 sont obsolètes ou corrigés autrement. Il en reste **22 à porter** : 11 s'appliquent tels quels sur 26.10, et 11 doivent être réécrits parce que le code autour a changé.

| Catégorie | Nombre | Action |
|---|---|---|
| A. Déjà intégré dans VPP 26.10 | 13 | Supprimer |
| B. Obsolète ou corrigé autrement | 4 | Supprimer, en vérifiant par les tests |
| C. S'applique tel quel sur 26.10 | 11 | Garder |
| D. Absent en amont, ne s'applique plus | 11 | Réécrire |

Trois de ces patches annulent des correctifs de VPP. L'historique de `fpp-vpp` n'explique pas pourquoi : les trois ont été ajoutés sans message dans des commits de montée de version. La section « Les trois reverts » donne ce qu'on a pu établir pour chacun.

## Périmètre

| | Version | Commit |
|---|---|---|
| Base actuelle | `fpp-vpp` du 2026-04-28 (sync interne v3.0.4), VPP `stable/2402` (v24.02) | VPP `80e95038`, `fpp-vpp` `e58565b6` |
| Cible | VPP `stable/2610`, `v26.10-24-g18220f24` (2026-11-03) | `18220f24` |

## Méthode

Pour chaque patch de `fpp-vpp/vpp-patches` :

1. **`git apply --check`** sur la cible. Si le patch s'applique, le correctif n'est pas en amont.
2. **`git apply --check -R`**. Si l'inverse s'applique, le changement est déjà présent à l'identique.
3. **Recherche du sujet du patch** dans l'historique amont, depuis décembre 2023.
4. **Mesure de présence** (`presence.py`) : quelle part des lignes ajoutées existe déjà sur la cible, et quelle part des lignes supprimées y est encore.
5. **Lecture manuelle du code cible** pour tous les cas restés ambigus.

`audit.sh` rejoue les étapes 1 à 4. Voir la section « Rejouer l'audit » en fin de document.

## A. Déjà intégré dans VPP 26.10 : à supprimer (13)

| Patch | Sujet | Preuve dans 26.10 |
|---|---|---|
| 0005 | PAPI: add socket import to provider | `import socket` présent dans `test/vpp_papi_provider.py` |
| 0006 | vnet: install fib_entry_track/fib_walk headers | Les deux en-têtes sont listés dans `src/vnet/CMakeLists.txt` |
| 0014 | vlib: include dma.h into install header files | `dma/dma.h` est listé dans `src/vlib/CMakeLists.txt` |
| 0021 | test: fix import in vpp_ipsec.py | `import socket` présent dans `test/vpp_ipsec.py` |
| 0025 | fix: avoid scan of PCI devices | `05c625f1` (2024-04-19) vlib: avoid pci scan without registrations |
| 0032 | fix load_balance_pool not taking barrier on removal | `d6c8d33f` (2025-07-04) fib: take barrier on LB pool put |
| 0033 | fix: af_xdp: invalid recvmsg argument | `421964a8` (2025-07-04) af_xdp: fix missing recvmsg argument |
| 0035 | vlib: fix typo in ASAN stack size calculation | `7538c864` (2025-07-04), même sujet, l'inverse s'applique |
| 0036 | vlib: fix typo in ASAN fiber switching | `495cc71f` (2025-10-20), même sujet, l'inverse s'applique |
| 0037 | memif: fix invalid pointer after suspend | `e55ba7e8` (2025-10-20), même auteur, diff identique |
| 0038 | http_static: fix memory hss_session using after be freed | `bf0a6f88` (2024-09-23), l'inverse s'applique |
| 0040 | vppinfra: fix mhash oob after unset and add tests | `70328922` (2023-12-14), toutes les lignes présentes |
| 0043 | af_xdp: processing free buffer | `4e93a82b` (2025-07-09), même auteur, même sujet |

## B. Obsolète ou corrigé autrement : à supprimer après vérification (4)

| Patch | Sujet | Constat | Vérification |
|---|---|---|---|
| 0003 | Bump scapy to v2.4.4 | VPP 26.10 est déjà en scapy 2.4.5 | Aucune |
| 0020 | ip: fix crash in ip4_neighbor_advertise | Corrigé autrement en amont : `3ac2ac53` (2024-07-22) « ip: crash in ip4_sas_commonlen ». `ip4_sas_commonlen()` renvoie 0 si une adresse est nulle, donc la première adresse de l'interface est choisie, comme avec le patch | Le patch s'applique encore, mais il est redondant |
| 0011 | GRE KEY support for tunnel matching | Implémenté autrement en amont : `74cf9657` (2025-02-27) « gre: Add support for GRE keys in the GRE plugin », API différente | Le plugin UPF n'utilise pas GRE. Adapter seulement les outils externes qui appelaient l'API de Travelping |
| 0026 | fix: delete session properly if rst came for ready session | Le chemin RST en `SYN_RCVD` a été refactoré par `625d7391` (2025-05-03, « tcp: reuse and refactor use of del function ») et notifie maintenant la couche session (`tcp_connection_cleanup_and_notify`) | Faire passer les tests proxy et PFCP d'UPG. Le plugin utilise la pile session/TCP de VPP (`upf_proxy.c`, `upf_pfcp_server.c`) |

## C. S'applique tel quel sur 26.10 : à garder (11)

Pour chacun de ces correctifs, on a aussi cherché dans l'historique amont du fichier concerné si le même problème avait été corrigé autrement. Rien trouvé, sauf pour 0020 (passé en B).

| Patch | Sujet | Remarque |
|---|---|---|
| 0001 | CI and build infrastructure adjustments | Spécifique Travelping (build) |
| 0002 | Increase reassembly limit | Réglage : réassemblage IPv4 de 3 à 8 fragments. **Remplaçable** par l'API `ip_reassembly_set` (champ `max_reassembly_length`) appelée au démarrage. Il n'y a toujours pas de commande CLI |
| 0004 | Add downstream marker | Spécifique Travelping |
| 0010 | nat: fix handling checksum offload in nat44-ed | Correctif absent en amont : candidat à proposer à FD.io |
| 0013 | dpdk: fix buffer overrun | Correctif absent en amont : candidat à proposer |
| 0015 | vnet: fix returning tag in interface details | Correctif absent en amont : candidat à proposer |
| 0017 | Rename VPP node error counters | Nécessaire avec 0034 (renommage des nœuds) |
| 0019 | ipfix-export: set IPFIX_EXPORTERS_MAX to 64 | **Utilisé par UPG** : le plugin exporte en IPFIX |
| 0023 | vppinfra: collect heap stats in constant time | Évite des pertes de paquets sur les workers pendant la collecte des stats |
| 0027 | Revert "fib: fix fib_path_create() with drop targets" | **À re-justifier** : annule un correctif amont, raison non documentée |
| 0039 | skip unnecessary slow assert in debug | Builds debug seulement |

## D. Absent en amont, ne s'applique plus : à réécrire (11)

| Patch | Sujet | Ce qui a changé dans 26.10 | Priorité |
|---|---|---|---|
| 0030 | [CENNSO-2440] fix: force tcp app notification | Pile TCP refactorée (`625d7391`). Les drapeaux `TCP_CONN_APP_DONT_NOTIF` et `TCP_CONN_FORCE_NOTIFY` sont absents | **Haute** : proxy UPG |
| 0009 | stats: handle interface renames properly | `stats.c` a changé et `stats.h` n'existe pas. `vlib_stats_rename_symlink` existe toujours | Haute : stats après renommage |
| 0034 | fix: don't rename nodes of tunnel interfaces | `has_common_nodes` absent. `vxlan_gpe.c` a été déplacé dans `src/plugins/vxlan-gpe/` | Haute |
| 0031 | [CENNSO-2663] fix: increase sync timeout | `BARRIER_SYNC_TIMEOUT` vaut toujours 1.0 hors debug. Seul le contexte a bougé | Facile |
| 0041 | cli: add VPP_CLI_SOCKET env variable | `vppctl.c` a changé, la fonction n'existe pas en amont | Facile |
| 0018 | lcp: use clib_netns_open() for the default netns | `lcp.c` ouvre toujours `/var/run/netns/%s` à la main | Moyenne (`linux-cp`) |
| 0029 | fix: align buffers to page boundary | Le code amont saute toujours les buffers à cheval sur deux pages | Moyenne (hugepages 4k) |
| 0042 | af_xdp: support skb mode | L'API af_xdp est passée en 1.2.0 (multi-buffer, mac-reuse), toujours sans mode SKB | Selon le déploiement (XDP generic) |
| 0028 | Revert "vlib: add error checks to thread pinning" | Les vérifications amont sont toujours là | **À re-justifier** (cpusets k8s) |
| 0012 | Revert "devices: add tx trace for af-packet" | La trace tx af_packet existe toujours, et ce revert n'est pas documenté | **À réévaluer** : peut-être inutile |
| 0008 | Use heapsize 2G for UPG-VPP tests | Le cadre de test (`asfframework.py`) a changé | Tests UPG |

## Les trois reverts

L'historique de `fpp-vpp` ne donne aucune raison : 0012 est apparu lors du passage à VPP 22.10 (2023-01), 0027 et 0028 lors du passage à 24.02 (`d8457e7`, 2024-06-27, message « upgrade to vpp 24.02 »). Voici ce qu'on a pu établir.

### 0028 : Revert « vlib: add error checks to thread pinning »

- **Ce qu'il annule** : `832342e3` (Cisco, 2023-12-20). Si `pthread_setaffinity_np` échoue, VPP refuse de démarrer.
- **Raison probable (déduite, non documentée)** : les tests e2e d'UPG choisissent leurs cœurs dans la liste de **tous** les CPU de la machine, triés par charge (`upf-plugin/test/e2e/upg_test.go`), puis écrivent `main-core` et `corelist-workers` dans le `startup.conf`. Dans un conteneur limité par un cpuset, le cœur choisi peut être hors du cpuset : l'épinglage échoue et VPP 24.02 ne démarre plus. Le revert permet à VPP de démarrer sans épinglage.
- **Ce qui a changé en amont** : l'épinglage automatique lit maintenant l'affinité réelle du processus (`71c32a89`, 2024-03-25 ; `0b0468cb`, 2024-05-22), et le mot-clé `relative` traduit la config CPU dans l'affinité de lancement (`9b201515`, 2024-06-07).
- **Recommandation** : ne pas porter le revert. Corriger plutôt les tests pour choisir les cœurs dans l'affinité du processus (`sched_getaffinity`), ou utiliser `cpu { relative … }`. En production k8s (CPU réservés), un échec d'épinglage doit rester bloquant.

### 0027 : Revert « fib: fix fib_path_create() with drop targets »

- **Ce qu'il annule** : `4b086327` (Netgate, 2023-11-24). Un chemin marqué `DROP` devient de type `SPECIAL`, donc un vrai chemin de rejet.
- **Raison** : introuvable dans le code ou l'historique publics.
- **Pourquoi c'est important pour nous** : `linux-cp` traduit les routes Linux `blackhole` en chemins `FIB_ROUTE_PATH_DROP` (`lcp_router.c`). Notre design BGP s'appuie justement sur des routes blackhole synchronisées dans VPP, pour annoncer les pools UE et le pool public du CGNAT. Ce revert change le traitement de ces routes.
- **Recommandation** : tester avant de choisir. Installer une route blackhole par FRR, puis vérifier dans VPP que le trafic vers une adresse non attribuée est jeté, et que les entrées /32 par UE posées par UPG (`upf_session_dpo.c`, `fib_table_entry_special_dpo_add`) restent prioritaires. Faire le test avec et sans le revert, et garder le comportement amont si les deux passent.

### 0012 : Revert « devices: add tx trace for af-packet »

- **Ce qu'il annule** : `9deb2ec3` (Cisco, 2022-03-22, de type « improvement »), qui ajoute la trace en émission sur les interfaces af_packet.
- **Raison** : non documentée. Le patch a été ajouté en septembre 2022.
- **Impact** : il ne joue que sur `trace add`, donc uniquement en débogage. Le plugin UPF n'utilise pas af_packet dans son code.
- **Recommandation** : l'abandonner, sauf si un test ou un outil interne casse sur le format de trace.

## Points d'attention pour UPG

- **Pile session/TCP.** Le proxy UPF et le serveur PFCP s'appuient sur la couche session de VPP. Les patches 0026 et 0030 touchent ce chemin, et le TCP a été refactoré en amont depuis 24.02. C'est le premier endroit où chercher les régressions.
- **Correctifs à proposer à FD.io.** 0010, 0013 et 0015 ont la forme d'envois Gerrit (Type: fix, Signed-off-by) mais ne sont pas en amont, et aucune autre correction n'a été trouvée dans l'historique. Les y faire accepter réduit la dette du fork.

## Suite proposée

1. Créer la branche `stable/2610` dans `fpp-vpp`, et remplacer `vpp-patches/` par les 11 patches C et les 11 patches D réécrits, en commençant par 0030, 0009 et 0034. Ne pas porter 0012 ni 0028 (voir « Les trois reverts »), et ne trancher 0027 qu'après le test des routes blackhole.
2. Compiler le plugin UPF contre cette base et corriger les API qui ont cassé.
3. Faire passer `make test` et `make e2e`, puis les scénarios EPC avec Open5GS.

## Rejouer l'audit

```bash
git clone --depth 1 https://github.com/travelping/fpp-vpp.git
git clone --shallow-since=2023-12-01 --single-branch --branch stable/2610 https://github.com/FDio/vpp.git
docs/rebase-vpp-26.10/audit.sh fpp-vpp/vpp-patches vpp
```
