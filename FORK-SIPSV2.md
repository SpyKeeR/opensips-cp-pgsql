# Fork SIPSv2 d'OpenSIPS Control Panel

Branche `pp2` : la branche `9.3.6` de l'amont, OpenSIPS/opensips-cp, au commit `ac8086e5` du 4 novembre 2026, plus les seuls correctifs dont SIPSv2 a besoin et que cette branche n'a pas. Préparée le 30 novembre 2026 pour la préproduction PP2 (étape E06). Depuis le même soir, elle ne vise plus que PostgreSQL.

## Pourquoi la branche 9.3.6 et pas `master`

`master` porte la version 9.4.0, écrite pour OpenSIPS 4.0. Depuis le commit `92cbee10` du 5 août 2026, « Update MI commands to new 4.0 format », le panneau appelle la MI avec les noms de la 4.0 : `dialog:list`, `statistics:get`, `drouting:gw_status`, `drouting:reload`, `permissions:address_reload`, etc. OpenSIPS 3.6 répond `-32601 Method not found` à ces noms (éprouvé avec 3.6.10) : plus de liste des appels, plus de statistiques, plus d'état des passerelles, et les boutons « Apply changes » ne rechargent plus rien.

La branche `9.3.6` est la ligne 3.x, entretenue par l'amont : noms MI de la 3.x (`dlg_list`, `get_statistics`, `dr_reload`, `address_reload`), et la plupart des correctifs de septembre (schéma PostgreSQL chargé proprement, clés alignées, injections SQL de `drouting`, session neuve à la connexion). Elle n'a pas les trois correctifs de sécurité du 5 novembre, ni la refonte du SQL par pilote de `master`.

## PostgreSQL seul

Décidé le 30 novembre 2026 : le panneau de SIPSv2 ne tourne que sur PostgreSQL, et son SQL est écrit pour PostgreSQL plutôt que pour rester compatible avec MySQL. Un commit à part retire ce qui restait de MySQL ; il peut être écarté seul.

