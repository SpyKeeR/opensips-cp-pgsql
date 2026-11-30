<?php
require_once(__DIR__."/../../../../system/dashboard/template/widget/widget.php");

class cdr_widget extends widget
{
	public $total_cdrs;

	function __construct($array) {
    if (isset($array['widget_refresh']) && $array['widget_refresh'] != '')
      $r = intval($array['widget_refresh']) * 1000;
    else
      $r = 60000; # one minute is the default
		parent::__construct($array['panel_id'], $array['widget_name'], 2, 3, $array['widget_name'], $r);
		$this->set_cdr_entries();
	}

	public static function get_name() {
		return "CDR widget";
	}

	function display_test() {
    echo ('
      <table style="table-layout: fixed;
        width: 90%; height:20px; margin: auto; margin-left: 10px; font-weight: bolder;" cellspacing="2" cellpadding="2" border="0">
      ');
    echo ('
      <tr><td class="rowEven" width="55%">Today: </td><td style="text-align: right;">'.$this->today_cdrs.'</td></tr>
      <tr><td class="rowEven">Yesterday: </td><td style="text-align: right;">'.$this->yesterday_cdrs.'</td></tr>
      <tr><td class="rowEven">Last 7 days: </td><td style="text-align: right;">'.$this->last_week_cdrs.'</td></tr>
      <tr><td class="rowEven">Prev 7 days: </td><td style="text-align: right;">'.$this->prev_week_cdrs.'</td></tr>
      <tr><td class="rowEven" width="40%">Total: </td><td style="text-align: right;">'.$this->total_cdrs.'</td></tr>');
    echo('</table>');
	}

	function echo_content() {
		$this->display_test();
	}

	function set_cdr_entries() {
    session_load_from_tool("cdrviewer");
		require(__DIR__."/../../lib/db_connect.php");
		$cdr_table = get_settings_value_from_tool("cdr_table", "cdrviewer");
    // one scan, one row of named counts: the rows of a UNION ALL come in no guaranteed order
    $sql = "select count(*) as total, ".
      "count(*) filter (where time > current_date) as today, ".
      "count(*) filter (where time > current_date - interval '1 day' and time < now() - interval '1 day') as yesterday, ".
      "count(*) filter (where time < now() and time > now() - interval '1 week') as last_week, ".
      "count(*) filter (where time < now() - interval '1 week' and time > now() - interval '2 weeks') as prev_week ".
      "from ".$cdr_table;
		// a missing or unreadable CDR table (cdrviewer's cdr_table setting) must not
		// take the whole dashboard down: log why, show the counts as unavailable
		try {
			$stm = $link->prepare($sql);
			$stm->execute();
			$row = $stm->fetch(PDO::FETCH_ASSOC);
		} catch (PDOException $e) {
			error_log("cdr_widget: cannot count the CDRs in ".$cdr_table.": ".$e->getMessage());
			$row = array_fill_keys(array('total', 'today', 'yesterday', 'last_week', 'prev_week'), "n/a");
			$this->set_status(widget::STATUS_CRIT);
		}
		$this->total_cdrs = $row['total'];
		$this->today_cdrs = $row['today'];
		$this->yesterday_cdrs = $row['yesterday'];
		$this->last_week_cdrs = $row['last_week'];
		$this->prev_week_cdrs = $row['prev_week'];
	}

	public static function new_form($params = null) { 
		if (!$params['widget_name'])
			$params['widget_name'] = "CDR";
		form_generate_input_text("Name", "", "widget_name", null, $params['widget_name'], 20,null);
    form_generate_input_text("Refresh period", "Period (in seconds) when the widget should update", "widget_refresh", "y", $params['widget_refresh'], 20, '^([0-9]+)$');
	}

  static function get_description() {
    return "Shows the various CDR countings (from the acc table) on different time intervals (as history)";
  }

}
// vim:set sw=2 ts=2 et ft=php fdm=marker:
?>
