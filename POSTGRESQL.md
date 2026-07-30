# Portage PostgreSQL

Ce fork cible **PostgreSQL 18** et **PHP 8.2** exclusivement. Le projet amont
(OpenSIPS Control Panel) est développé et testé pour MySQL/MariaDB ; son support
PostgreSQL existe nominalement mais n'est ni testé ni maintenu.

Ce document recense chaque correction apportée : le fichier, la ligne d'origine, le
problème, la correction, le ticket amont associé s'il existe, et si le correctif est
proposable en amont.

**Environnement cible** : Debian 12 Bookworm · PHP 8.2 (Apache, mod_php) ·
PostgreSQL 18 (base `opensips`, rôle `opensips`) · OpenSIPS 3.6, MI JSON-RPC sur
`http://127.0.0.1:8888/mi`.

La colonne « Amont » distingue :

- **oui** — le correctif répare un bug réel, neutre pour MySQL : proposable tel quel ;
- **adapté** — proposable, mais seulement reformulé en branche `$config->db_driver` ;
- **non** — spécifique à ce fork (purge MySQL).

---

## A. Schéma — `config/db_schema.pgsql`

| Ligne (avant) | Problème | Correction | Ticket | Amont |
|---|---|---|---|---|
| 118 | `INSERT INTO \`ocp_dashboard\`` : backticks, délimiteur d'identifiant MySQL invalide en PostgreSQL → erreur de syntaxe, le dashboard par défaut n'est jamais inséré | Backticks retirés | [#306](https://github.com/OpenSIPS/opensips-cp/pull/306) | oui |
| 118 | Les deux littéraux JSON (`content`, `positions`) utilisent l'échappement antislash de MySQL. Avec `standard_conforming_strings = on` (défaut depuis PG 9.1), les antislashs sont conservés littéralement : `json_decode()` renvoie `null` et le dashboard est vide — **sans aucune erreur SQL** | Préfixe `E` sur les deux littéraux (chaîne à syntaxe d'échappement), ce qui restitue exactement la sémantique MySQL | [#306](https://github.com/OpenSIPS/opensips-cp/pull/306) | oui |
| 97, 98, 100 | `ocp_tools_config` : trois contraintes `UNIQUE` **indépendantes** sur `module`, `param` et `box_id`. Le schéma MySQL définit une contrainte **composite**. En l'état, une seule ligne par module et une seule ligne par nom de paramètre sont insérables dans toute la table | `UNIQUE (module, param, box_id)` en contrainte de table | [#310](https://github.com/OpenSIPS/opensips-cp/issues/310) | oui |
| 59-69 | `ocp_boxes_config` : la colonne `name` (`varchar(64) NOT NULL DEFAULT ''`) et sa contrainte `UNIQUE` présentes côté MySQL ont disparu. Cause racine des `Undefined array key "name"` dans `config/boxes.load.php` et les templates `boxes_config.*` | `name text NOT NULL DEFAULT '' UNIQUE` ajoutée après `id` | — | oui |
| 71 | L'INSERT de la box par défaut n'alimentait pas `name` | `name = 'Default box'` ajouté | — | oui |
| 153-159 | Bloc `CREATE SEQUENCE config_id_seq` + `CREATE TABLE config` : collision avec le schéma d'OpenSIPS lui-même, `scripts/postgres/config-create.sql` créant déjà une table `config` | Bloc retiré — la version OpenSIPS fait autorité | — | oui |
| 15, 36, 50 | `SET CLIENT_ENCODING TO 'latin1'` (3 occurrences) : reliquat de `SET NAMES latin1` d'un dump MySQL. Déclare au serveur que le reste du flux SQL est en ISO-8859-1, ce qui corromprait tout caractère non-ASCII dans une base UTF8 | Les trois occurrences supprimées | — | oui |
| 127-134 | `ocp_extra_stats` : aucune contrainte `UNIQUE`, donc aucune cible de conflit possible pour le `REPLACE INTO` de `statistics.php:111` (qui, de ce fait, n'a jamais rien remplacé côté MySQL non plus — il ajoutait un doublon à chaque enregistrement) | `UNIQUE (name, tool, box_id)` ajoutée, cible du `ON CONFLICT` (cf. C.2) | — | oui |
| 44-49 | `ocp_monitoring_stats` : `PRIMARY KEY (name, time, box_id)` du schéma MySQL perdue, et **aucun index** de remplacement. Doublons libres, et seq scans sur une table de métriques qui grossit indéfiniment | `PRIMARY KEY (name, time, box_id)` rétablie | — | oui |
| 33 | `ocp_monitored_stats` : PK réduite à `name` seul (MySQL : `(name, box_id)`) → une même statistique ne peut être monitorée que sur **une seule** box | `PRIMARY KEY (name, box_id)` rétablie | — | oui |
| 86, 118 | Ces INSERT forcent `assoc_id = 1` / `id = 1` sans consommer la séquence. MySQL réajuste l'`AUTO_INCREMENT` sur insertion explicite, PostgreSQL non : la séquence reste à 0 et le **premier** ajout de système ou de panneau via l'UI échoue en `duplicate key value violates unique constraint` | `SELECT setval(…, 1);` ajouté après chacun des deux INSERT | — | oui |

### Note sur `UNIQUE (name, tool, box_id)`

`ocp_extra_stats.box_id` est `integer default NULL`, et PostgreSQL considère les NULL
comme distincts dans un index unique : une ligne à `box_id IS NULL` échapperait à la
contrainte. En pratique `$_SESSION['box_id']` est toujours renseigné au moment de
l'insertion (`web/tools/system/smonitor/statistics.php:117`). La contrainte simple a été
préférée à `UNIQUE NULLS NOT DISTINCT` (PostgreSQL 15+) pour rester proposable en amont.

### Vérification

Sur la machine cible, base vierge :

```sh
psql -v ON_ERROR_STOP=1 -U opensips -d opensips -f config/db_schema.pgsql
psql -U opensips -d opensips -c 'SELECT content::json, positions::json FROM ocp_dashboard;'
```

La seconde commande doit parser sans erreur — c'est le contrôle du point `E'…'`, qui
échoue silencieusement (JSON invalide stocké, `json_decode()` à `null`) plutôt que
bruyamment.

---

## B. Backticks dans les requêtes SQL du code PHP

Le backtick est le délimiteur d'identifiant de MySQL ; PostgreSQL utilise le guillemet
double, qui est le délimiteur du standard SQL. Les 19 occurrences ont été converties.
Là où le SQL est dans une chaîne PHP entre guillemets doubles, les guillemets doubles SQL
sont échappés (`"\"".$attr."\""`).

À noter que `order` (table `ocp_dashboard`) est un **mot réservé** : son délimitage n'est
pas cosmétique, il est obligatoire sur les deux moteurs.

| Fichier | Ligne | Identifiants concernés | Amont |
|---|---|---|---|
| `web/common/cfg_comm.php` | 249 | `name`, `order` | oui |
| `web/tools/system/dashboard/dashboard.php` | 303, 374 | `name`, `order` | oui |
| `web/tools/system/dashboard/template/dashboard.edit_panel.php` | 68 | `name`, `order` | oui |
| `web/tools/system/dashboard/template/functions.inc.php` | 33-38 | `order` (×6, `UPDATE … CASE WHEN`) | oui |
| `web/tools/admin/boxes_config/boxes_config.php` | 57, 58, 64, 142 | noms de colonnes construits dynamiquement depuis `$config->boxes` | oui |
| `web/tools/admin/boxes_config/system_config.php` | 56, 57, 62, 134 | idem depuis `$config->systems` | oui |
| `web/tools/system/smonitor/statistics.php` | 111, 159 | `name`, `input`, `tool`, `class` | oui |
| `web/common/tools/tviewer/lib/data_loader.php` | 91, 116, 135, 173 | colonnes issues de `custom_table_column_defs` | oui |

Les backticks de `web/common/charting/*.php` sont des littéraux de gabarit JavaScript et
des commentaires, pas du SQL : ils sont laissés intacts.

### Vérification

`php -l` sur les 8 fichiers, et plus aucun backtick hors `web/common/charting/`.

---

## C. Syntaxes MySQL sans équivalent direct

### C.1 `ON DUPLICATE KEY UPDATE` → `ON CONFLICT … DO UPDATE`

Point non évident : la forme MySQL répète les `?` dans la clause `UPDATE`, d'où le
`execute(array_merge($values, $values))`. `DO UPDATE SET col = EXCLUDED.col` ne rebinde
rien, donc **le doublement des paramètres doit disparaître en même temps**, sinon
`execute()` échoue sur le nombre de paramètres.

| Fichier | Ligne | Cible du conflit | Correction | Ticket | Amont |
|---|---|---|---|---|---|
| `web/tools/admin/boxes_config/boxes_config.php` | 68, 74 | `(id)` | `SET "col"=EXCLUDED."col"` ; `array_merge` retiré ; `;` parasite en fin de `$update_query` retiré | [#309](https://github.com/OpenSIPS/opensips-cp/issues/309) | adapté |
| `web/tools/admin/boxes_config/system_config.php` | 66, 71 | `(assoc_id)` | idem | [#309](https://github.com/OpenSIPS/opensips-cp/issues/309) | adapté |
| `web/tools/admin/tools_config/tools_config.php` | 82, 87 | `(module, param, box_id)` | `SET value=EXCLUDED.value` ; 3 paramètres liés au lieu de 6 | [#309](https://github.com/OpenSIPS/opensips-cp/issues/309) | adapté |

Le terminateur de la liste `SET` (`"id"=EXCLUDED."id"`, `"assoc_id"=EXCLUDED."assoc_id"`)
est une affectation sans effet : elle réécrit la colonne du conflit avec sa propre valeur.
Elle est conservée pour garantir que le `SET` n'est jamais vide, comme le faisait le
`\`id\`=?` d'origine.

`tools_config.php:82` n'inclut pas `box_id` dans la liste de colonnes : PostgreSQL infère
l'index unique à partir des colonnes citées dans `ON CONFLICT`, indépendamment des
colonnes insérées, et la ligne prend `box_id = ''` par défaut. Le comportement est correct.

### C.2 `REPLACE INTO` → `INSERT … ON CONFLICT … DO UPDATE`

| Fichier | Ligne | Cible du conflit | Amont |
|---|---|---|---|
| `web/tools/admin/tools_config/tools_config.php` | 102 | `(module, param, box_id)` | adapté |
| `web/tools/system/smonitor/statistics.php` | 111 | `(name, tool, box_id)`, contrainte ajoutée en A | adapté |

Changement de comportement assumé : `REPLACE` faisait DELETE + INSERT, donc réattribuait
un nouvel `id`. `ON CONFLICT DO UPDATE` conserve l'`id` existant — ce qui est préférable,
`ocp_monitored_stats` et `ocp_monitoring_stats` référençant la statistique par son nom
composé (`statistics.php:133-147`).

### C.3 `web/common/tools/tviewer/lib/data_loader.php`

Ce fichier cumulait des défauts qui le rendaient inopérant sur **n'importe quelle** base.

| Ligne | Problème | Correction | Amont |
|---|---|---|---|
| 10 | `require_once(".../cfg_comm.pgp")` — le fichier n'existe pas (`.php`) → fatal error inconditionnelle | Extension corrigée | oui |
| 37 | `$db_host.":".$db_port` → DSN PDO invalide ; la forme attendue est `;port=` (cf. `config/db.inc.php:44`) | `";port="` | oui |
| 75-76 | `mysql_real_escape_string()` sur `LIMIT`/`OFFSET` — fonction **supprimée en PHP 7** | `intval()` | oui |
| 92 | idem sur la direction de tri | Liste blanche stricte `ASC`/`DESC` : une direction est de la syntaxe, pas une valeur, elle ne peut pas être liée | oui |
| 116, 135 | idem sur les motifs `LIKE`, concaténés dans le SQL | Placeholders `?` avec `$aWhereBind[]` | oui |
| 145 | `SELECT SQL_CALC_FOUND_ROWS` — MySQL uniquement | Retiré | adapté |
| 162 | `SELECT FOUND_ROWS()` — MySQL uniquement, sans équivalent PostgreSQL | Second `SELECT COUNT(*)` réutilisant le même `WHERE` et les mêmes paramètres liés | adapté |
| 152, 164, 176 | `query()` sur du SQL désormais paramétré | `prepare()` + `execute($aWhereBind)` | oui |
| 202 | Requête combo avec la valeur interpolée → injection SQL | Paramètre lié | oui |
| 204 | `if($translated_value)` — test **inversé** : déclenchait `fatal_error` en cas de succès | `=== false` | oui |

Les identifiants (`$aColumns`, `$sTable`, `$sIndexColumn`) proviennent de
`$custom_config[…]['custom_table_column_defs']` (L.21-24), donc de la configuration et non
de l'entrée utilisateur : ils restent concaténés, délimités par des guillemets doubles.

### C.4 Autres syntaxes MySQL bloquantes

| Fichier | Ligne | Problème | Correction | Amont |
|---|---|---|---|---|
| `web/tools/system/dashboard/dashboard.php` | 343 | `INSERT INTO t () VALUES ()` — MySQL uniquement | `INSERT INTO t DEFAULT VALUES` | adapté |
| `web/tools/system/dashboard/dashboard.php` | 353, 363 | `select max(id)` puis `$resultset[0]["max(id)"]` : PostgreSQL nomme la colonne `max`, la lecture renvoie `null` et l'`UPDATE` L.374 cible `id = NULL` | Alias `as max_id` des deux côtés | oui |
| `web/tools/system/dashboard/dashboard.php` | 379 | `$panel_name` n'est jamais assigné dans ce bloc → nom `NULL` pour tout panneau cloné. Les deux sites frères (L.309, L.429) utilisent bien `$_POST['panel_name']`, et `template/dashboard.clone.php:32` génère ce champ | `$_POST['panel_name']` | oui |
| `web/tools/system/cdrviewer/template/dashboard_widgets/cdr_widget.php` | 44-47 | `curdate()`, et `interval 1 day` sans délimiteurs | `CURRENT_DATE`, `INTERVAL '1 day'` | adapté |
| `web/tools/system/cdrviewer/template/dashboard_widgets/cdr_widget.php` | 51-55 | `$rows[n]['count(*)']` : PostgreSQL nomme la colonne `count` | `count(*) as cnt` + `$rows[n]['cnt']` | oui |
| `web/tools/system/cdrviewer/lib/functions.inc.php` | 109, 111 | `DATE_SUB(?, INTERVAL n SECOND)` — MySQL uniquement | `?::timestamp - INTERVAL 'n second'` | adapté |
| `web/tools/system/cdrviewer/cdrviewer.php` | 114 | `like "%…%"` : PostgreSQL lit `"…"` comme un **identifiant** → `ERROR: column "%x%" does not exist`. Doublé d'une injection SQL sur une valeur issue de `$_SESSION` | Paramètre lié. `cdr_put_to_download()` concaténait `$sql_search` sans canal pour les valeurs (`lib/functions.inc.php:216`) : un 5ᵉ paramètre optionnel `$sql_search_vals` a été ajouté, ce qui aligne l'export sur le template principal (`template/cdrviewer.main.php:52-58`) | oui |

### C.5 `LIMIT` / `OFFSET` malformés

Ces requêtes sont cassées sur **les deux** moteurs, pas seulement PostgreSQL.

| Fichier | Ligne | Problème | Amont |
|---|---|---|---|
| `web/tools/admin/boxes_config/template/boxes_config.main.php` | 85-87 | `" OFFSET n"` concaténé **après** le `;` de fin de requête → SQL invalide dès la page 2 | oui |
| `web/tools/admin/boxes_config/template/system_config.main.php` | 82-84 | idem | oui |
| `web/tools/admin/db_config/template/db_config.main.php` | 74-76 | idem | oui |
| `web/tools/users/alias_management/template/alias_management.main.php` | 279 | `limit … order by … OFFSET` : clauses dans le désordre | oui |
| `web/tools/system/rtpengine/rtpengine.php` | 241 | `LIKE %` sans motif délimité | oui |
| `web/tools/system/rtpproxy/rtpproxy.php` | 253 | idem | oui |

Les formes correctes `LIKE '%'` existaient déjà dans les templates correspondants
(`rtpengine.main.php:76`, `rtpproxy.main.php:77`).

### Vérification

`php -l` sur les 15 fichiers modifiés. Parcours fonctionnel : Boxes Config (édition,
ajout, page 2), System Config, DB Config, Tools Config (global et par box), Dashboard
(ajout **et clonage** de panneau), SMonitor (ajout puis modification d'une statistique
custom), CDR Viewer (recherche et export CSV), widget CDR du dashboard, Alias Management
(page 2), RTPProxy/RTPEngine (suppression sans socket), et un module tviewer
(`system/tls_mgm`) en exerçant tri, pagination et recherche.

---

## E. Dialecte PostgreSQL

PostgreSQL étant la cible unique, les branchements `$config->db_driver` disparaissent au
profit du SQL PostgreSQL direct. Ce sont ces branches qui portaient l'essentiel des bugs :
sur les 6 sites existants, 3 étaient cassés et 2 autres sites équivalents n'avaient
aucune branche pgsql du tout.

### E.1 `REGEXP` → `~*`

| Fichier | Ligne | État avant | Correction | Amont |
|---|---|---|---|---|
| `web/tools/system/drouting/gateways.php` | 252-257 | La branche mysql finissait par `regexp ` **sans placeholder** et la branche pgsql avait `~* ?`, mais les deux étaient exécutées via `query($sql.$sql_regex)` → **cassé dans les deux cas** | `~* ?` avec `prepare()` + `execute()` | adapté |
| `web/tools/system/drouting/gateways.php` | 279-282 | La branche pgsql interrogeait `table_rules` au lieu de `table_carriers` → **mauvaise table**, le nettoyage des carriers ne trouvait jamais rien | Table corrigée, branche aplatie | oui |
| `web/tools/system/drouting/carriers.php` | 247-250 | Branche correcte | Aplatie | adapté |
| `web/tools/system/drouting/template/carriers.main.php` | 38-44 | Branche correcte, mais la valeur liée était entourée d'apostrophes littérales → **ne matchait jamais** | Aplatie, apostrophes retirées | oui |
| `web/tools/system/drouting/template/rules.main.php` | 48-54 | Branche correcte, valeur liée correcte | Aplatie | adapté |
| `web/tools/system/drouting/template/rules.main.php` | 82-83 | **Aucune branche pgsql**, et valeur liée entourée d'apostrophes | `~* ?`, apostrophes retirées | oui |
| `web/tools/system/siptrace/template/tracer.main.php` | 27 | **Aucune branche pgsql** | `~* ?` | adapté |

#### Apostrophes dans les valeurs liées

Défaut récurrent et non évident : plusieurs motifs de regex étaient construits **avec des
apostrophes littérales**, par exemple `"'(^|,)".$del_id."(=|,|$)'"`. C'est correct pour
un chemin par concaténation (les apostrophes délimitent la chaîne SQL) et pour
`preg_replace()` (les apostrophes servent de délimiteur PCRE), mais **faux pour une valeur
liée** : le motif recherché contient alors les apostrophes elles-mêmes et ne correspond
jamais.

Dans `carriers.php:241`, une même variable servait aux deux usages. Le motif SQL et le
motif PCRE sont désormais séparés :

```php
//bound as a value, so without the quotes the preg patterns use as delimiters
$sql_regex  = "(^#".$del_id."(=[^,]+)?,)|…";
$preg_regex = "'".$sql_regex."'";
```

`gateways.php:248-249` conserve ses apostrophes sur `$repl_regex1`/`$repl_regex2`, qui ne
servent qu'à `preg_replace()`.

### E.2 `LIKE` → `ILIKE` (51 occurrences, 25 fichiers)

MySQL est insensible à la casse par sa collation (`utf8_general_ci`) ; PostgreSQL est
sensible à la casse. Sans `ILIKE`, **tous** les filtres de recherche de l'interface
deviennent muets dès que la casse saisie diffère de celle stockée.

Modules concernés : `addresses`, `cdrviewer`, `clusterer`, `dispatcher`, `drouting`
(carriers, rules, gateways, groups), `loadbalancer`, `rtpengine`, `rtpproxy`, `tracer`,
`admin/list_admins`, `users/alias_management`, `users/group_management`,
`users/user_management`, et `common/tools/tviewer`.

Les 4 occurrences `LIKE '%'` (`rtpengine.php:241`, `rtpengine.main.php:76`,
`rtpproxy.php:253`, `rtpproxy.main.php:77`) sont des « tout accepter » : la casse n'y a
aucun effet, elles restent inchangées.

Ce correctif **rompt la compatibilité MySQL** au sens strict (`ILIKE` n'y existe pas) :
proposable en amont uniquement reformulé en branche `db_driver`.

### Vérification

`php -l` sur les 27 fichiers modifiés ; plus aucun `regexp ?` ni branche `db_driver ==`
hors du cas traité en F. Fonctionnellement : rechercher une valeur connue **en casse
inversée** dans chaque écran de filtrage ; supprimer une gateway référencée à la fois par
une règle et par un carrier (exerce les deux sites de `gateways.php`) ; supprimer un
carrier référencé par une règle (exerce `carriers.php`) ; recherche plein texte dans
SIP Trace.

---

## F. Purge MySQL

PostgreSQL étant la cible unique, les traces de MySQL sont retirées. **Aucun de ces
changements n'est proposable en amont** — le projet amont reste MySQL-first.

| Fichier | Ligne | Changement |
|---|---|---|
| `config/db.inc.php` | 26-27 | `db_driver = "pgsql"` (était `"mysql"`) ; commentaire ajusté |
| `config/db.inc.php` | 47 | Attribut d'exemple `PDO::MYSQL_ATTR_LOCAL_INFILE` → `PDO::ATTR_PERSISTENT`, la constante MySQL n'existant pas sous le pilote pgsql |
| `web/tools/system/cdrviewer/lib/functions.inc.php` | 220-221 | Bloc `if (db_driver == "mysql") setAttribute(PDO::MYSQL_ATTR_USE_BUFFERED_QUERY, false)` supprimé |
| `config/db_schema.mysql` | — | Supprimé |
| `config/tools/system/{callcenter,config,smpp,sockets_mgm,tcp_mgm,tls_mgm,uac_registrant}/db.inc.php`, `web/common/tools/tviewer/samples/db.inc.php` | 27-28 | Ligne d'exemple commentée `['db_driver'] = "mysql"` → `"pgsql"` (8 fichiers) |
| `INSTALL` | 10 | « A DB server (mysql/postgres/sqlite/oracle etc) » → PostgreSQL uniquement |
| `INSTALL` | 63-64 | `php-mysql` → `php-pgsql` (Debian et RedHat) |
| `INSTALL` | 88-92 | Variante `mysql -Dopensips` retirée ; la commande `psql` restante inclut `-v ON_ERROR_STOP=1`, sans quoi les erreurs du schéma passent inaperçues |
| `web/common/tools/tviewer/lib/data_loader.php` | 110 | Commentaire hérité de DataTables affirmant que « MySQL's regex functionality is very limited » : clause retirée |

### Ce qui n'a délibérément pas été touché

- **`ChangeLog`** — c'est un historique de versions ; le réécrire serait factuellement faux.
- **Les 16 lignes `//$config->db_pass_<outil> = "mysql";`** (`config/tools/*/db.inc.php`) :
  ce sont des exemples de **mot de passe** dont la valeur est la chaîne `mysql`, pas des
  références au pilote. Les modifier n'aurait aucun sens sémantique.
- **`$config->db_driver`** subsiste comme variable : elle alimente le DSN PDO
  (`web/db_connect.php:27` et ses ~30 copies). Plus aucun code ne branche dessus.
- Le commentaire `data_loader.php:169` mentionne MySQL, mais c'est précisément son objet :
  il explique pourquoi `SQL_CALC_FOUND_ROWS` a été remplacé.

### Vérification

Hors `ChangeLog` et hors les 16 mots de passe d'exemple, plus aucune occurrence de
`mysql`. `grep -rn "db_driver ==" web/ config/` ne remonte plus rien. L'application doit
démarrer avec un `config/db.inc.php` non modifié par l'installateur.

---

## D. Compatibilité PHP 8.2

Chaque avertissement est traité par sa **cause** — colonne absente, variable non
initialisée, nom de variable erroné. Aucun `@` ni `isset()` défensif n'a été ajouté pour
masquer un symptôme.

| Fichier | Ligne | Problème | Correction | Amont |
|---|---|---|---|---|
| `config/boxes.load.php` | 41, 53 | `Undefined array key "name"` sur chaque chargement de page, et `$_SESSION['boxes']` empoisonné pour toute l'interface | **Aucun changement PHP** : la cause était l'absence de la colonne dans le schéma, corrigée en A.3. Les 9 clés de `$config->boxes` (`config/tools/admin/boxes_config/settings.inc.php`) correspondent maintenant toutes à une colonne réelle | oui |
| `web/tools/admin/boxes_config/template/boxes_config.main.php` | 112 | idem, lecture directe de la colonne | idem, résolu par A.3 | oui |
| `web/tools/admin/boxes_config/template/boxes_config.main.php` | 113 | `$systems[$resultset[$i]['assoc_id']]['name']` : une box dont l'`assoc_id` ne correspond à aucun système donne `Undefined array key` puis `null['name']`. Cas atteignable dès l'origine — le schéma déclare `assoc_id integer DEFAULT '-1'`, valeur qui n'a jamais de système correspondant | Résolution de l'`assoc_id` extraite avant le rendu, avec un `isset()` sur l'existence du système et repli sur chaîne vide | oui |
| `web/tools/admin/boxes_config/template/boxes_config.main.php` | 105-119 | `$details_link` n'est assigné que dans `if(!$_SESSION['read_only'])` mais affiché **inconditionnellement** L.119 → `Undefined variable` pour tout compte read-only. `$edit_link` et `$delete_link` (L.121-122) sont eux bien dans le bloc conditionnel | L'assignation de `$details_link` sort du bloc : « détails » est une vue en lecture seule, donc légitime pour un compte read-only. L'incohérence était dans la structure, pas dans l'intention | oui |
| `web/tools/system/drouting/template/rules.main.php` | 81 | `$search_attributes` est assigné, mais les lignes 82 et 84 lisent `$search_attrs` : `Undefined variable`, et le filtre sur les attributs **ne s'applique jamais** | Variable renommée `$search_attrs`, conformément à la clé de session `rules_search_attrs` et à la forme correcte de `template/gateways.main.php:69` | oui |
| `web/tools/system/rtpengine/rtpengine.php` | 269 | `print $result;` — `$result` n'est jamais assigné dans ce fichier ; reliquat mort | Ligne supprimée | oui |
| `web/tools/system/rtpproxy/rtpproxy.php` | 281 | idem | Ligne supprimée | oui |

### Défauts relevés par intelephense (analyse statique VSCode)

Un second passage a été fait sur les diagnostics `P1008` / `P1116` d'intelephense. La
**grande majorité sont des faux positifs** : intelephense ne suit pas les variables à
travers les `require`/`include`, or c'est le mécanisme de partage de contexte de tout OCP
(`$link` depuis `db_connect.php`, `$config_modules` depuis `config/modules.inc.php`,
`$login_err` depuis `config/local.inc.php`, `$page_id` / `$table` / `$page_name` depuis les
`header.php` de chaque outil). Les défauts réels isolés dans le lot :

| Fichier | Ligne | Problème | Correction | Amont |
|---|---|---|---|---|
| `web/auth_index.php` | 42 | `is_null($conifg->twoFactorDomain)` — **faute de frappe** sur `$config`. Le test porte donc sur `null->…`, il est toujours vrai, et `$config->twoFactorDomain` est **systématiquement** écrasé par `$_SERVER['HTTP_HOST']`. La valeur configurée dans `config/globals.php:35` n'a jamais servi, alors que le commentaire y annonce « Can be set to null for automatic fetching » — l'automatisme était en fait le seul mode possible | `$config` | oui |
| `web/auth_login.php` | 68 | `$avail_tools` n'est jamais défini dans ce fichier (il l'est dans `login.php:144`, depuis le résultat SQL). `$dashboard` restait donc toujours `false` : **avec la double authentification active, l'utilisateur n'était jamais redirigé vers le dashboard**, contrairement au parcours sans 2FA | `$_SESSION['user_tabs']`, alimenté L.55 et équivalent d'après `login.php:152-155` | oui |
| `web/auth_login.php` | 91 | `$stmt->execute(array($name))` alors que la requête `SELECT COUNT(*) … FROM ocp_dashboard` **n'a aucun placeholder**, et que `$name` n'existe pas ici. **Défaut sensible à PostgreSQL** : `pdo_pgsql` prépare nativement et rejette un nombre de paramètres non conforme, là où l'émulation MySQL tolérait le paramètre excédentaire. La branche mourait donc sur « Failed to fetch db! » | `execute()` sans argument, comme `login.php:204` | oui |
| `web/auth_login.php`, `web/login.php` | 75-78, 188-191 | `isset($value['path'])` / `$value['path']` dans une boucle `foreach (… as $module => $values)` — **`$value` au singulier n'existe pas**. La clé `path` d'un module était donc toujours ignorée, le chemin étant reconstruit en `groupe/module`. Sans effet visible aujourd'hui (`config/modules.inc.php:50` déclare `"path" => "system/dashboard"`, identique au chemin reconstruit) mais latent pour tout module dont le `path` diffère | `$values` | oui |

Trois défauts CSS réels ont aussi été confirmés :

| Fichier | Ligne | Problème | Correction |
|---|---|---|---|
| `web/style_tools.css` | 4 | `color:#33333;` — hexadécimal à **5 chiffres**, invalide : la déclaration entière est ignorée par le navigateur | `#333333` |
| `web/style_tools.css` | 477-478 | `####################` employé comme séparateur de section, mais `#` n'introduit pas un commentaire en CSS. Le parseur y voit un sélecteur invalide et absorbe le bloc suivant en récupération d'erreur — la règle `h1` de la ligne 482 pouvait être perdue | `/* … */` |
| `web/style.css` | 83 | `color: #000000;  ! important` — le `! important` est **après** le point-virgule : jeton parasite qui invalide la suite de la règle | `color: #000000 !important;` |

Les cinq déclarations `#box-shadow:`, `#overflow:`, `#width:`, `#height:`, `#top:`
(`style_tools.css:117, 449, 509, 516, 520`) sont un procédé volontaire de mise en
commentaire : invalides mais silencieusement ignorées, c'est-à-dire l'effet recherché.
Laissées en place.

Enfin, les ~40 erreurs TypeScript sur `web/**/*.js` (`tviewer.main.js`,
`boxes_config/functions.js`, etc.) sont **intégralement des faux positifs** : ces fichiers
ne sont pas du JavaScript mais des fragments HTML débutant par `<script
language="JavaScript">`, inclus côté serveur par `require("lib/".$page_id.".main.js")`.
VSCode les analyse comme du JS et butte sur la balise. Les renommer casserait toutes les
inclusions.

### Passe runtime restant à faire

Les corrections ci-dessus couvrent les avertissements dont la cause est **établie par
analyse statique**. La passe runtime prévue n'a pas pu être exécutée dans
l'environnement de développement (pas de serveur PostgreSQL ni d'Apache disponible) :
elle reste à faire sur la machine Debian cible.

```apache
# vhost de test
php_value error_reporting E_ALL
php_flag display_errors On
```

Parcourir l'intégralité de l'interface **en compte admin puis en compte read-only**, et
vérifier que le log Apache est exempt de `PHP Warning` et `PHP Deprecated`. Les zones à
surveiller en priorité, car elles lisent `$_POST[$attr]` en boucle sur des clés issues de
la configuration :

- `web/tools/admin/boxes_config/boxes_config.php:56` et `:143`
- `web/tools/admin/boxes_config/system_config.php:55` et `:135`
- `web/tools/admin/tools_config/tools_config.php:87` et `:107`

Un champ de type `checklist` dont aucune case n'est cochée ne poste rien : c'est le cas de
figure le plus susceptible de produire un `Undefined array key` résiduel.

### Vérification

`php -l` sur les 4 fichiers modifiés. Les variables `$search_*` ont été auditées dans
l'ensemble de `web/` : plus aucune n'est assignée sans être relue, ce qui était la
signature du défaut de `rules.main.php:81`.

---

## Défauts identifiés, non corrigés

Consignés pour ne pas les reperdre ; hors périmètre des corrections en cours.

### Schéma

- Les séquences sont créées sans `OWNED BY` et il n'y a de `DROP … IF EXISTS` que sur 2
  des 9 tables : le script n'est pas rejouable (`relation … already exists`).
- `admin_id_seq` (L.1) est hors de la convention de nommage `<table>_id_seq` suivie par
  toutes les autres séquences.
- Types laxistes hérités de la conversion : `text` partout au lieu des `varchar(N)`
  d'origine, `smonitcharts` déclarée `NULL` alors que MySQL la veut `NOT NULL`,
  `ocp_db_config` avec des `DEFAULT ''` sur des colonnes que MySQL laisse sans défaut.
- `ocp_extra_stats.box_id` est `integer DEFAULT NULL` : une ligne à `box_id IS NULL`
  échapperait à la contrainte `UNIQUE (name, tool, box_id)` ajoutée en A.6, PostgreSQL
  traitant les NULL comme distincts. Sans effet en pratique
  (`smonitor/statistics.php:117` fournit toujours `$_SESSION['box_id']`), mais
  `UNIQUE NULLS NOT DISTINCT` serait plus strict — au prix de la portabilité amont.

### Code

- `web/tools/system/drouting/rules.php:274` — `routeid='".$search_routeid."'` concaténé :
  injection SQL, et littéral de type chaîne comparé à une colonne entière.
- Comparaisons `=` sur `username` / `domain` (authentification, gestion des utilisateurs,
  drouting/groups) : MySQL les résolvait sans tenir compte de la casse via sa collation,
  PostgreSQL non. Le comportement change donc pour ces écrans. **Hors périmètre** : le code
  d'authentification est explicitement exclu, et modifier la sémantique de `=` sur des URI
  SIP est une décision fonctionnelle distincte du portage.
- `web/common/tools/tviewer/lib/data_loader.php` reste sans échappement d'identifiant
  vérifié : `$aColumns` et `$sTable` viennent de la configuration (`tviewer.inc.php`), pas
  de l'utilisateur, mais aucune validation ne le garantit structurellement.
- Les ~30 copies de `lib/db_connect.php` dupliquent le même code de connexion PDO. Aucune
  incidence PostgreSQL, mais toute évolution du DSN doit être répétée 30 fois.