- `config/db.inc.php` prend `pgsql` par défaut. `$config->db_driver` reste : il forme le DSN de PDO.
- Les commits SQL de la branche ne sont pas proposables tels quels à l'amont, qui garde MySQL et SQLite. Les autres le restent.
- Un correctif de l'amont sur `9.3.6` qui touche un fichier purgé se reportera à la main.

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
| `fix(pgsql)` | identifiants entre guillemets doubles au lieu des guillemets inversés : le tableau de bord s'ouvre (`load_panels()`), panneaux, boxes, systèmes et statistiques s'enregistrent | passe B du labo (`c77e9e29`) |
| `fix(pgsql)` | `INSERT ... ON CONFLICT ... DO UPDATE SET ... = EXCLUDED....` pour les boxes, les systèmes et tous les réglages d'outil, `passwd_realm` compris | passe C du labo (`d7455bdf`) |
| `fix(pgsql)` | clonage de panneau par `DEFAULT VALUES RETURNING id`, échange de deux panneaux par `CASE ... ELSE "order"` | passe C du labo, et `master` de l'amont (`8d9d099b`) |
| `fix(pgsql)` | statistiques personnalisées : `INSERT` au lieu de `REPLACE INTO`, paramètre `?::text` dans `CONCAT` | `master` de l'amont (`8d9d099b`), écrit pour PostgreSQL |
| `fix(pgsql)` | widget CDR : une requête `count(*) FILTER (WHERE ...)`, au lieu de `curdate()` et d'un `UNION ALL` lu par position | SIPSv2 |
| `fix(pgsql)` | `ORDER BY` retiré du comptage de la liste `dispatcher` | passe G du labo (`2f4317fb`) |
| `fix(pgsql)` | `ILIKE` sur les filtres de recherche (44 sites, 23 fichiers), `::text` sur les colonnes qui ne sont pas du texte | passe D du labo (`a3d31c01`), refaite sur `9.3.6` |
| `fix(mi)` | outil MI Commands : plus d'erreur fatale sur un historique vide ou une boîte qui ne répond pas | passe G du labo, à proposer à l'amont |
| `fix(mi)` | `write2json()` renvoie `NULL` sur tout échec, et valide la réponse | passe G du labo, à proposer à l'amont |
| `fix(dashboard)` | `widget::STATUS_WARN` dans les widgets Dispatching et Dynamic Routing | passe G du labo, à proposer à l'amont |
| `fix(rtpproxy)` | boucle de la page RTPProxy bornée par le compte gardé | passe G du labo, à proposer à l'amont |
| `fix(login)` | `in_array` au lieu de `array_key_exists` : un compte dont les outils sont listés, tableau de bord compris, arrive sur le tableau de bord | SIPSv2, à proposer à l'amont |
| `docs(install)` | `psql -v ON_ERROR_STOP=1` pour charger le schéma | passe E du labo, à proposer à l'amont |
| `Drop MySQL support` | branches `regexp` de `drouting`, `db_schema.mysql`, pilote par défaut, `INSTALL`, exemples des `db.inc.php` d'outil | passe E du labo (`35130220`) |
| `fix(cdrviewer)` | widget CDR : une table CDR absente ou illisible ne fait plus tomber le tableau de bord | SIPSv2, à proposer à l'amont |
| `fix(auth)` | `auth_index.php` lit `$config->twoFactorDomain`, et non `$conifg` : le domaine configuré n'était jamais pris en compte | passe F du labo (`bd9723fe`), à proposer à l'amont |
| `fix(drouting)` | contrats des transporteurs : `carriers.test.inc.php` relit le champ `attrs` du formulaire, perdu au retrait d'`extract` (amont `02bdd739`). Sans lui, chaque ajout ou modification d'un transporteur enregistrait des attributs vides, et toute `validation_regexp` refusait chaque transporteur. Le doublon se cherche par `carrierid`, et non plus par la liste des passerelles | PP2, E06 D, à proposer à l'amont : même défaut sur `9.3.6` et sur `master` au 5 novembre |
| `feat(domains)` | le champ du domaine prend le nom court d'un client, `^[a-z0-9-]+$`, et non plus une adresse IP ou un FQDN. Dans SIPSv2, la table `domain` est la liste des clients que propose `user_management`, et le `domain` d'un compte nomme son client : le TRUNK le compare au `client=` du contrat. OpenSIPS ne lit pas cette table, le TRUNK ne charge pas le module `domain` | PP2, E06 D4, propre à SIPSv2 |
| `fix(dialog)` | `Stop Call` de la liste des appels : `display_dialog_table` lit `$page_name` et `$state_values` en global. Sans cela, le lien postait vers `null`, une page introuvable, et la colonne `State` restait vide | PP2, E06 D7. Défaut amont : `90c2ecd7` passe le lien en POST par `csrf_post_link($page_name, …)`, dans une fonction où `$page_name` n'existe pas. Avant lui, le lien GET relatif `?action=delete` tombait juste par hasard. `State` vide aussi sur `9.3.6`. À proposer à l'amont |
| `feat(domains)` | plus de bouton `Reload on Server` : il envoie `domain_reload`, que le TRUNK ne connaît pas, faute du module `domain`, et la commande répondait `-32601` | PP2, E06 D9, propre à SIPSv2 |

## Inventaire des passes du labo

Les passes A à H du labo, faites sur le `master` de l'amont de juillet et sauvegardées dans `origin/labo-passes-f-h` (`1b9e7eb9`), comparées à cette branche le 30 novembre. Les lettres sont celles des commits ; `POSTGRESQL.md` du labo nomme D le PHP 8.2, E le dialecte et F la purge.

