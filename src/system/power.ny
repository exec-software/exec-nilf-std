@schema
@pragma once

module nil.std.system.power

import nil.std.core

# Request a lease against the current desktop session's application suspension
# service. This lease does not inhibit display blanking or change power settings.
@intrinsic("desktop_inhibit.begin")
pub fn sleep_inhibit_begin(application: text, reason: text) -> Result<i64, text>

# Poll a VM-owned lease. The state is pending, active, or unavailable.
@intrinsic("desktop_inhibit.status")
pub fn sleep_inhibit_status(ticket: i64) -> Result<text, text>

# Release an active lease or cancel an in-progress request.
@intrinsic("desktop_inhibit.release")
pub fn sleep_inhibit_release(ticket: i64) -> Result<bool, text>
