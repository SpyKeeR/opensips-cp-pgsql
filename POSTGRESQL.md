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