| Correctif | Labo | Dans `pp2` |
| :--- | :--- | :--- |
| A, guillemets et JSON du panneau par défaut du schéma | `49c49374` | amont `f410a7ad` |
| A, `UNIQUE (module, param, box_id)`, colonne `name` des boxes, clés des statistiques | `49c49374` | amont `1d689e50` |
| A, `setval()` après les `INSERT` à identifiant forcé | `49c49374` | amont `f410a7ad` |
| A, table `config` | `49c49374` | `fix(db)` de cette branche |
| A, `SET CLIENT_ENCODING 'latin1'` | `49c49374` | laissé : le script est en ASCII, sans effet |
| A, `name = 'Default box'` | `49c49374` | laissé : le schéma MySQL de l'amont fait de même |
| A, `UNIQUE (name, tool, box_id)` sur `ocp_extra_stats` | `49c49374` | sans objet : `INSERT` simple |
| H, schéma rejouable (`DROP` en tête) | `5ab7c239` | écarté : une seconde passe doit échouer sans rien effacer |
| B, guillemets inversés | `c77e9e29` | reporté, sauf `data_loader.php` |
| C, `ON DUPLICATE KEY UPDATE`, `REPLACE INTO` | `d7455bdf` | reporté |
| C, `data_loader.php` de `tviewer` | `d7455bdf` | sans objet : appelé nulle part (l'amont le note aussi, `bf59d4b4`) |
| C, `INSERT () VALUES ()` et `max(id)` du clonage | `d7455bdf` | reporté, en `RETURNING id` |
| C, `$panel_name` du clonage | `d7455bdf` | amont `778c4a38` |
| C, widget CDR | `d7455bdf` | refait, en `FILTER` |
| C, `DATE_SUB` de l'export CDR par cron | `d7455bdf` | reste |
| C, `like "%…%"` de l'export CDR | `d7455bdf` | reste, avec `$export` |
| C, `OFFSET` après le `;`, clauses d'`alias_management`, `LIKE %` de rtpengine et rtpproxy | `d7455bdf` | reste : défauts aussi sous MySQL |
| D, `REGEXP` de `drouting`, mauvaise table, apostrophes dans les valeurs liées | `a3d31c01` | amont `9ec0c9ae`, `84898a69`, `58f25b09`, `cca51726` ; branches MySQL retirées par la purge |
| D, `REGEXP` de `siptrace` | `a3d31c01` | reste (outil désactivé chez SIPSv2) |
| D, `LIKE` vers `ILIKE` | `a3d31c01` | reporté, avec `::text` (`port ilike ?` échouait aussi au labo) |
| E, purge de MySQL | `35130220` | reportée |
| F, `$search_attributes` de `rules.main.php` | `789139ef` | amont `cca51726` |
| F, `$details_link`, système inconnu, `print $result` | `789139ef` | laissés : avertissements |
| F, `$conifg` de `auth_index.php` | `bd9723fe` | reporté, `fix(auth)` |
| F, `auth_login.php` (redirection, `execute($name)`) | `bd9723fe` | laissé : double authentification non utilisée |
| F, `$value` au lieu de `$values`, CSS | `bd9723fe` | laissés : sans effet visible |
| G, `$options[0][value]` | `2f4317fb` | amont `964e5cf2`, `ac8086e5` |
| G, `STATUS_WARN`, `count(*)` avec `ORDER BY`, `write2json()`, `rtpproxy.main.php` | `2f4317fb` | reportés |
| G, `dispatching_widget`, `registered_users_widget` | `2f4317fb` | amont `316ca20f` |
| G, `pkg_widget`, `shmem_widget` | `2f4317fb` | laissés : avertissements |
| G, privilèges du tableau de bord après la connexion | `922d41d6` | `fix(session)` de cette branche (amont `47b35c6a`) |
| G, `require_once` de `get_box_id()` | `922d41d6` | amont `7ac0c10e` |
| G, `sizeof()` et `count()` de l'outil MI | `8dd1335a` | reporté |
| G, `$export` de `cdrviewer` | `8dd1335a` | reste |
| G, autres avertissements | `922d41d6`, `8dd1335a` | laissés, en partie couverts par amont `316ca20f` |
| H, délais de la MI | `5ab7c239` | `fix(mi)` de cette branche |
| H, filtre `routeid` de `drouting/rules` | `5ab7c239` | sans objet : lié par amont `58f25b09`, puis retiré par `cca51726` |
| H, séparateur `/` de `main.php` | `5ab7c239` | reste : changement de comportement |
| H, garde `session_status()` | `5ab7c239` | amont `316ca20f` |
| hors passes, `array_key_exists("dashboard", explode(...))` | — | reporté, `fix(login)` |
| hors passes, `CASE` sans `ELSE`, `CONCAT(..., ?)` | — | reportés, vus par `master` de l'amont |

## Éprouvé au banc, le 30 novembre

Banc : PostgreSQL 16 en TLS, PHP 8.3 sous Apache 2.4 (`mod_php`), OpenSIPS 3.6.10 avec le script du TRUNK (E05), la base du banc E05.

- Schéma : 9 tables `ocp_*`, sans `config`.
- MI : `dr_gw_status`, `dlg_list`, `get_statistics`, rechargements, en 3.6.10.
- Comptes : un compte en lecture seule ne change rien, ni par les boutons ni par un POST fabriqué avec un jeton valide (`drouting`, `dialplan`, `addresses`, `user_management`, outil MI). Un compte qui a tous les outils en lecture seule n'atteint plus `List Admins`. Un compte en lecture et écriture change ce qui lui est donné, et rien d'autre.
- Journal d'accès : le compte connecté, et le compte essayé à la connexion.

## Éprouvé hors banc, le 30 novembre au soir

PostgreSQL 18.7 (binaires portables d'EnterpriseDB, signés), `standard_conforming_strings = on`, PHP 8.4 avec `pdo_pgsql`, sans Apache ni MI.

- Schéma : la première passe crée les 9 tables, le JSON du panneau par défaut se lit. La seconde passe, avec `ON_ERROR_STOP=1`, s'arrête à la ligne 1 (code 3) sans rien modifier. Sans `ON_ERROR_STOP`, psql rend le code 0 malgré 19 erreurs, vide `ocp_monitored_stats` et `ocp_monitoring_stats` et crée un second compte `admin`.
- SQL : 34 vérifications sur 34, par PDO comme le panneau (préparations natives, paramètres en chaînes). Chaque requête modifiée passe et donne le résultat attendu ; chaque ancienne forme est refusée (`42601`, `42804`, `42P18`, `42803`, `42883`).
- Widget CDR, classe réelle : comptes justes avec `acc` ; avec une table absente, « n/a », statut critique et une ligne dans le journal d'erreurs ; erreur fatale avant le correctif.
- `php -l` : 500 fichiers, sans erreur.
- Non éprouvé : les pages sous Apache, avec la MI et une session.

## Éprouvé au banc, le 1er décembre

Le banc du 30 novembre, avec `fix(drouting)`.

- `drouting`, `addresses`, `domains` et `user_management` : un client entier écrit, rechargé, appelé, modifié et retiré par le panneau, sous un compte en lecture et écriture. Sans `fix(drouting)`, les attributs saisis pour un transporteur se perdaient, à l'ajout comme à la modification.
- `user_management`, mode `HA1` avec `passwd_realm` : `ha1`, `ha1_sha256` et `ha1_sha512t256` écrits, `password` vide, et le compte passe le défi d'OpenSIPS.
- Limite de ce banc : les formulaires y étaient postés sans navigateur, et leurs contrôles en JavaScript n'y étaient pas éprouvés. Le domaine `gamma`, accepté au banc, est refusé par le navigateur sans `feat(domains)` (PP2, E06 D4).

## Éprouvé en PP2, le 1er décembre

Le TRUNK de PP2, sous Apache, avec la MI d'OpenSIPS 3.6.10, au commit `02039fb7`.

- Tableau de bord : la page et ses widgets, sans erreur. Panneaux créés, clonés, déplacés, retirés.
- Recherche des règles de `drouting` : trouvées malgré la casse.
- Outil MI : `version` dans une session neuve, historique vide. Box enregistrée vers un port muet, puis rendue : la page tient, mais aucun message d'échec ne s'affiche, à relire.
- Comptes : un compte qui a tous les outils en lecture seule ne lance aucune commande MI (`User with Read-Only Rights`), n'a aucun bouton d'ajout dans `drouting` et n'atteint pas `List Admins`. Un compte dont les outils sont listés arrive sur le tableau de bord.
- Journal d'accès : le compte connecté, et le compte essayé à la connexion.
- Journal d'erreurs du parcours : des avertissements seulement, aucune `Fatal error`, `PDOException` ni `TypeError`.

Partie D de E06, au commit `669a4350`, sous un compte d'exploitation :

- Un client entier, `gamma`, écrit par le panneau, rechargé, appelé, modifié puis retiré une ligne à la fois. Ses canaux passés de 2 à 1 valent sans redémarrage : le deuxième appel reçoit `486`. Rien de lui ne reste en base.
- `user_management` en mode `HA1` avec `passwd_realm`, enregistré deux fois : une seule ligne dans `ocp_tools_config`, et le compte passe le défi du TRUNK.
- `domains` : un nom court refusé par le navigateur avant `feat(domains)`, accepté après.
- `dialog` : liste, détail et profils conformes. `Stop Call` menait à une page introuvable : `fix(dialog)`, à rejouer.

## Au déploiement

- `config/db_schema.pgsql` n'a pas changé depuis le commit de documentation du bundle : aucune migration. Pour une base neuve seulement : `psql -v ON_ERROR_STOP=1 -h <hôte> -U <compte> -d opensips < config/db_schema.pgsql`.
- Outils dont la table n'existe pas sur le TRUNK, à désactiver dans `config/modules.inc.php` : `callcenter`, `clusterer`, `config`, `dispatcher`, `loadbalancer`, `rtpengine`, `siptrace`, `smpp`, `sockets_mgm`, `tcp_mgm`, `tls_mgm`.
- `user_management` attend quatre tables d'OpenSIPS que le TRUNK n'a pas : `domain`, sa liste des domaines, que tient l'outil `domains`, `location`, jointe à la liste des comptes, `dbaliases` et `grp`, vidées à chaque suppression d'un compte. Sans elles, la suppression aboutit, puis la page tombe en erreur fatale. Elles viennent des scripts PostgreSQL de l'étiquette `3.6.10` d'OpenSIPS, et les modules du TRUNK n'en lisent aucune (E06, D1 et D2).
- Le widget CDR du tableau de bord par défaut lit la table du réglage `cdr_table` de `cdrviewer` (`acc` par défaut) ; sans elle, il affiche « n/a ».
- Les actions « Delete Matching » ignorent la casse, comme sous MySQL (`drouting`, `address`, `group_management`, rtpengine, rtpproxy).

## Défauts connus, non corrigés

- Export CDR par cron (`cron_job/cdr_export.php`) : `DATE_SUB`, propre à MySQL, échoue sur PostgreSQL.
- Bouton Export de `cdrviewer` sans effet : `$export` n'est jamais affecté. Derrière lui, `like "%…%"` est à lier en paramètre.
- « Delete Address » filtré par port : lit `$port`, jamais affecté ; le filtre est ignoré.
- `siptrace` : `REGEXP`, propre à MySQL.
- `drouting` : la `validation_regexp` des attributs des règles ne s'applique nulle part, leur formulaire n'en lit que `display_name` et `add_prefill_value`. En mode `None`, passerelles, transporteurs et règles n'ont pas de champ d'attributs, et chaque modification enregistre des attributs vides : garder `Input` dès qu'un attribut compte.
- Pagination : `OFFSET` après le `;` (boxes, systèmes, `db_config`), clauses dans le désordre (`alias_management`). Suppression sans socket de rtpengine et rtpproxy : `LIKE %`. Défauts aussi sous MySQL.
- `domains` : le format du domaine ne se vérifie que dans le navigateur. `domains.php` enregistre ce qu'il reçoit.
- `main.php` ne retrouve jamais la dernière page de l'outil : séparateur `/` manquant.
- `tviewer/lib/data_loader.php` : mort, appelé nulle part.
- Mots de passe du panneau en `md5(compte:mot de passe)`, sans sel. Aucune règle de longueur.
- Renommer un compte sans retaper son mot de passe le rend inutilisable : l'empreinte reste calculée sur l'ancien nom.
- Double authentification : la page d'inscription fait afficher le QR code par `api.qrserver.com`, à qui le navigateur envoie le secret TOTP ; `auth_login.php` ne mène jamais au tableau de bord. À ne pas activer en l'état.
- Session expirée : le panneau renvoie vers `/cp/index.php`, chemin de l'amont. Une redirection d'Apache suffit.
- Les pages écrivent de nombreux avertissements `Undefined array key` et de propriétés dynamiques, sans effet.

## À faire

- Rejouer en PP2 `Stop Call` après `fix(dialog)` (E06, D7). Relire le message de l'outil MI quand la boîte ne répond pas.
- Proposer à l'amont les correctifs marqués « à proposer », sur `9.3.6` et sur `master`.
- Au passage d'OpenSIPS en 4.0 : un nouveau `main` sur `master` (ou `9.4.0`) de l'amont, et une ligne `9.3.6` pour l'existant.
