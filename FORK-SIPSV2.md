# Fork SIPSv2 d'OpenSIPS Control Panel

Branche `pp2` : la branche `9.3.6` de l'amont, OpenSIPS/opensips-cp, au commit `ac8086e5` du 4 novembre 2026, plus les seuls correctifs dont SIPSv2 a besoin et que cette branche n'a pas. Préparée le 30 novembre 2026 pour la préproduction PP2 (étape E06).

## Pourquoi la branche 9.3.6 et pas `master`

`master` porte la version 9.4.0, écrite pour OpenSIPS 4.0. Depuis le commit `92cbee10` du 5 août 2026, « Update MI commands to new 4.0 format », le panneau appelle la MI avec les noms de la 4.0 : `dialog:list`, `statistics:get`, `drouting:gw_status`, `drouting:reload`, `permissions:address_reload`, etc. OpenSIPS 3.6 répond `-32601 Method not found` à ces noms (éprouvé avec 3.6.10) : plus de liste des appels, plus de statistiques, plus d'état des passerelles, et les boutons « Apply changes » ne rechargent plus rien.

La branche `9.3.6` est la ligne 3.x, entretenue par l'amont : noms MI de la 3.x (`dlg_list`, `get_statistics`, `dr_reload`, `address_reload`), et la plupart des correctifs de septembre (schéma PostgreSQL chargé proprement, clés alignées, injections SQL de `drouting`, session neuve à la connexion). Elle n'a pas les trois correctifs de sécurité du 5 novembre, ni la refonte du SQL par pilote de `master`.

## Commits de la branche

| Commit | Objet | Origine |
| :--- | :--- | :--- |
| `fix(session)` | droits de l'outil vérifiés dans chaque page, pas seulement `index.php` | amont `47b35c6a`, reporté |
| `fix(csrf)` | POST sans jeton refusé, actions par GET acceptées du seul site | amont `7978c6f0`, reporté |
| `fix(csrf)` | actions en POST à jeton au lieu de liens GET | amont `90c2ecd7`, reporté, conflits résolus en gardant les noms MI de la 3.x |
| `fix(session)` | un compte qui a tous les outils n'est plus super administrateur s'il n'a pas aussi toutes les permissions | SIPSv2, défaut de `47b35c6a`, à proposer à l'amont |
| `fix(drouting,domains)` | lecture seule appliquée par les pages de traitement, plus seulement par les gabarits | SIPSv2, à proposer à l'amont |
| `fix(mi)` | délais de la MI en HTTP, `mi_connect_timeout` et `mi_timeout` dans `config/globals.php`, 3 et 5 s | passe H du labo |
| `feat(user_management)` | réglage facultatif `passwd_realm` : le realm des empreintes HA1, quand OpenSIPS défie avec un realm fixe différent du `domain` du compte | PP2, E05 et E06, PO17 |
| `fix(db)` | la table `config` retirée de `db_schema.pgsql` : elle appartient au schéma d'OpenSIPS, qui fait autorité | passe A du labo |
| `fix(mi)` | outil MI Commands : aucune commande pour un compte en lecture seule, aucune boîte hors de celles configurées | SIPSv2, à proposer à l'amont |
| `feat(log)` | le compte du panneau nommé dans le journal d'accès d'Apache, note `ocp_user`, format `%{ocp_user}n` | SIPSv2 |

## Éprouvé au banc, le 30 novembre

Banc : PostgreSQL 16 en TLS, PHP 8.3 sous Apache 2.4 (`mod_php`), OpenSIPS 3.6.10 avec le script du TRUNK (E05), la base du banc E05.

- Schéma : 9 tables `ocp_*`, sans `config`.
- MI : `dr_gw_status`, `dlg_list`, `get_statistics`, rechargements, en 3.6.10.
- Comptes : un compte en lecture seule ne change rien, ni par les boutons ni par un POST fabriqué avec un jeton valide (`drouting`, `dialplan`, `addresses`, `user_management`, outil MI). Un compte qui a tous les outils en lecture seule n'atteint plus `List Admins`. Un compte en lecture et écriture change ce qui lui est donné, et rien d'autre.
- Journal d'accès : le compte connecté, et le compte essayé à la connexion.

## Défauts connus, à corriger dans la session du fork

PostgreSQL : SQL propre à MySQL encore présent dans la branche `9.3.6` (guillemets inversés, `REPLACE INTO`, `INSERT ... () VALUES ()`). Vu au banc : le tableau de bord tombe en erreur fatale à l'ouverture (`load_panels()`). Fichiers à reprendre : `web/common/cfg_comm.php`, `web/common/tools/tviewer/lib/data_loader.php`, `web/common/charting/*.php`, `web/tools/admin/boxes_config/*.php`, `web/tools/system/smonitor/statistics.php`, `web/tools/system/dashboard/`. Modèle : commits `117cb153` et `8d9d099b` de `master`, ou passes B à D du labo, en gardant les branches MySQL.

PHP 8 : l'outil MI Commands tombe en erreur fatale tant que l'historique est vide (`sizeof()` sur `null`, `template/mi.main.php`). Les pages écrivent de nombreux avertissements `Undefined array key`, sans effet.

Outils dont la table n'existe pas sur le TRUNK, à désactiver dans `config/modules.inc.php` au déploiement : `callcenter`, `clusterer`, `config`, `dispatcher`, `domains`, `loadbalancer`, `rtpengine`, `siptrace`, `smpp`, `sockets_mgm`, `tcp_mgm`, `tls_mgm`. `user_management` attend la table `domain` (E06, partie D).

## Non corrigé, connu

- Mots de passe du panneau en `md5(compte:mot de passe)`, sans sel. Aucune règle de longueur.
- Renommer un compte sans retaper son mot de passe le rend inutilisable : l'empreinte reste calculée sur l'ancien nom.
- Double authentification : la page d'inscription fait afficher le QR code par `api.qrserver.com`, à qui le navigateur envoie le secret TOTP. À ne pas activer en l'état.
- Session expirée : le panneau renvoie vers `/cp/index.php`, chemin de l'amont. Une redirection d'Apache suffit.

## À faire

- Comparer les passes F2, G et H du labo à cette branche, et ne reporter ici que ce qu'elle ne corrige pas.
- Proposer à l'amont les correctifs marqués « à proposer », sur `9.3.6` et sur `master`.
