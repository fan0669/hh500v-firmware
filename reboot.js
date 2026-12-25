'use strict';
'require view';
'require fs';
'require rpc';
'require ui';
'require uci';

/*
 * HH500V override of LuCI's System -> Reboot page.
 *
 * The stock page calls `ubus call system reboot`, which ends in the broken
 * reboot(2) path on this SoC: the box stays powered but unreachable for
 * ~500 s. /usr/bin/hh500v-reboot.sh syncs and then panics, letting qcom_wdt
 * reset the SoC; measured end to end 126 s.
 */

var callRebootScript = function () {
	return fs.exec('/bin/sh', [ '-c', '/usr/bin/hh500v-reboot.sh >/dev/null 2>&1 &' ]);
};

return view.extend({
	load: function () {
		return uci.changes();
	},

	render: function (changes) {
		var body = E([
			E('h2', {}, _('Reboot')),
			E('p', {}, _('Reboots the operating system of your device')),
			E('p', { 'class': 'alert-message notice' },
				_('HH500V: this resets the SoC through the hardware watchdog. ' +
				  'The device is away for about two minutes, then comes back on ' +
				  'the same address with all settings intact.'))
		]);

		for (var config in (changes || {})) {
			body.appendChild(E('p', { 'class': 'alert-message warning' },
				_('Warning: There are unsaved changes that will get lost on reboot!')));
			break;
		}

		body.appendChild(E('hr'));
		body.appendChild(E('button', {
			'class': 'cbi-button cbi-button-action important',
			'click': ui.createHandlerFn(this, 'handleReboot')
		}, _('Perform reboot')));

		return body;
	},

	handleReboot: function (ev) {
		return callRebootScript()
			.then(function () {
				L.ui.showModal(_('Rebooting…'), [
					E('p', { 'class': 'spinning' }, _('Waiting for device...'))
				]);
				window.setTimeout(function () {
					L.ui.showModal(_('Rebooting…'), [
						E('p', { 'class': 'spinning alert-message warning' },
							_('Device unreachable! Still waiting for device...'))
					]);
				}, 200000);
				L.ui.awaitReconnect();
			})
			.catch(function (e) {
				L.ui.addNotification(null, E('p', e.message));
			});
	},

	handleSaveApply: null,
	handleSave: null,
	handleReset: null
});
