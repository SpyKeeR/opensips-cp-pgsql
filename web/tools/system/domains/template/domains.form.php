<?php
/*
* Copyright (C) 2017 OpenSIPS Project
*
* This file is part of opensips-cp, a free Web Control Panel Application for
* OpenSIPS SIP server.
*
* opensips-cp is free software; you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation; either version 2 of the License, or
* (at your option) any later version.
*
* opensips-cp is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
* GNU General Public License for more details.
*
* You should have received a copy of the GNU General Public License
* along with this program; if not, write to the Free Software
* Foundation, Inc., 59 Temple Place - Suite 330, Boston, MA  02111-1307, USA.
 */

require("../../../common/forms.php");

/* SIPSv2: the domain table is the list of clients read by user_management, not
 * the local domains of OpenSIPS (the TRUNK does not load the domain module).
 * A domain is the client short name, as in client= of its contract. */
form_generate_input_text("SIP Domain", "Client short name, as in client= of its contract: lowercase letters, digits and dashes",
	"domain", "n", $domain_form['domain'], 64, "^[a-z0-9-]+$");
if ($has_attrs) {
	form_generate_input_text("Attributes", "Attributes assigned to the domain",
		"attrs", "y", $domain_form['attrs'], 128, get_settings_value("attributes_regex"));
}
?>
