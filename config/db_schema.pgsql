--
-- Fresh install. Running this script DROPS every OCP table and its data;
-- the tables of OpenSIPS itself are left untouched.
--
-- Tables come first: a sequence backing a DEFAULT nextval() cannot be dropped
-- while the table referencing it still exists.
--

DROP TABLE IF EXISTS ocp_admin_privileges;
DROP TABLE IF EXISTS ocp_monitored_stats;
DROP TABLE IF EXISTS ocp_monitoring_stats;
DROP TABLE IF EXISTS ocp_boxes_config;
DROP TABLE IF EXISTS ocp_system_config;
DROP TABLE IF EXISTS ocp_tools_config;
DROP TABLE IF EXISTS ocp_dashboard;
DROP TABLE IF EXISTS ocp_extra_stats;
DROP TABLE IF EXISTS ocp_db_config;

DROP SEQUENCE IF EXISTS admin_id_seq;
DROP SEQUENCE IF EXISTS ocp_boxes_config_id_seq;
DROP SEQUENCE IF EXISTS ocp_system_config_id_seq;
DROP SEQUENCE IF EXISTS ocp_tools_config_id_seq;
DROP SEQUENCE IF EXISTS ocp_dashboard_id_seq;
DROP SEQUENCE IF EXISTS ocp_extra_stats_id_seq;
DROP SEQUENCE IF EXISTS ocp_db_config_id_seq;

-- --------------------------------------------------------

CREATE SEQUENCE admin_id_seq;
CREATE TABLE ocp_admin_privileges (
  id integer Primary KEY DEFAULT nextval('admin_id_seq'),
  first_name text NOT NULL default '',
  last_name text NOT NULL default '',
  username text NOT NULL default '',
  password text NOT NULL default '',
  ha1 text default '',
  blocked text default NULL,
  failed_attempts integer default 0,
  available_tools text NOT NULL default '',
  permissions text default NULL,
  secret text default NULL
);
ALTER SEQUENCE admin_id_seq OWNED BY ocp_admin_privileges.id;

-- CREATE OR REPLACE rather than CREATE, so the script stays replayable
CREATE OR REPLACE FUNCTION unix_timestamp(time_str varchar(19) ) RETURNS integer AS $$
  SELECT (date_part('epoch',to_timestamp(time_str, 'YYYY-MM-DD HH24:MI:SS')))::integer;
  $$ LANGUAGE SQL IMMUTABLE;

CREATE OR REPLACE FUNCTION unix_timestamp(time_str TIMESTAMP ) RETURNS integer AS $$
  SELECT (date_part('epoch',time_str))::integer;
  $$ LANGUAGE SQL IMMUTABLE;

INSERT INTO ocp_admin_privileges (username,password,first_name,last_name,ha1,available_tools,permissions) values ('admin','opensips','Super','Admin',md5('admin:opensips'),'all','all');

--
-- Table for `ocp_monitored_stats`
--

CREATE TABLE ocp_monitored_stats (
  name text NOT NULL,
  box_id integer NOT NULL default '0',
  PRIMARY KEY (name, box_id)
);
-- --------------------------------------------------------

--
-- Table for `ocp_monitoring_stats`
--

CREATE TABLE ocp_monitoring_stats (
  name text NOT NULL,
  time integer NOT NULL,
  value text NOT NULL default '0',
  box_id integer NOT NULL default '0',
  PRIMARY KEY (name, time, box_id)
);

-- --------------------------------------------------------

--
-- Table for `ocp_boxes_config`
--

CREATE SEQUENCE ocp_boxes_config_id_seq;
CREATE TABLE ocp_boxes_config (
  id integer Primary KEY DEFAULT nextval('ocp_boxes_config_id_seq'),
  name text NOT NULL DEFAULT '' UNIQUE,
  mi_conn text DEFAULT NULL,
  monit_conn text DEFAULT NULL,
  monit_user text DEFAULT NULL,
  monit_pass text DEFAULT NULL,
  monit_ssl smallint NOT NULL DEFAULT 0,
  "desc" text NOT NULL DEFAULT '',
  smonitcharts smallint NULL DEFAULT 1,
  assoc_id integer DEFAULT '-1'
);
ALTER SEQUENCE ocp_boxes_config_id_seq OWNED BY ocp_boxes_config.id;

