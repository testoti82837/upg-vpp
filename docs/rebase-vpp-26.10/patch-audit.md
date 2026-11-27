# Audit des patches VPP pour un rebase sur VPP 26.10

## Conclusion

Sur les 39 patches que `fpp-vpp` applique à VPP 24.02, **16 peuvent être abandonnés** : 13 sont déjà dans VPP 26.10, et 3 sont obsolètes ou couverts autrement. Il en reste **23 à porter** : 12 s'appliquent tels quels sur 26.10, et 11 doivent être réécrits parce que le code autour a changé.

| Catégorie | Nombre | Action |
|---|---|---|
| A. Déjà intégré dans VPP 26.10 | 13 | Supprimer |
| B. Obsolète ou couvert autrement | 3 | Supprimer, en vérifiant par les tests |
| C. S'applique tel quel sur 26.10 | 12 | Garder |
| D. Absent en amont, ne s'applique plus | 11 | Réécrire |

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

## B. Obsolète ou couvert autrement : à supprimer après vérification (3)

| Patch | Sujet | Constat | Vérification |
|---|---|---|---|
| 0003 | Bump scapy to v2.4.4 | VPP 26.10 est déjà en scapy 2.4.5 | Aucune |
| 0011 | GRE KEY support for tunnel matching | Implémenté autrement en amont : `74cf9657` (2025-02-27) « gre: Add support for GRE keys in the GRE plugin », API différente | Le plugin UPF n'utilise pas GRE. Adapter seulement les outils externes qui appelaient l'API de Travelping |
| 0026 | fix: delete session properly if rst came for ready session | Le chemin RST en `SYN_RCVD` a été refactoré par `625d7391` (2025-05-03, « tcp: reuse and refactor use of del function ») et notifie maintenant la couche session (`tcp_connection_cleanup_and_notify`) | Faire passer les tests proxy et PFCP d'UPG. Le plugin utilise la pile session/TCP de VPP (`upf_proxy.c`, `upf_pfcp_server.c`) |

## C. S'applique tel quel sur 26.10 : à garder (12)

| Patch | Sujet | Remarque |
|---|---|---|
| 0001 | CI and build infrastructure adjustments | Spécifique Travelping (build) |
| 0002 | Increase reassembly limit | Réglage : réassemblage IPv4 de 3 à 8 fragments |
| 0004 | Add downstream marker | Spécifique Travelping |
| 0010 | nat: fix handling checksum offload in nat44-ed | Correctif absent en amont : candidat à proposer à FD.io |
| 0013 | dpdk: fix buffer overrun | Correctif absent en amont : candidat à proposer |
| 0015 | vnet: fix returning tag in interface details | Correctif absent en amont : candidat à proposer |
| 0017 | Rename VPP node error counters | Nécessaire avec 0034 (renommage des nœuds) |
| 0019 | ipfix-export: set IPFIX_EXPORTERS_MAX to 64 | **Utilisé par UPG** : le plugin exporte en IPFIX |
| 0020 | ip: fix crash in ip4_neighbor_advertise | Correctif de crash absent en amont : candidat à proposer |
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

## Points d'attention pour UPG

- **Pile session/TCP.** Le proxy UPF et le serveur PFCP s'appuient sur la couche session de VPP. Les patches 0026 et 0030 touchent ce chemin, et le TCP a été refactoré en amont depuis 24.02. C'est le premier endroit où chercher les régressions.
- **Reverts.** Trois patches annulent des correctifs amont (0012, 0027, 0028). Avant de les porter, il faut retrouver pourquoi Travelping les a annulés. Sinon, il vaut mieux garder le comportement amont.
- **Correctifs à proposer à FD.io.** 0010, 0013, 0015 et 0020 ont la forme d'envois Gerrit (Type: fix, Signed-off-by) mais ne sont pas en amont. Les y faire accepter réduit la dette du fork.

## Suite proposée

1. Créer la branche `stable/2610` dans `fpp-vpp`, et remplacer `vpp-patches/` par les 12 patches C et les 11 patches D réécrits, en commençant par 0030, 0009 et 0034.
2. Compiler le plugin UPF contre cette base et corriger les API qui ont cassé.
3. Faire passer `make test` et `make e2e`, puis les scénarios EPC avec Open5GS.

## Rejouer l'audit

```bash
git clone --depth 1 https://github.com/travelping/fpp-vpp.git
git clone --shallow-since=2023-12-01 --single-branch --branch stable/2610 https://github.com/FDio/vpp.git
docs/rebase-vpp-26.10/audit.sh fpp-vpp/vpp-patches vpp
```
