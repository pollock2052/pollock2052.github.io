export function installReports(db, getUser, requireAccount, announce) {
  const dialog = document.createElement('dialog');
  dialog.setAttribute('aria-labelledby', 'reportTitle');
  dialog.innerHTML = '<form><h2 id="reportTitle">Report content</h2><label>Why are you reporting this?<textarea name="reason" required maxlength="500" rows="4"></textarea></label><p role="alert"></p><div class="row actions"><button type="submit" class="primary">Send report</button><button type="button" data-cancel>Cancel</button></div></form>';
  document.body.append(dialog);
  const form = dialog.querySelector('form');
  const submit = form.querySelector('[type="submit"]');
  const error = form.querySelector('[role="alert"]');
  let target;
  document.addEventListener('click', event => {
    const button = event.target.closest('[data-report]');
    if (!button || !requireAccount()) return;
    target = { item_kind: button.dataset.report, item_id: button.dataset.target };
    form.reset();
    error.textContent = '';
    dialog.showModal();
  });
  form.querySelector('[data-cancel]').onclick = () => dialog.close();
  form.onsubmit = async event => {
    event.preventDefault();
    if (!getUser() || !target) return;
    const note = new FormData(form).get('reason').trim();
    if (!note) { error.textContent = 'Enter a reason for this report.'; return; }
    submit.disabled = true;
    try {
      const result = await db.rpc('mg_moderation', { operation: 'report', ...target, note });
      if (result.error) throw result.error;
      dialog.close();
      announce('Report sent for review.');
    } catch {
      error.textContent = 'Could not send the report. Please try again.';
    } finally {
      submit.disabled = false;
    }
  };
}