INSERT INTO ocp_boxes_config (name,mi_conn,"desc",assoc_id) values ('Default box','json:127.0.0.1:8888/mi','Default box',1);

-- --------------------------------------------------------

--
-- Table for `ocp_system_config`
--

CREATE SEQUENCE ocp_system_config_id_seq;
CREATE TABLE ocp_system_config (
  assoc_id integer Primary KEY DEFAULT nextval('ocp_system_config_id_seq'),
  name text DEFAULT NULL,
  "desc" text DEFAULT ''
);
ALTER SEQUENCE ocp_system_config_id_seq OWNED BY ocp_system_config.assoc_id;

INSERT INTO ocp_system_config (assoc_id, name, "desc") values (1,'System 0','Default system');
SELECT setval('ocp_system_config_id_seq', 1);

-- --------------------------------------------------------

--
-- Table for `ocp_tools_config`
--

CREATE SEQUENCE ocp_tools_config_id_seq;
CREATE TABLE ocp_tools_config (
  id integer Primary KEY DEFAULT nextval('ocp_tools_config_id_seq'),
  module text NOT NULL,
  param text NOT NULL,
  value text DEFAULT NULL,
  box_id text DEFAULT '',
  UNIQUE (module, param, box_id)
);
ALTER SEQUENCE ocp_tools_config_id_seq OWNED BY ocp_tools_config.id;

-- --------------------------------------------------------

--
-- Table for `ocp_dashboard`
--

CREATE SEQUENCE ocp_dashboard_id_seq;
CREATE TABLE ocp_dashboard (
  id integer Primary KEY DEFAULT nextval('ocp_dashboard_id_seq'),
  name text DEFAULT NULL,
  content text DEFAULT NULL,
  "order" integer DEFAULT NULL,
  positions text DEFAULT NULL
);
ALTER SEQUENCE ocp_dashboard_id_seq OWNED BY ocp_dashboard.id;

