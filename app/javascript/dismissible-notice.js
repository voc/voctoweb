// Remembers dismissed notices in localStorage. Closing itself is done by
// bootstrap's alert plugin. Only the latest dismissed version is stored per
// notice, so a notice shows up again once its text changes.
const storageKey = (notice) => `dismissed-notice:${notice.dataset.noticeKey}`;

function removeDismissed(root) {
    root.querySelectorAll('[data-notice-key]').forEach((notice) => {
        if (localStorage.getItem(storageKey(notice)) === notice.dataset.noticeVersion) {
            notice.remove();
        }
    });
}

$(document).on('close.bs.alert', '[data-notice-key]', function() {
    localStorage.setItem(storageKey(this), this.dataset.noticeVersion);
});

// turbolinks:load also fires on the initial page load, before-render avoids a
// flash of the notice when navigating
document.addEventListener('turbolinks:before-render', (event) => removeDismissed(event.data.newBody));
document.addEventListener('turbolinks:load', () => removeDismissed(document));