INSERT INTO ocp_dashboard VALUES (1,'Default',E'{\"panel_1_widget_1\":\"{\\\"widget_title\\\":\\\"Users\\\",\\\"widget_box\\\":\\\"1\\\",\\\"addwidget\\\":\\\"Add\\\",\\\"widget_type\\\":\\\"registered_users_widget\\\",\\\"panel_id\\\":\\\"1\\\",\\\"widget_id\\\":\\\"panel_1_widget_1\\\"}\",\"panel_1_widget_2\":\"{\\\"widget_name\\\":\\\"CDR\\\",\\\"widget_refresh\\\":\\\"30\\\",\\\"addwidget\\\":\\\"Add\\\",\\\"widget_type\\\":\\\"cdr_widget\\\",\\\"panel_id\\\":\\\"1\\\",\\\"widget_id\\\":\\\"panel_1_widget_2\\\"}\",\"panel_1_widget_3\":\"{\\\"widget_title\\\":\\\"PKG Usage\\\",\\\"widget_box\\\":\\\"1\\\",\\\"widget_warning\\\":\\\"50\\\",\\\"widget_critical\\\":\\\"75\\\",\\\"widget_refresh\\\":\\\"\\\",\\\"addwidget\\\":\\\"Add\\\",\\\"widget_type\\\":\\\"pkg_widget\\\",\\\"panel_id\\\":\\\"1\\\",\\\"widget_id\\\":\\\"panel_1_widget_3\\\"}\",\"panel_1_widget_4\":\"{\\\"widget_title\\\":\\\"Shared memory\\\",\\\"widget_box\\\":\\\"1\\\",\\\"widget_warning\\\":\\\"50\\\",\\\"widget_critical\\\":\\\"75\\\",\\\"widget_refresh\\\":\\\"60\\\",\\\"addwidget\\\":\\\"Add\\\",\\\"widget_type\\\":\\\"shmem_widget\\\",\\\"panel_id\\\":\\\"1\\\",\\\"widget_id\\\":\\\"panel_1_widget_4\\\"}\",\"panel_1_widget_6\":\"{\\\"widget_name\\\":\\\"Dispatching\\\",\\\"widget_box\\\":\\\"1\\\",\\\"widget_partition\\\":\\\"default\\\",\\\"widget_set\\\":\\\"\\\",\\\"widget_refresh\\\":\\\"30\\\",\\\"editwidget\\\":\\\"Edit\\\",\\\"panel_id\\\":\\\"1\\\",\\\"widget_type\\\":\\\"dispatching_widget\\\",\\\"widget_id\\\":\\\"panel_1_widget_6\\\"}\",\"panel_1_widget_7\":\"{\\\"widget_name\\\":\\\"Dynamic Routing\\\",\\\"widget_box\\\":\\\"1\\\",\\\"widget_partition\\\":\\\"\\\",\\\"widget_refresh\\\":\\\"30\\\",\\\"editwidget\\\":\\\"Edit\\\",\\\"panel_id\\\":\\\"1\\\",\\\"widget_type\\\":\\\"gateways_widget\\\",\\\"widget_id\\\":\\\"panel_1_widget_7\\\"}\",\"panel_1_widget_11\":\"{\\\"widget_name\\\":\\\"RTPProxy\\\",\\\"widget_box\\\":\\\"1\\\",\\\"widget_set\\\":\\\"0\\\",\\\"widget_refresh\\\":\\\"60\\\",\\\"addwidget\\\":\\\"Add\\\",\\\"widget_type\\\":\\\"rtpproxy_widget\\\",\\\"panel_id\\\":\\\"1\\\",\\\"widget_id\\\":\\\"panel_1_widget_11\\\"}\",\"panel_1_widget_15\":\"{\\\"widget_name\\\":\\\"RTPEngine\\\",\\\"widget_box\\\":\\\"1\\\",\\\"widget_set\\\":\\\"0\\\",\\\"widget_refresh\\\":\\\"60\\\",\\\"addwidget\\\":\\\"Add\\\",\\\"widget_type\\\":\\\"rtpengine_widget\\\",\\\"panel_id\\\":\\\"1\\\",\\\"widget_id\\\":\\\"panel_1_widget_15\\\"}\"}',1,E'[{\"id\":\"panel_1_widget_1\",\"col\":6,\"row\":1,\"size_x\":2,\"size_y\":3},{\"id\":\"panel_1_widget_2\",\"col\":8,\"row\":1,\"size_x\":2,\"size_y\":3},{\"id\":\"panel_1_widget_3\",\"col\":4,\"row\":1,\"size_x\":2,\"size_y\":3},{\"id\":\"panel_1_widget_4\",\"col\":2,\"row\":1,\"size_x\":2,\"size_y\":3},{\"id\":\"panel_1_widget_6\",\"col\":2,\"row\":6,\"size_x\":2,\"size_y\":2},{\"id\":\"panel_1_widget_7\",\"col\":4,\"row\":6,\"size_x\":2,\"size_y\":2},{\"id\":\"panel_1_widget_11\",\"col\":6,\"row\":6,\"size_x\":2,\"size_y\":2},{\"id\":\"panel_1_widget_15\",\"col\":8,\"row\":6,\"size_x\":2,\"size_y\":2}]');
SELECT setval('ocp_dashboard_id_seq', 1);

-- --------------------------------------------------------

--
-- Table for `ocp_extra_stats`
--

CREATE SEQUENCE ocp_extra_stats_id_seq;
CREATE TABLE ocp_extra_stats (
  id integer Primary KEY DEFAULT nextval('ocp_extra_stats_id_seq'),
  name text DEFAULT NULL,
  input text DEFAULT NULL,
  box_id integer default NULL,
  tool text DEFAULT NULL,
  class text DEFAULT NULL,
  UNIQUE (name, tool, box_id)
);
ALTER SEQUENCE ocp_extra_stats_id_seq OWNED BY ocp_extra_stats.id;

-- --------------------------------------------------------

--
-- Table for `ocp_db_config`
--

CREATE SEQUENCE ocp_db_config_id_seq;
CREATE TABLE ocp_db_config (
  id integer Primary KEY DEFAULT nextval('ocp_db_config_id_seq'),
  config_name text NOT NULL default '',
  db_host text NOT NULL default '',
  db_port text NOT NULL default '',
  db_user text NOT NULL default '',
  db_pass text default NULL,
  db_name text NOT NULL default ''
);
ALTER SEQUENCE ocp_db_config_id_seq OWNED BY ocp_db_config.id;
